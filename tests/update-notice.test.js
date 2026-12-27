// update-notice.test.js: the notice of a newer version, and the "Updates" button (BSF-Client #139).
//
// Does NOT start the game. Run it on its own:
//
//   node --test tests/update-notice.test.js
//
// It runs SetupVersion.as and UpdateCheck.as, and reads the rest of the source. That the box and the button can be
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

/**
 * Runs the real UpdateCheck.as, with stand-ins for the parts of the AIR runtime it uses. AS3 finds a
 * class's own names without "this", so the whole class runs inside "with (self)".
 */
function updateCheck({ options = {}, gameServerUrl = 'http://server/', load = () => {} } = {}) {
  const seen = { log: [], answers: [], requests: [], closed: 0 };
  const emitter = () => {
    const heard = {};
    return {
      addEventListener: (type, handler) => { heard[type] = handler; },
      fire(type, event = {}) {
        assert.ok(heard[type], `nothing listens for ${type}`);
        heard[type]({ type, ...event });
      },
    };
  };
  const runtime = {
    CommunityServer: { ADDRESS: 'https://live/' },
    SetupVersion: setupVersion(),
    HTTPStatusEvent: { HTTP_STATUS: 'status' },
    ProgressEvent: { PROGRESS: 'progress' },
    Event: { COMPLETE: 'complete' },
    IOErrorEvent: { IO_ERROR: 'ioError' },
    SecurityErrorEvent: { SECURITY_ERROR: 'securityError' },
    TimerEvent: { TIMER_COMPLETE: 'time' },
    URLRequest: function (url) { this.url = url; },
    URLLoader: function () {
      seen.loader = Object.assign(this, emitter(), {
        load(request) { seen.requests.push(request); load(); },
        close() { seen.closed++; },
      });
    },
    Timer: function (delay, count) {
      seen.timer = Object.assign(this, emitter(), { delay, count, start() { this.running = true; }, stop() { this.running = false; } });
    },
  };
  const fields = {};
  const body = code('game/cfg/UpdateCheck.as')
    .replace(/^package [^\n]*\n\{/, '')
    .replace(/^\s*import [^\n]*$/gm, '')
    .replace(/public class UpdateCheck\s*\{/, '')
    .replace(/\}\s*\}\s*$/, '')
    .replace(/super\(\);/, '')
    .replace(/(?:public|private) (?:static )?(?:var|const) (\w+):\w+(?: = ([^;]+))?;/g, (_, name, value) => {
      fields[name] = null;
      return value ? `${name} = ${value};` : '';
    })
    .replace(/(?:public|private) (?:static )?function/g, 'function')
    .replace(/ as String\b/g, '')
    .replace(/(\w|\)) ?: ?(?:String|Boolean|int|void|Function|GameConfig|ILogger|Error|URLRequest|\w*Event)\b/g, '$1');
  const self = { ...runtime, ...fields };
  const make = new Function('self', `with (self) { ${body}\nreturn { UpdateCheck, start, cancel }; }`);
  const check = make(self);
  const logger = { info: line => seen.log.push(line), error: line => seen.log.push(line) };
  check.UpdateCheck.call(self, { logger, options, gameServerUrl }, version => seen.answers.push(version));
  return { ...check, seen };
}

/** One question, answered with this status and text. */
function answered(status, data) {
  const { start, seen } = updateCheck();
  start();
  seen.loader.fire('status', { status });
  seen.loader.data = data;
  seen.loader.fire('complete');
  return seen;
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

test('the question that is sent has an address and five switches, and nothing else', () => {
  const { start, seen } = updateCheck();
  start();
  assert.deepStrictEqual(seen.requests.map(request => ({ ...request })), [{
    url: 'http://server/download/version', followRedirects: false, manageCookies: false, useCache: false,
    cacheResponse: false, authenticate: false, userAgent: 'BSF-Client',
  }]);
});

test('a version comes back only from a good answer', () => {
  assert.deepStrictEqual(answered(200, '1.15.0\n').answers, ['1.15.0']);
  for (const [status, data] of [[404, '1.15.0'], [302, '1.15.0'], [0, '1.15.0'], [200, ''], [200, '<b>hello</b>']]) {
    const seen = answered(status, data);
    assert.deepStrictEqual(seen.answers, [null], `${status} ${data}`);
    assert.doesNotMatch(seen.log.join('\n'), /1\.15\.0|hello/, 'the log must not repeat what was refused');
  }
});

test('the callback runs once, however the question ends', () => {
  const ends = {
    'an endless answer': seen => seen.loader.fire('progress', { bytesLoaded: 65 }),
    'no connection': seen => seen.loader.fire('ioError'),
    'a refused connection': seen => seen.loader.fire('securityError'),
    'ten seconds': seen => seen.timer.fire('time'),
  };
  for (const [name, end] of Object.entries(ends)) {
    const { start, seen } = updateCheck();
    start();
    assert.ok(seen.timer.running && seen.timer.delay === 10000 && seen.timer.count === 1, 'the time limit must run');
    seen.loader.fire('progress', { bytesLoaded: 64 });
    assert.deepStrictEqual(seen.answers, [], `${name}: a short answer is not cut off`);
    end(seen);
    assert.deepStrictEqual([seen.answers, seen.closed, seen.timer.running], [[null], 1, false], name);
    seen.loader.fire('status', { status: 200 });
    seen.loader.data = '1.15.0';
    seen.loader.fire('complete');
    seen.loader.fire('ioError');
    assert.deepStrictEqual(seen.answers, [null], `${name}: what comes later is ignored`);
  }
});

test('without a server nothing is asked, and a question that cannot be sent is no answer', () => {
  for (const setup of [{ options: { alwaysOffline: true } }, { gameServerUrl: null }]) {
    const { start, seen } = updateCheck(setup);
    start();
    assert.deepStrictEqual([seen.requests, seen.answers], [[], [null]]);
  }
  const { start, seen } = updateCheck({ load: () => { throw new Error('no'); } });
  start();
  assert.deepStrictEqual(seen.answers, [null]);
});

test('a cancelled question never calls back', () => {
  const { start, cancel, seen } = updateCheck();
  start();
  cancel();
  seen.loader.fire('ioError');
  assert.deepStrictEqual([seen.answers, seen.closed], [[], 1]);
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
  assert.match(answer, /addChild\(updateNotice\);\s*$/);
});

test('the box shows only in the town, and asks again in every frame', () => {
  const notice = code('game/gui/UpdateNotice.as');
  assert.deepStrictEqual(notice.match(/\bvisible = [^;]*;/g), ['visible = showsTown();']);
  assert.match(functionBody(notice, 'private function layOut()'), /visible = showsTown\(\);/);
  assert.match(functionBody(notice, 'private function enterFrameHandler('), /^\s*layOut\(\);\s*$/);
  assert.match(functionBody(notice, 'public function UpdateNotice('), /addEventListener\(Event\.ENTER_FRAME,enterFrameHandler\);/);
  const showsTown = functionBody(notice, 'private function showsTown()');
  assert.match(showsTown, /!\(config\.fsm\.current is TownState\) \|\| !config\.pageManager \|\| config\.pageManager\.loading\)\s*\{\s*return false;/);
  assert.match(showsTown, /return page && !page\.overlay;/, 'the marketplace opens over the town');
});

test('a late answer leaves an open dialog alone', () => {
  const handler = functionBody(code('game/gui/page/TownPage.as'), 'private function updateCheckHandler(');
  assert.match(handler, /^\s*updateCheck = null;\s*if\(config\.dialogIsOpen\)\s*\{[^}]*return;\s*\}/, 'before anything is opened');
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
  assert.ok(build.includes('$BundleVersion = Join-Path $BuildDir "bundle\\setup-version.txt"'));
  const steps = [
    'Remove-Item $BundleVersion -ErrorAction Stop', '& $amxmlc', 'Write-Error "adt packaging failed."; exit 1',
    '[IO.File]::WriteAllText($BundleVersion, $SetupVersion)',
  ].map(step => build.indexOf(step));
  assert.ok(steps.every((at, i) => at > (steps[i - 1] ?? 0)), `an old number must go first, and a new one come last: ${steps}`);
  assert.ok(script('build-installer.ps1').includes('Join-Path $BuildDir "bundle\\setup-version.txt"'));
});
