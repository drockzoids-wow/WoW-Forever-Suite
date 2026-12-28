const fs = require('node:fs');
const path = require('node:path');

function checkRelease(directory) {
  for (const entry of fs.readdirSync(directory, { withFileTypes: true })) {
    const file = path.join(directory, entry.name);
    if (entry.isDirectory()) {
      checkRelease(file);
    } else if (/^TestLegacyGuide\./i.test(entry.name)
      || /\.(lua|toc|xml)$/i.test(entry.name)
        && /TestLegacyGuide/i.test(fs.readFileSync(file, 'utf8'))) {
      throw new Error(`Release blocked: remove obsolete TestLegacyGuide files and references before packaging (${file}).`);
    } else if (/^TestDiagnostics\./i.test(entry.name)
      || /\.(lua|toc|xml)$/i.test(entry.name)
        && /TestDiagnostics|taintlog/i.test(fs.readFileSync(file, 'utf8'))) {
      throw new Error(`Release blocked: remove test taint logging code and TOC entries before packaging (${file}).`);
    }
  }
}

function checkNews(toc, gui, changelog) {
  const version = toc.match(/^## Version:\s*(\d+\.\d+\.\d+)\s*$/m)?.[1];
  const news = gui.match(/^GUI\.newsVersion = "([^"]+)"/m)?.[1];
  const entry = changelog.match(/^## (\d+\.\d+\.\d+) — ([^\r\n]+)/m);
  if (!version || news !== version || entry?.[1] !== version || /unreleased/i.test(entry[2])) {
    throw new Error("Release blocked. Update What's New and the dated changelog for " + version);
  }
}

module.exports = { checkRelease, checkNews };
if (require.main === module) {
  const directory = path.resolve(__dirname, '../src/WoWForeverSuite');
  checkRelease(directory);
  checkNews(fs.readFileSync(path.join(directory, 'WoWForeverSuite.toc'), 'utf8'),
    fs.readFileSync(path.join(directory, 'GUI.lua'), 'utf8'),
    fs.readFileSync(path.resolve(__dirname, '../CHANGELOG.md'), 'utf8'));
  console.log('Release guard passed: no test taint logging in addon sources.');
}
