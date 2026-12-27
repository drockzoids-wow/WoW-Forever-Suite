// Regenerate the shared travel HUD skin with node scripts/render-travel-bar.cjs.
// Coordinates are UI units at 2x resolution. The bottom 20 pixels hold the fill.
const fs = require('node:fs');
const path = require('node:path');
const data = Buffer.alloc(18 + 128 * 128 * 4);
data[2] = 2; // uncompressed BGRA, bottom-left origin
data[12] = data[14] = 128;
data[16] = 32;
data[17] = 8;

function mix(a, b, t) {
  return a.map((v, i) => v + (b[i] - v) * t);
}

function sample(x, y) {
  if (y >= 54) {
    // Fade toward the label baseline, with a thin luminous lower edge.
    if (y >= 63) return [88, 205, 184, 255];
    const t = (y - 54) / 9;
    return mix([22, 93, 95, 255], [11, 53, 63, 255], Math.sqrt(t));
  }
  function rounded(top, bottom, inset, radius) {
    const dx = Math.max(0, Math.abs(x - 32) - (32 - inset - radius));
    const dy = Math.max(0, top + radius - y, y - bottom + radius);
    return Math.hypot(dx, dy) - radius;
  }
  const edge = rounded(4, 50, 6, 6);
  if (edge > 0) {
    const shadow = rounded(5, 51, 6, 6);
    return [1, 6, 11, 125 * Math.exp(-Math.max(0, shadow) * 0.95)];
  }
  if (edge > -0.5) return [5, 12, 18, 255];
  if (edge > -1.15) return mix([93, 126, 139, 255], [40, 65, 78, 255], y / 50);
  const track = rounded(26, 47, 10, 2.5);
  if (track < -1) return [8, 19, 27, 255];
  if (track < 0) return [42, 64, 75, 255];
  return mix([31, 47, 59, 248], [12, 23, 33, 248], Math.min(1, (y - 5) / 32));
}

for (let y = 0; y < 128; y++) {
  for (let x = 0; x < 128; x++) {
    const rgba = [0, 0, 0, 0];
    for (const dx of [0.125, 0.375]) for (const dy of [0.125, 0.375]) {
      const color = sample(x / 2 + dx, y / 2 + dy);
      color.forEach((v, i) => rgba[i] += v / 4);
    }
    const [r, g, b, a] = rgba.map(Math.round);
    data.set([b, g, r, a], 18 + 4 * ((127 - y) * 128 + x));
  }
}
fs.writeFileSync(path.join(__dirname, '../src/WoWForeverSuite/Media/TravelBar.tga'), data);
