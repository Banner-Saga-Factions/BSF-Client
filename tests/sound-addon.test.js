// sound-addon.test.js: the repaired copy of the sound add-on stays loaded until the game has ended (#124).
//
// Does NOT start the game. Run it on its own:
//
//   node --test tests/sound-addon.test.js
//
// The game crashes when it closes because Windows removes the sound add-on, and the FMOD sound
// library with it, while FMOD is still playing. scripts/patch-sound-addon.ps1 makes a copy of the add-on that
// keeps itself loaded. These tests make that copy from the installed game's own file, which is only
// read. The add-on file is Stoic's and is never committed here. See docs/architecture.md, "Why the
// game crashes when it closes".

'use strict';

const test = require('node:test');
const assert = require('node:assert');
const crypto = require('node:crypto');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

const SCRIPTS = path.join(__dirname, '..', 'scripts');
const GAME = process.env.BSF_GAME_PATH || 'C:\\Program Files (x86)\\Steam\\steamapps\\common\\The Banner Saga Factions\\win32';
const ADDON = path.join(GAME, 'META-INF', 'AIR', 'extensions', 'air.fmod.ane.FmodContext', 'META-INF', 'ANE', 'Windows-x86', 'NativeFmod.dll');
const SHIPPED = '81e965832d01afa6a56f670d26cb2d73258b4e8e1622728915df248980ce773d';
const REPAIRED = 'd18d38af3a07adab39dc20734f796f4b8e162a3e4fd7600ad1f16c627df3d589';
const noGame = fs.existsSync(ADDON) ? false : `the game is not installed at ${GAME}`;

const sha256 = file => crypto.createHash('sha256').update(fs.readFileSync(file)).digest('hex');

function tempFolder(t) {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'sound-addon-'));
  t.after(() => fs.rmSync(dir, { recursive: true, force: true }));
  return dir;
}

function powershell(args, env = {}) {
  const run = spawnSync('powershell', ['-NoProfile', '-ExecutionPolicy', 'Bypass', ...args], { encoding: 'utf8', env: { ...process.env, ...env } });
  assert.ifError(run.error);
  // PowerShell breaks long error lines, sometimes in the middle of a phrase.
  return { code: run.status, text: (run.stdout + run.stderr).replace(/\s+/g, ' ') };
}

const patch = (...args) => powershell(['-File', path.join(SCRIPTS, 'patch-sound-addon.ps1'), ...args]);

/** Loads an add-on in a 32-bit program as the game does, starts it, asks Windows to unload it, and
 *  says whether it is still there. */
function staysLoaded(dll) {
  const program = `
$ErrorActionPreference = 'Stop'
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class Win {
  [DllImport("kernel32", CharSet=CharSet.Unicode, SetLastError=true)] public static extern IntPtr LoadLibraryExW(string f, IntPtr z, uint flags);
  [DllImport("kernel32", CharSet=CharSet.Unicode)] public static extern IntPtr GetModuleHandleW(string f);
  [DllImport("kernel32", CharSet=CharSet.Ansi)] public static extern IntPtr GetProcAddress(IntPtr m, string n);
  [DllImport("kernel32")] public static extern bool FreeLibrary(IntPtr m);
  [UnmanagedFunctionPointer(CallingConvention.Cdecl)] public delegate void Start(out IntPtr data, out IntPtr begin, out IntPtr end);
}
"@
function Open-Library([string]$file) {
  $h = [Win]::LoadLibraryExW($file, [IntPtr]::Zero, 8)
  if ($h -eq [IntPtr]::Zero) { throw "could not load $file (Windows error $([Runtime.InteropServices.Marshal]::GetLastWin32Error()))" }
  $h
}
$game = $env:TEST_GAME
$null = Open-Library (Join-Path $game 'Adobe AIR\\Versions\\1.0\\Adobe AIR.dll')
foreach ($f in 'fmodex.dll', 'fmod_event.dll', 'fmod_event_net.dll') { $null = Open-Library (Join-Path $game $f) }
$addon = Open-Library $env:TEST_DLL
$entry = [Win]::GetProcAddress($addon, $env:TEST_ENTRY)
if ($entry -eq [IntPtr]::Zero) { throw "no $($env:TEST_ENTRY) in the add-on" }
$start = [Runtime.InteropServices.Marshal]::GetDelegateForFunctionPointer($entry, [type][Win+Start])
$a = $b = $c = [IntPtr]::Zero
$start.Invoke([ref]$a, [ref]$b, [ref]$c)
if ($b -eq [IntPtr]::Zero) { throw 'the add-on did not start' }
$null = [Win]::FreeLibrary($addon)
if ([Win]::GetModuleHandleW('NativeFmod.dll') -eq [IntPtr]::Zero) { 'RESULT unloaded' } else { 'RESULT still loaded' }
`;
  const descriptor = fs.readFileSync(path.join(path.dirname(ADDON), '..', 'extension.xml'), 'utf8');
  const entry = /<initializer>([^<]+)<\/initializer>/.exec(descriptor)[1];
  const file = path.join(path.dirname(dll), 'load.ps1');
  fs.writeFileSync(file, program);
  const run = spawnSync(
    path.join(process.env.SystemRoot, 'SysWOW64', 'WindowsPowerShell', 'v1.0', 'powershell.exe'),
    ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', file],
    { encoding: 'utf8', env: { ...process.env, TEST_GAME: GAME, TEST_DLL: dll, TEST_ENTRY: entry } }
  );
  const result = /RESULT (.+)/.exec(run.stdout);
  assert.ok(result, `the loading program gave no result: ${run.stdout}${run.stderr}`);
  return result[1].trim() === 'still loaded';
}

test('the shipped add-on is unloaded when Windows is asked to, and the repaired copy is not', { skip: noGame }, t => {
  const dir = tempFolder(t);
  const shipped = path.join(dir, 'shipped', 'NativeFmod.dll');
  const repaired = path.join(dir, 'repaired', 'NativeFmod.dll');
  for (const file of [shipped, repaired]) fs.mkdirSync(path.dirname(file));
  fs.copyFileSync(ADDON, shipped);
  assert.strictEqual(staysLoaded(shipped), false, 'the shipped add-on no longer shows the fault, so this test proves nothing');
  const run = patch('-InPath', ADDON, '-OutPath', repaired);
  assert.strictEqual(run.code, 0, run.text);
  assert.strictEqual(staysLoaded(repaired), true);
});

test('the repaired copy is the one that was tested in the game, and the source is untouched', { skip: noGame }, t => {
  const out = path.join(tempFolder(t), 'NativeFmod.dll');
  const run = patch('-InPath', ADDON, '-OutPath', out);
  assert.strictEqual(run.code, 0, run.text);
  assert.strictEqual(sha256(out), REPAIRED);
  assert.strictEqual(sha256(ADDON), SHIPPED);
});

test('a file it does not know is refused, and nothing is written', t => {
  const dir = tempFolder(t);
  const odd = path.join(dir, 'odd.dll');
  const out = path.join(dir, 'NativeFmod.dll');
  fs.writeFileSync(odd, Buffer.alloc(118784));
  const run = patch('-InPath', odd, '-OutPath', out);
  assert.notStrictEqual(run.code, 0);
  assert.match(run.text, /not the sound add-on/);
  assert.ok(!fs.existsSync(out));
});

test('it never writes over the file it reads', { skip: noGame }, t => {
  const file = path.join(tempFolder(t), 'NativeFmod.dll');
  fs.copyFileSync(ADDON, file);
  const run = patch('-InPath', file, '-OutPath', file);
  assert.notStrictEqual(run.code, 0);
  assert.match(run.text, /same file/);
  assert.strictEqual(sha256(file), SHIPPED);
});

test('it never writes over a file that is already there', { skip: noGame }, t => {
  const out = path.join(tempFolder(t), 'NativeFmod.dll');
  fs.writeFileSync(out, 'keep me');
  const run = patch('-InPath', ADDON, '-OutPath', out);
  assert.notStrictEqual(run.code, 0);
  assert.match(run.text, /already a file/);
  assert.strictEqual(fs.readFileSync(out, 'utf8'), 'keep me');
});

test('build.ps1 refuses a mistyped option instead of building without the repair', () => {
  const run = powershell(['-File', path.join(SCRIPTS, 'build.ps1'), '-Target', 'bundle', '-KeepSoundLoded', '-GamePath', 'Z:\\none'], { AIR_HOME: '' });
  assert.notStrictEqual(run.code, 0);
  assert.match(run.text, /KeepSoundLoded/);
});

test('build.ps1 refuses the repair for a package that has no sound add-on', () => {
  const run = powershell(['-File', path.join(SCRIPTS, 'build.ps1'), '-KeepSoundLoaded'], { AIR_HOME: '' });
  assert.notStrictEqual(run.code, 0);
  assert.match(run.text, /only works with -Target bundle/);
});

const noSdk = noGame || (process.env.AIR_HOME ? false : 'AIR_HOME is not set');
for (const [name, args, expected] of [
  ['the packaged add-on is the shipped one unless the repair is asked for', [], SHIPPED],
  ['the packaged add-on is the repaired one with -KeepSoundLoaded', ['-KeepSoundLoaded'], REPAIRED],
]) {
  test(name, { skip: noSdk }, t => {
    const outDir = tempFolder(t);
    const mine = path.join(outDir, 'work', 'keep.txt');
    fs.mkdirSync(path.dirname(mine));
    fs.writeFileSync(mine, 'keep me');
    const run = powershell(['-File', path.join(SCRIPTS, 'build-anes.ps1'), '-GamePath', GAME, '-OutDir', outDir, ...args]);
    assert.strictEqual(run.code, 0, run.text);
    assert.ok(fs.existsSync(mine), 'a folder that was already there was deleted');
    const open = path.join(outDir, 'open');
    fs.mkdirSync(open);
    const tar = spawnSync(path.join(process.env.SystemRoot, 'System32', 'tar.exe'), ['-xf', path.join(outDir, 'air.fmod.ane.FmodContext.ane'), '-C', open]);
    assert.strictEqual(tar.status, 0, String(tar.stderr));
    const dlls = fs.readdirSync(open, { recursive: true }).map(String).filter(f => path.basename(f) === 'NativeFmod.dll');
    assert.strictEqual(dlls.length, 1);
    assert.strictEqual(sha256(path.join(open, dlls[0])), expected);
  });
}
