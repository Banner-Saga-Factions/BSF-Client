// default-server.test.js: which server the game signs in to when its start options name none
// (BSF-Client #135).
//
// Does NOT start the game. Run it on its own:
//
//   node --test tests/default-server.test.js
//
// It only reads the source. That the game really signs in there needs the running game.
//
// Started with no options at all, as by a double-click, the game uses the community server. Started
// with options but no --server, it uses this PC.

'use strict';

const test = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const path = require('node:path');

const ROOT = path.join(__dirname, '..');
const SRC = path.join(ROOT, 'src');
const LIVE = 'https://bsf-server.duckdns.org/';
const THIS_PC = 'http://localhost:8082/';

/** Source with comments removed, so a rule about code never matches a sentence about it. */
function code(relative) {
  return fs
    .readFileSync(path.join(SRC, relative), 'utf8')
    .replace(/\r\n/g, '\n')
    .replace(/\/\*[\s\S]*?\*\//g, '')
    .replace(/^\s*\/\/.*$/gm, '');
}

/** Every .as file under src/, as paths relative to it, with forward slashes. */
function sources() {
  const files = fs
    .readdirSync(SRC, { recursive: true })
    .map(name => String(name).replace(/\\/g, '/'))
    .filter(name => name.endsWith('.as'));
  assert.ok(files.length > 50, `only ${files.length} source files found, so the search is not looking at src/`);
  return files;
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

test('no code in src/ names the old studio\'s servers', () => {
  const found = sources().filter(name => /stoicstudio/i.test(code(name)));
  assert.deepStrictEqual(found, []);
});

test('the live address is written once, in CommunityServer.as', () => {
  const found = sources().flatMap(name => (code(name).match(/duckdns/gi) || []).map(() => name));
  assert.deepStrictEqual(found, ['game/cfg/CommunityServer.as']);
  assert.ok(code('game/cfg/CommunityServer.as').includes(`ADDRESS:String = "${LIVE}";`));
});

test('the default options are the community server and straight into the game', () => {
  const text = code('game/cfg/CommunityServer.as');
  assert.match(functionBody(text, 'function launchOptions()'), /^\s*return \["--server",ADDRESS,"--factions"\];\s*$/);
});

test('the default options are used only when there are none, after the settings file is read', () => {
  const setup = functionBody(code('GameMainAir.as'), 'private function doSetup()');
  assert.strictEqual(setup.split('CommunityServer.').length - 1, 1, 'doSetup must use CommunityServer in one place');
  // The line above the check closes the settings file's own if/else, so this one is inside no condition.
  assert.match(
    setup,
    /ignoring AppInfo args[^\n]*\n {9}\}\n\s*?\n? {9}if\(args\.length == 0\)\s*\{[^{}]*args = CommunityServer\.launchOptions\(\);[^{}]*\}/
  );
  // The options tested for are the ones the game was really started with.
  assert.strictEqual(setup.split(/\bargs = /).length - 1, 2, 'doSetup must set args only from the start and from CommunityServer');
  assert.ok(setup.includes('args = invokeArguments.concat();'));
  const settingsFile = setup.indexOf('appInfo.ini["args"]');
  const defaults = setup.indexOf('CommunityServer.launchOptions()');
  const reader = setup.indexOf('parseArguments(args)');
  assert.ok(settingsFile >= 0 && settingsFile < defaults && defaults < reader);
});

test('--server is read, and handed on to the game', () => {
  const game = code('GameMainAir.as');
  assert.match(
    functionBody(game, 'private function parseArguments('),
    /if\(_loc18_ == "--server"\)\s*\{\s*serverOverridden = true;\s*server = param1\[\+\+_loc15_\];/
  );
  const setup = functionBody(game, 'private function doSetup()');
  assert.match(setup, /if\(server\)\s*\{\s*wrapper\.config\.gameServerUrl = server;/);
  // startLoading fills in this PC when it has no server yet.
  assert.ok(setup.indexOf('gameServerUrl = server;') < setup.indexOf('wrapper.startLoading();'));
});

test('options that name no server mean this PC', () => {
  assert.ok(code('game/cfg/CommunityServer.as').includes(`THIS_PC:String = "${THIS_PC}";`));
  const start = functionBody(code('game/cfg/GameConfig.as'), 'public function startLoading()');
  assert.match(
    start,
    /^\s*if\(!gameServerUrl\)\s*\{\s*if\(runMode != RunMode\.DEVELOPER\)\s*\{\s*gameServerUrl = CommunityServer\.THIS_PC;/
  );
  const users = sources().filter(name => /CommunityServer\.(ADDRESS|launchOptions)/.test(code(name)));
  assert.deepStrictEqual(users.sort(), ['GameMainAir.as', 'game/cfg/UpdateCheck.as', 'game/gui/PrivacyLine.as'], 'nothing else may reach for the live address');
});

test('the test starts always name a server, and by default this PC', () => {
  const launcher = fs.readFileSync(path.join(ROOT, 'scripts', 'run-adl.ps1'), 'utf8').replace(/\r\n/g, '\n');
  assert.ok(launcher.includes(`[string]$ServerUrl = "${THIS_PC}"`));
  // The first, unconditional list of options.
  assert.match(launcher, /\n\$gameArgs = @\(\n[^)]*"--server", \$ServerUrl,/);
  const driver = fs.readFileSync(path.join(__dirname, 'lib', 'game-session.js'), 'utf8');
  assert.ok(driver.includes(`process.env.BSF_SERVER_URL || '${THIS_PC}'`));
  assert.match(driver, /'-ServerUrl', this\.options\.serverUrl,/);
});
