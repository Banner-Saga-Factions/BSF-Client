// update-notice.test.js: the notice of a newer version, and the "Updates" button (BSF-Client #139).
//
// Does NOT start the game. Run it on its own:
//
//   node --test tests/update-notice.test.js
//
// It runs the version rules, and reads the rest of the source. That the box and the button can be
// seen and pressed needs the running game.

'use strict';

const test = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const path = require('node:path');

const ROOT = path.join(__dirname, '..');
const SRC = path.join(ROOT, 'src');

/** Source with comments removed, so a rule about code never matches a sentence about it. */
function code(relative) {
  return fs
    .readFileSync(path.join(SRC, relative), 'utf8')
    .replace(/\r\n/g, '\n')
    .replace(/\/\*[\s\S]*?\*\//g, '')
    .replace(/^\s*\/\/.*$/gm, '');
}

/** A PowerShell script with its comments removed. */
function script(name) {
  return fs
    .readFileSync(path.join(ROOT, 'scripts', name), 'utf8')
    .replace(/\r\n/g, '\n')
    .replace(/^\s*#.*$/gm, '');
}

/** The body of one function: from its name to the brace that closes it. */
function functionBody(text, signature) {
  const start = text.indexOf(signature);
  assert.ok(start >= 0, `"${signature}" is no longer there`);
  let depth = 0;
  for (let at = text.indexOf('{', start); at < text.length; at++) {
    if (text[at] === '{') depth++;
    if (text[at] === '}' && --depth === 0) return text.slice(text.indexOf('{', start) + 1, at);
  }
  return assert.fail(`"${signature}" never closes`);
}

/** Runs the real SetupVersion.as: without its types it is also JavaScript. */
function setupVersion() {
  const plain = code('game/cfg/SetupVersion.as')
    .replace(/^package [^\n]*\n\{/, '')
    .replace(/\}\s*$/, '')
    .replace(/public class/, 'return class')
    .replace(/(public|private) static const/g, 'static')
    .replace(/(public|private) static function/g, 'static')
    .replace(/ ?: ?(String|Boolean|Array|int)\b/g, '');
  return new Function(plain)();
}

test('three numbers are a version, also with a line break at the end', () => {
  const { clean } = setupVersion();
  assert.strictEqual(clean('1.14.0'), '1.14.0');
  assert.strictEqual(clean('1.14.0\n'), '1.14.0');
  assert.strictEqual(clean('1.14.0\r\n'), '1.14.0');
  assert.strictEqual(clean('9999.0.10'), '9999.0.10');
});

test('anything else is no version', () => {
  const { clean } = setupVersion();
  const refused = [
    null, '', '\n', '1.14', '1.14.0.1', 'v1.14.0', '-1.0.0', '99999.0.0', '1.14.x', '1..0', ' 1.14.0', '1.14.0 ',
    '1.14.0\n\n', '1.14.0\n<b>', 'x\n1.14.0', '<!DOCTYPE html><title>1.14.0</title>', '1.14.0'.repeat(100),
  ];
  for (const text of refused) assert.strictEqual(clean(text), null, JSON.stringify(text));
});

test('versions are compared number by number', () => {
  const { isNewer } = setupVersion();
  for (const [theirs, ours] of [['1.14.0', '1.13.0'], ['1.10.0', '1.9.9'], ['2.0.0', '1.99.99'], ['1.14.1', '1.14.0']]) {
    assert.strictEqual(isNewer(theirs, ours), true, `${theirs} over ${ours}`);
    assert.strictEqual(isNewer(ours, theirs), false, `${ours} over ${theirs}`);
  }
  assert.strictEqual(isNewer('1.14.0', '1.14.0'), false);
});

test('our version is written once in src/, and the game still calls itself 1.10.51', () => {
  const { NUMBER, clean, isNewer } = setupVersion();
  assert.strictEqual(clean(NUMBER), NUMBER);
  assert.ok(isNewer(NUMBER, '1.10.51'), 'it must be above the original game\'s');
  const files = fs
    .readdirSync(SRC, { recursive: true })
    .map(name => String(name).replace(/\\/g, '/'))
    .filter(name => name.endsWith('.as'));
  assert.ok(files.length > 50, `only ${files.length} source files found, so the search is not looking at src/`);
  const found = files.flatMap(name => code(name).split(NUMBER).slice(1).map(() => name));
  assert.deepStrictEqual(found, ['game/cfg/SetupVersion.as']);
  assert.ok(code('GameMainAir.as').includes('new AirAppInfo(this,"1.10.51"'));
  const descriptor = fs.readFileSync(path.join(ROOT, 'META-INF', 'AIR', 'application.xml'), 'utf8');
  assert.match(descriptor, /<versionNumber>1\.10\.51<\/versionNumber>/);
});

test('the page that opens is fixed in the game, whatever the server says', () => {
  const check = code('game/cfg/UpdateCheck.as');
  assert.match(check, /DOWNLOAD_PAGE:String = CommunityServer\.ADDRESS \+ "download";/);
  assert.deepStrictEqual(check.match(/navigateToURL\([^;]*;/g), ['navigateToURL(new URLRequest(DOWNLOAD_PAGE),"_blank");']);
  assert.match(check, /static function openDownloadPage\(logger:ILogger\) : Boolean/, 'it must take no address');
  for (const name of ['game/gui/UpdateNotice.as', 'game/gui/page/TownPage.as', 'GameMainAir.as']) {
    assert.doesNotMatch(code(name), /navigateToURL/, name);
  }
});

test('the question carries nothing about the player', () => {
  const check = code('game/cfg/UpdateCheck.as');
  assert.match(check, /new URLRequest\(config\.gameServerUrl \+ "download\/version"\)/);
  // The only two things it reads from the game's settings, besides the log.
  const read = [...new Set(check.match(/config\.[\w.]+/g))].sort();
  assert.deepStrictEqual(read, ['config.gameServerUrl', 'config.logger', 'config.options.alwaysOffline']);
  const asked = [...check.matchAll(/request\.(\w+) = ([^;]+);/g)].map(found => `${found[1]}=${found[2]}`);
  assert.deepStrictEqual(asked.sort(), [
    'authenticate=false', 'cacheResponse=false', 'followRedirects=false', 'manageCookies=false', 'useCache=false', 'userAgent="BSF-Client"',
  ]);
});

test('the log gets a version only after it was checked', () => {
  const check = code('game/cfg/UpdateCheck.as');
  assert.deepStrictEqual(check.match(/[^\n]*loader\.data[^\n]*/g).map(line => line.trim()), [
    'var version:String = SetupVersion.clean(loader.data as String);',
  ]);
  for (const line of check.match(/[^\n]*logger\.(info|error)\([^\n]*/g)) {
    assert.doesNotMatch(line, /\.text|loader|event/, line.trim());
  }
});

test('the check starts last, and only a newer version shows the box', () => {
  const game = code('GameMainAir.as');
  const setup = functionBody(game, 'private function doSetup()');
  assert.match(setup, /updateCheck = new UpdateCheck\([^;]*;\s*updateCheck\.start\(\);\s*$/);
  const answer = functionBody(game, 'private function newestVersionHandler(');
  assert.match(answer, /if\(!version \|\| !SetupVersion\.isNewer\(version,SetupVersion\.NUMBER\)\)\s*\{\s*return;/);
});

test('the box shows only in the town', () => {
  const layOut = functionBody(code('game/gui/UpdateNotice.as'), 'private function layOut()');
  assert.match(layOut, /visible = config\.fsm && config\.fsm\.current is TownState;/);
});

test('a window that changes size places the box, and never stretches it', () => {
  const resize = functionBody(code('GameMainAir.as'), 'function resizeHandler()');
  assert.match(resize, /else if\(_loc1_ != privacyLine && _loc1_ != updateNotice\)\s*\{\s*_loc1_\.width = width;/);
  assert.match(resize, /updateNotice\.place\(width,height\);/);
});

test('leaving the town drops an answer that is still to come', () => {
  assert.match(functionBody(code('game/gui/page/TownPage.as'), 'function cleanup()'), /updateCheck\.cancel\(\);/);
});

test('the setup script has no version of its own, and refuses one', () => {
  const text = script('build-installer.ps1');
  const params = text.slice(text.indexOf('param('), text.indexOf('$RepoRoot'));
  assert.doesNotMatch(params, /\$Version/);
  assert.match(text, /\[CmdletBinding\(PositionalBinding = \$false\)\][^\n]*\nparam\(/, 'else -Version is taken without a word');
  // The original game's number is there to compare with. No other may be.
  assert.deepStrictEqual([...new Set(text.match(/\b\d+\.\d+\.\d+\b/g))], ['1.10.51']);
});

test('the build writes the version beside the bundle, where the setup script reads it', () => {
  const build = script('build.ps1');
  assert.ok(build.includes('Join-Path $SrcRoot "game\\cfg\\SetupVersion.as"'), 'it must read the source it compiles');
  assert.ok(build.includes('Join-Path $BuildDir "bundle\\setup-version.txt"'));
  assert.ok(script('build-installer.ps1').includes('Join-Path $BuildDir "bundle\\setup-version.txt"'));
});
