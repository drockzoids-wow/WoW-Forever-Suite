const { test } = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { checkRelease, checkNews } = require('../scripts/check-release.cjs');

test("releases require current What's New and dated changelog", () => {
  const toc = '## Version: 1.2.3', gui = 'GUI.newsVersion = "1.2.3"', notes = '## 1.2.3 — December 28, 2026';
  assert.doesNotThrow(() => checkNews(toc, gui, notes));
  assert.throws(() => checkNews(toc, 'GUI.newsVersion = "1.2.2"', notes), /Release blocked/);
  assert.throws(() => checkNews(toc, gui, '## 1.2.3 — Unreleased'), /Release blocked/);
  assert.throws(() => checkNews(toc, gui, ''), /Release blocked/);
});

test('release guard requires removal of temporary logging and TOC references', () => {
  const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'wfs-release-guard-'));
  try {
    fs.writeFileSync(path.join(directory, 'Core.lua'), 'local addonName, Suite = ...\n');
    assert.doesNotThrow(() => checkRelease(directory));
    fs.writeFileSync(path.join(directory, 'LegacyGuide.lua'), 'SLASH_WFSLEGACY1 = "/wfslegacy"');
    fs.writeFileSync(path.join(directory, 'WoWForeverSuite_Camelot.toc'), 'LegacyGuide.lua');
    assert.doesNotThrow(() => checkRelease(directory));
    for (const [name, contents] of [
      ['TestLegacyGuide.lua', '-- test guide'],
      ['WoWForeverSuite_Camelot.toc', 'TestLegacyGuide.lua'],
      ['Other.lua', 'Suite.TestLegacyGuide = {}'],
      ['TestDiagnostics.lua', '-- disabled test file still must be removed'],
      ['WoWForeverSuite.toc', 'Core.lua\nTestDiagnostics.lua\n'],
      ['WoWForeverSuite.toc', '## SavedVariables: WoWForeverSuiteDB, WoWForeverSuiteTestDiagnosticsDB\n'],
      ['Other.lua', 'C_CVar.SetCVar("taintLog", "2")'],
      ['Other.xml', '<Script>SetCVar("TAINTLOG", "2")</Script>'],
    ]) {
      const file = path.join(directory, name);
      fs.writeFileSync(file, contents);
      assert.throws(() => checkRelease(directory), /Release blocked/);
      fs.unlinkSync(file);
    }
    assert.doesNotThrow(() => checkRelease(directory));
  } finally {
    fs.rmSync(directory, { recursive: true, force: true });
  }
});
