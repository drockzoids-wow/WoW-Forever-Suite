// Development only. Convert Forever root ADT terrain AreaIDs into map-space boundary segments.
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(__dirname, '..');
const cache = path.join(root, '.cache/map-area-71346');
const origin = 51200 / 3;
const cellSize = 100 / 3;
const cellCount = 64 * 16;

function numericTable(file) {
  const [header, ...rows] = fs.readFileSync(file, 'utf8').trim().split(/\r?\n/);
  const columns = header.replace(/^\uFEFF/, '').split(',');
  return rows.map(line => {
    const values = line.split(',');
    if (values.length !== columns.length || values.some(value => !/^-?\d+(\.\d+)?([eE][+-]?\d+)?$/.test(value))) {
      throw new Error(`Expected numeric DB2 fields in ${file}`);
    }
    return Object.fromEntries(columns.map((column, index) => [column, Number(values[index])]));
  });
}

function* chunks(file) {
  const bytes = fs.readFileSync(file);
  for (let offset = 0; offset < bytes.length;) {
    if (offset + 8 > bytes.length) throw new Error(`Truncated chunk header in ${file}`);
    const size = bytes.readUInt32LE(offset + 4);
    const end = offset + 8 + size;
    if (end > bytes.length) throw new Error(`Truncated chunk in ${file}`);
    yield [bytes.toString('ascii', offset, offset + 4), bytes.subarray(offset + 8, end)];
    offset = end;
  }
}

function fileIDs(map) {
  const maid = [...chunks(path.join(cache, 'wdt', `${map}.wdt`))].find(([tag]) => tag === 'DIAM')?.[1];
  if (!maid || maid.length !== 64 * 64 * 32) throw new Error(`Missing expected WDT MAID table for map ${map}`);
  return Array.from({length: 64 * 64}, (_, index) => maid.readUInt32LE(index * 32));
}

const sources = path.join(root, '.cache/map-data-70338');
const exportedOverlays = numericTable(path.join(sources, 'WorldMapOverlay.csv'));
const tiled = new Set(numericTable(path.join(sources, 'WorldMapOverlayTile.csv')).map(row => row.WorldMapOverlayID));
const arts = new Map(numericTable(path.join(sources, 'UiMapArt.csv')).map(row => [row.ID, row.UiMapArtStyleID]));
const layers = new Map(numericTable(path.join(sources, 'UiMapArtStyleLayer.csv'))
  .filter(row => row.LayerIndex === 0).map(row => [row.UiMapArtStyleID, row]));
const overlays = Map.groupBy(exportedOverlays.filter(row => tiled.has(row.ID)).sort((a, b) => a.ID - b.ID), row => row.UiMapArtID);
const assignments = Map.groupBy(numericTable(path.join(cache, 'UiMapAssignment.csv')), row => row.UiMapID);

const zones = new Map();
for (const art of numericTable(path.join(cache, 'UiMapXMapArt.csv'))) {
  const {UiMapArtID: id, UiMapID: uiMapID} = art;
  const matching = assignments.get(uiMapID);
  if (!overlays.has(id) || art.PhaseID !== 0 || matching?.length !== 1) continue;
  const zone = matching[0];
  if (zone.UiMin_0 !== 0 || zone.UiMin_1 !== 0 || zone.UiMax_0 !== 1 || zone.UiMax_1 !== 1 ||
      zone.Region_0 >= zone.Region_3 || zone.Region_1 >= zone.Region_4 || !fs.existsSync(path.join(cache, 'wdt', `${zone.MapID}.wdt`))) continue;
  if (zones.has(id)) throw new Error(`Ambiguous geographic assignment for map art ${id}`);
  zones.set(id, zone);
}

const manifests = new Map();
const needed = new Map();
function cellRange(low, high) {
  return [Math.max(0, Math.floor((origin - high) / cellSize)), Math.min(cellCount, Math.ceil((origin - low) / cellSize))];
}
for (const zone of zones.values()) {
  const map = zone.MapID;
  if (!manifests.has(map)) manifests.set(map, fileIDs(map));
  const [left, right] = cellRange(zone.Region_1, zone.Region_4);
  const [top, bottom] = cellRange(zone.Region_0, zone.Region_3);
  for (let y = Math.floor(top / 16); y < Math.ceil(bottom / 16); y++) {
    for (let x = Math.floor(left / 16); x < Math.ceil(right / 16); x++) {
      const name = `${map}-${x}-${y}.adt`;
      const id = manifests.get(map)[y * 64 + x];
      if (id) needed.set(name, id);
    }
  }
}
if (process.argv.includes('--list')) {
  fs.writeFileSync(path.join(cache, 'adt-list.txt'), [...needed].map(([name, id]) => `${id};${name}\n`).join(''));
  console.log(`Listed ${needed.size} root ADTs for ${zones.size} supported maps.`);
  process.exit(0);
}

const grids = new Map([...manifests].map(([map]) => [map, new Uint32Array(cellCount * cellCount)]));
for (const name of needed.keys()) {
  const [map, tileX, tileY] = name.match(/\d+/g).map(Number);
  const grid = grids.get(map);
  const seen = new Set();
  for (const [tag, bytes] of chunks(path.join(cache, 'adt', name))) {
    if (tag !== 'KNCM') continue;
    if (bytes.length < 0x80) throw new Error(`Short MCNK header in ${name}`);
    const x = bytes.readUInt32LE(4);
    const y = bytes.readUInt32LE(8);
    const area = bytes.readUInt32LE(0x34);
    if (x > 15 || y > 15 || seen.has(y * 16 + x)) throw new Error(`Invalid MCNK cell in ${name}`);
    const worldX = bytes.readFloatLE(0x68);
    const worldY = bytes.readFloatLE(0x6c);
    if (Math.abs(origin - (16 * tileY + y) * cellSize - worldX) > 0.1 ||
        Math.abs(origin - (16 * tileX + x) * cellSize - worldY) > 0.1) throw new Error(`Unexpected terrain coordinates in ${name}`);
    seen.add(y * 16 + x);
    grid[(tileY * 16 + y) * cellCount + tileX * 16 + x] = area;
  }
  if (seen.size !== 256) throw new Error(`Expected 256 root terrain cells in ${name}`);
}

// Merge straight runs of exposed cell edges. Shared edges between two AreaIDs on one overlay disappear.
function segmentsFor(grid, zone, layer, areaIDs, bounds) {
  const [left, right] = cellRange(zone.Region_1, zone.Region_4);
  const [top, bottom] = cellRange(zone.Region_0, zone.Region_3);
  const inside = (x, y) => x >= 0 && y >= 0 && x < cellCount && y < cellCount && areaIDs.has(grid[y * cellCount + x]);
  const vertical = new Map(), horizontal = new Map();
  function add(lines, fixed, moving) {
    const points = lines.get(fixed) ?? [];
    points.push(moving);
    lines.set(fixed, points);
  }
  for (let y = top; y < bottom; y++) {
    for (let x = left; x < right; x++) {
      if (!inside(x, y)) continue;
      if (!inside(x - 1, y)) add(vertical, x, y);
      if (!inside(x + 1, y)) add(vertical, x + 1, y);
      if (!inside(x, y - 1)) add(horizontal, y, x);
      if (!inside(x, y + 1)) add(horizontal, y + 1, x);
    }
  }
  // Quantize to tenths of a map pixel. Skip a missing or wholly disjoint terrain match.
  const limit = (number, size) => Math.round(Math.max(0, Math.min(size, number)) * 10);
  const px = x => limit((zone.Region_4 - origin + x * cellSize) * layer.LayerWidth / (zone.Region_4 - zone.Region_1), layer.LayerWidth);
  const py = y => limit((zone.Region_3 - origin + y * cellSize) * layer.LayerHeight / (zone.Region_3 - zone.Region_0), layer.LayerHeight);
  const edges = [];
  let minX = Infinity, minY = Infinity, maxX = -Infinity, maxY = -Infinity;
  const append = (x1, y1, x2, y2) => {
    if (x1 === x2 && y1 === y2) return;
    minX = Math.min(minX, x1); maxX = Math.max(maxX, x2);
    minY = Math.min(minY, y1); maxY = Math.max(maxY, y2);
    edges.push(x1, y1, x2, y2);
  };
  for (const [lines, isVertical] of [[vertical, true], [horizontal, false]]) {
    for (const [fixed, points] of [...lines].sort(([a], [b]) => a - b)) {
      points.sort((a, b) => a - b);
      for (let i = 0; i < points.length;) {
        const start = points[i++];
        let end = start + 1;
        while (points[i] === end) { end++; i++; }
        if (isVertical) {
          const x = px(fixed);
          if (x > 0 && x < layer.LayerWidth * 10) append(x, py(start), x, py(end));
        } else {
          const y = py(fixed);
          if (y > 0 && y < layer.LayerHeight * 10) append(px(start), y, px(end), y);
        }
      }
    }
  }
  if (bounds.HitRectRight > bounds.HitRectLeft && bounds.HitRectBottom > bounds.HitRectTop &&
      (maxX < bounds.HitRectLeft * 10 || maxY < bounds.HitRectTop * 10 ||
       minX > bounds.HitRectRight * 10 || minY > bounds.HitRectBottom * 10)) return [];
  return edges;
}

const output = [
  '-- Generated from Forever 1.60.1.71346 terrain AreaIDs and UiMapAssignment. See docs/forever-development.md.',
  '-- Keyed by art ID, then terrain overlay index. Each segment has x1, y1, x2, y2 in tenths of a map pixel.',
  'local _, Suite = ...', 'Suite.MapExploreSegments = {',
];
let artCount = 0, overlayCount = 0, maxSegments = 0;
for (const [id, zone] of [...zones].sort(([a], [b]) => a - b)) {
  const entries = [];
  let count = 0;
  const layer = layers.get(arts.get(id));
  for (const [index, row] of overlays.get(id).entries()) {
    const areas = new Set([0, 1, 2, 3].map(i => row[`AreaID_${i}`]).filter(id => id > 0));
    if (areas.size === 0) continue;
    const edges = segmentsFor(grids.get(zone.MapID), zone, layer, areas, row);
    if (edges.length === 0) continue;
    entries.push(`        [${index + 1}] = { ${edges.join(', ')} },`);
    count += edges.length / 4;
  }
  if (entries.length > 0) {
    output.push(`    [${id}] = {`, ...entries, '    },');
    artCount++;
    overlayCount += entries.length;
    maxSegments = Math.max(maxSegments, count);
  }
}
if (overlayCount === 0) throw new Error('No matching terrain areas were extracted');
output.push('}', '');
fs.writeFileSync(path.join(root, 'src/WoWForeverSuite/MapExploreSegments.lua'), output.join('\n'));
console.log(`Compiled ${overlayCount} area outlines across ${artCount} map art IDs, with up to ${maxSegments} segments on one map.`);
