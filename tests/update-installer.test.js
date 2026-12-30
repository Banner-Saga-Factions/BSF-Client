// update-installer.test.js: the small update file that replaces only win32/ (BSF-Client #141).
//
// Does NOT start the game and does NOT install anything. Run it on its own:
//
//   node --test tests/update-installer.test.js
//
// It checks the baseline file, the installer script's UpdateOnly rules, and which files
// build-installer.ps1 makes, using a stand-in for Inno Setup. Live install, update, refusal and
// uninstall behaviour is tested separately by running the built installers.

'use strict';

const test = require('node:test');
const assert = require('node:assert');
const crypto = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const root = path.join(__dirname, '..');
const read = relative => fs.readFileSync(path.join(root, relative), 'utf8').replace(/\r\n/g, '\n');

const issNoComments = () => read('installer/bsf-factions.iss').replace(/^\s*;.*$/gm, '');

test('the art and sound baseline file holds a valid version, count and SHA-256 fingerprint', () => {
  const baseline = JSON.parse(read('installer/assets-baseline.json'));
  assert.match(baseline.minVersion, /^\d+\.\d+\.\d+$/);
  const [maj, min, pat] = baseline.minVersion.split('.').map(Number);
  const orig = [1, 10, 51];
  const aboveOrig =
    maj > orig[0] || (maj === orig[0] && min > orig[1]) || (maj === orig[0] && min === orig[1] && pat > orig[2]);
  assert.ok(aboveOrig, `minVersion ${baseline.minVersion} must be above 1.10.51`);
  assert.ok(Number.isInteger(baseline.fileCount) && baseline.fileCount > 0, 'fileCount must be a positive integer');
  assert.match(baseline.sha256, /^[0-9a-f]{64}$/, 'sha256 must be 64 lowercase hex characters');
});

test('the installer script keeps win32 in both modes and leaves out assets and gui for updates', () => {
  const iss = issNoComments();
  assert.match(iss, /#ifdef UpdateOnly\s+OutputBaseFilename=BSF-Client-Update-\{#AppVersion\}\s+DisableDirPage=yes/);
  assert.match(iss, /#else\s+OutputBaseFilename=BSF-Client-Setup-\{#AppVersion\}\s+#endif/);

  const filesStart = iss.indexOf('[Files]');
  const iconsStart = iss.indexOf('[Icons]');
  assert.ok(filesStart >= 0 && iconsStart > filesStart);
  const files = iss.slice(filesStart, iconsStart);
  const win32Line = files.indexOf('Source: "{#StageDir}\\win32\\*"');
  const guardStart = files.indexOf('#ifndef UpdateOnly');
  const assetsLine = files.indexOf('Source: "{#StageDir}\\assets\\*"');
  const guiLine = files.indexOf('Source: "{#StageDir}\\gui\\*"');
  const guardEnd = files.indexOf('#endif', guardStart);
  assert.ok(win32Line >= 0 && win32Line < guardStart, 'win32 must stay outside #ifndef UpdateOnly');
  assert.ok(guardStart >= 0 && assetsLine > guardStart && guiLine > assetsLine && guardEnd > guiLine);
});

test('the update installer refuses missing, too-old and newer installs, refreshes win32 and updates size', () => {
  const iss = issNoComments();
  assert.match(iss, /#ifdef UpdateOnly\s+\[Code\]/);
  assert.match(iss, /UninstallRegKey = 'Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\\{C3815D4A-7F3C-4C3B-819D-3C85992BFDA9\}_is1'/);
  assert.match(iss, /function InitializeSetup\(\): Boolean;/);
  assert.match(iss, /not DirExists\(AddBackslash\(InstallDir\) \+ 'assets'\)/);
  assert.match(iss, /not DirExists\(AddBackslash\(InstallDir\) \+ 'gui'\)/);
  assert.match(iss, /CompareVersions\(InstMaj, InstMin, InstPat, BaseMaj, BaseMin, BasePat\) < 0/);
  assert.match(iss, /CompareVersions\(InstMaj, InstMin, InstPat, TgtMaj, TgtMin, TgtPat\) > 0/);
  assert.match(iss, /#ifdef UpdateOnly\s+Type: filesandordirs; Name: "\{app\}\\win32\\\*"\s+#endif/);
  assert.doesNotMatch(iss, /DelTree\(/, 'deleting from [Code] runs before a running game is closed');
  assert.match(iss, /function PrepareToInstall\(var NeedsRestart: Boolean\): String;/);
  assert.match(iss, /CompareText\(RemoveBackslashUnlessRoot\(ExpandConstant\('\{app\}'\)\), InstallDir\) <> 0/);
  const code = iss.slice(iss.indexOf('function InitializeSetup'));
  const refusals = code.split('SuppressibleMsgBox').slice(0, -1);
  assert.strictEqual(refusals.length, 5);
  for (const text of refusals) assert.match(text, /'\{#DownloadUrl\}';\s+$/, 'every refusal must end with the download address');
  assert.match(iss, /RegWriteDWordValue\(HKCU, UninstallRegKey, 'EstimatedSize', Cardinal\(SizeKB\)\);/);
});

// Runs a copy of build-installer.ps1 in its own temporary folder, with a stand-in for Inno Setup that
// only writes small files, so a real build output or a real installer is never touched.
function makeBuildFolder() {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'bsf-update-test-'));
  const write = (relative, text) => {
    const full = path.join(tmp, relative);
    fs.mkdirSync(path.dirname(full), { recursive: true });
    fs.writeFileSync(full, text);
    return full;
  };
  write('scripts/build-installer.ps1', read('scripts/build-installer.ps1'));
  write('_build/bundle/win32/app.game.air.swf', 'game');
  write('_build/bundle/setup-version.txt', '1.15.0');
  write('game/win32/game.exe', 'game');
  write('game/assets/b.txt', 'sound');
  write('game/assets/Sub/a.txt', 'art');
  write('game/gui/c.txt', 'screen');
  const fakeIscc = write('fake-iscc.ps1', [
    '$set = @{}',
    "foreach ($a in $args) { if ($a -match '^/D(\\w+)=(.*)$') { $set[$Matches[1]] = $Matches[2] } }",
    "$kind = if ($set.ContainsKey('UpdateOnly')) { 'Update' } else { 'Setup' }",
    'New-Item -ItemType Directory -Force $set.OutputDir | Out-Null',
    'Set-Content (Join-Path $set.OutputDir "BSF-Client-$kind-$($set.AppVersion).exe") "min=$($set.MinBaseVersion)"',
    'exit 0',
  ].join('\n'));

  // The same fingerprint, worked out separately: each file's lower-case path, size and contents, in order.
  const names = ['assets/b.txt', 'assets/Sub/a.txt', 'gui/c.txt'];
  const hash = crypto.createHash('sha256');
  for (const name of [...names].sort((a, b) => (a.toLowerCase() < b.toLowerCase() ? -1 : 1))) {
    const body = fs.readFileSync(path.join(tmp, 'game', name));
    hash.update(`${name.toLowerCase()}\0${body.length}\n`).update(body);
  }
  const sha256 = hash.digest('hex');
  write('installer/assets-baseline.json', JSON.stringify({ minVersion: '1.13.0', fileCount: names.length, sha256 }));

  const setup = path.join(tmp, '_build', 'installer', 'BSF-Client-Setup-1.15.0.exe');
  const update = path.join(tmp, '_build', 'installer', 'BSF-Client-Update-1.15.0.exe');
  const run = (...extra) => {
    const result = spawnSync(
      'powershell.exe',
      ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', path.join(tmp, 'scripts', 'build-installer.ps1'),
        '-IsccPath', fakeIscc, ...extra],
      { encoding: 'utf8', cwd: tmp }
    );
    return { status: result.status, output: `${result.stdout || ''}\n${result.stderr || ''}` };
  };
  return { tmp, write, run, setup, update, sha256, gamePath: path.join(tmp, 'game', 'win32') };
}

const windowsOnly = { skip: process.platform !== 'win32' && 'needs Windows PowerShell' };

test('build-installer.ps1 makes both files when assets and gui match the baseline', windowsOnly, () => {
  const b = makeBuildFolder();
  try {
    const full = b.run('-GamePath', b.gamePath);
    assert.strictEqual(full.status, 0, full.output);
    assert.ok(fs.existsSync(b.setup), 'the full setup file must be made');
    assert.match(fs.readFileSync(b.update, 'utf8'), /min=1\.13\.0/, 'the update file must get the baseline minVersion');

    const relative = b.run('-GamePath', path.join('game', 'win32'));
    assert.strictEqual(relative.status, 0, `a relative -GamePath must work too: ${relative.output}`);

    // Windows can also give a folder a short name, such as BSF-UP~1. Where that is turned off, this is the same path.
    const shortPath = spawnSync('cmd.exe', ['/d', '/u', '/c', `for %I in ("${b.gamePath}") do @echo %~sI`],
      { encoding: 'utf16le', windowsVerbatimArguments: true }).stdout.trim();
    const short = b.run('-GamePath', shortPath);
    assert.strictEqual(short.status, 0, `a short -GamePath (${shortPath}) must work too: ${short.output}`);
  } finally {
    fs.rmSync(b.tmp, { recursive: true, force: true });
  }
});

test('build-installer.ps1 stops when assets or gui differ from the baseline', windowsOnly, () => {
  const b = makeBuildFolder();
  try {
    b.write('game/assets/b.txt', 'other');
    b.write('_build/installer/BSF-Client-Update-1.15.0.exe', 'from an earlier run');
    const result = b.run('-GamePath', b.gamePath);
    assert.strictEqual(result.status, 1, result.output);
    assert.match(result.output.replace(/\s+/g, ' '), /differ from the baseline/);
    assert.match(result.output, /-FullOnly/);
    assert.ok(!fs.existsSync(b.setup), 'no setup file may be made');
    assert.ok(!fs.existsSync(b.update), 'an earlier update file must not be left behind');
  } finally {
    fs.rmSync(b.tmp, { recursive: true, force: true });
  }
});

test('-FullOnly makes only the setup file and prints the fingerprint for the next baseline', windowsOnly, () => {
  const b = makeBuildFolder();
  try {
    b.write('installer/assets-baseline.json', '{}');
    b.write('_build/installer/BSF-Client-Update-1.15.0.exe', 'from an earlier run');
    const result = b.run('-GamePath', b.gamePath, '-FullOnly');
    assert.strictEqual(result.status, 0, result.output);
    assert.ok(fs.existsSync(b.setup));
    assert.ok(!fs.existsSync(b.update), 'an earlier update file must not be left behind');
    assert.ok(result.output.replace(/\s+/g, '').includes(`fileCount3,sha256${b.sha256}`), result.output);
  } finally {
    fs.rmSync(b.tmp, { recursive: true, force: true });
  }
});
