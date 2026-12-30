// update-installer.test.js: the small update file that replaces only win32/ (BSF-Client #141).
//
// Does NOT start the game and does NOT install anything. Run it on its own:
//
//   node --test tests/update-installer.test.js
//
// It checks the baseline file, the installer script's UpdateOnly rules, and that build-installer.ps1
// stops when assets/ or gui/ changed. Live install, update, refusal and uninstall behaviour is tested
// separately by running the built installers.

'use strict';

const test = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const root = path.join(__dirname, '..');
const read = relative => fs.readFileSync(path.join(root, relative), 'utf8').replace(/\r\n/g, '\n');

const issNoComments = () => read('installer/bsf-factions.iss').replace(/^\s*;.*$/gm, '');

function hasBundleAndIscc() {
  const swf = path.join(root, '_build', 'bundle', 'win32', 'app.game.air.swf');
  const version = path.join(root, '_build', 'bundle', 'setup-version.txt');
  if (!fs.existsSync(swf) || !fs.existsSync(version)) return false;
  const localIscc = path.join(process.env.LOCALAPPDATA || '', 'Programs', 'Inno Setup 6', 'ISCC.exe');
  const pfIscc = path.join(process.env['ProgramFiles(x86)'] || '', 'Inno Setup 6', 'ISCC.exe');
  return fs.existsSync(localIscc) || fs.existsSync(pfIscc);
}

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
  assert.match(iss, /DelTree\(ExpandConstant\('\{app\}\\win32\\\*'\), False, True, True\);/);
  assert.match(iss, /RegWriteDWordValue\(HKCU, UninstallRegKey, 'EstimatedSize', Cardinal\(SizeKB\)\);/);
});

test('build-installer.ps1 stops when assets or gui differ from the baseline', { skip: !hasBundleAndIscc() && 'needs _build/bundle and Inno Setup' }, () => {
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), 'bsf-update-test-'));
  try {
    fs.mkdirSync(path.join(tmp, 'win32'), { recursive: true });
    fs.mkdirSync(path.join(tmp, 'assets'), { recursive: true });
    fs.mkdirSync(path.join(tmp, 'gui'), { recursive: true });
    fs.writeFileSync(path.join(tmp, 'assets', 'changed.txt'), 'changed');
    fs.writeFileSync(path.join(tmp, 'gui', 'changed.txt'), 'changed');

    const version = fs.readFileSync(path.join(root, '_build', 'bundle', 'setup-version.txt'), 'utf8').trim();
    const outUpdate = path.join(root, '_build', 'installer', `BSF-Client-Update-${version}.exe`);
    const beforeMtime = fs.existsSync(outUpdate) ? fs.statSync(outUpdate).mtimeMs : null;

    const scriptPath = path.join(root, 'scripts', 'build-installer.ps1');
    const result = spawnSync(
      'powershell.exe',
      ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', scriptPath, '-GamePath', path.join(tmp, 'win32')],
      { encoding: 'utf8' }
    );
    const output = `${result.stdout || ''}\n${result.stderr || ''}`;
    assert.notStrictEqual(result.status, 0, 'build-installer.ps1 must fail when assets or gui changed');
    assert.match(output, /assets|gui/i);
    assert.match(output, /-FullOnly/);

    const afterMtime = fs.existsSync(outUpdate) ? fs.statSync(outUpdate).mtimeMs : null;
    assert.strictEqual(afterMtime, beforeMtime, 'a failing baseline check must not write an update file');
  } finally {
    fs.rmSync(tmp, { recursive: true, force: true });
  }
});
