// privacy-line.test.js: the privacy policy's address, and no call to the old studio at launch
// (BSF-Custom-Server #377).
//
// Does NOT start the game. Run it on its own:
//
//   node --test tests/privacy-line.test.js
//
// It only reads the source. That the line can be seen, clicked and closed needs the running game.

'use strict';

const test = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const path = require('node:path');

/** Source with comments removed, so a rule about code never matches a sentence about it. */
function code(relative) {
  return fs
    .readFileSync(path.join(__dirname, '..', 'src', relative), 'utf8')
    .replace(/\/\*[\s\S]*?\*\//g, '')
    .replace(/^\s*\/\/.*$/gm, '');
}

test('the game shows the address the policy is published at', () => {
  assert.match(code('game/cfg/CommunityServer.as'), /ADDRESS:String = "https:\/\/bsf-server\.duckdns\.org\/";/);
  assert.match(code('game/gui/PrivacyLine.as'), /ADDRESS:String = CommunityServer\.ADDRESS \+ "privacy";/);
});

test('every launch gets the line, after everything else is added', () => {
  const text = code('GameMainAir.as');
  const setup = text.slice(text.indexOf('private function doSetup()'), text.indexOf('private function newestVersionHandler('));
  // Only the check for a newer version comes after it, and that adds nothing until it is answered (#139).
  assert.match(
    setup,
    /\n {9}addChild\(privacyLine\);\s*updateCheck = new UpdateCheck\([^;]*;\s*updateCheck\.start\(\);\s*\}\s*$/,
    'must be the last thing doSetup adds, inside no condition'
  );
});

test('a window that changes size places the line, and never stretches it', () => {
  const text = code('GameMainAir.as');
  const resize = text.slice(text.indexOf('function resizeHandler()'), text.indexOf('function addedToStageHandler('));
  assert.match(resize, /else if\(_loc1_ != privacyLine && _loc1_ != updateNotice\)\s*\{\s*_loc1_\.width = width;/);
  assert.match(resize, /privacyLine\.place\(width,height\);/);
});

test('the game asks no address for news at launch', () => {
  const text = code('game/cfg/GameConfig.as');
  assert.doesNotMatch(text, /URLLoader|URLRequest|news\.json/);
  assert.match(text, /news = new NewsDef\(\);/, 'the news popup reads this, so it must never be empty');
});

test('no news means no news window', () => {
  const text = code('game/cfg/GameConfig.as');
  const start = text.indexOf('public function showNews()');
  assert.ok(start > 0, 'GameConfig.as no longer has showNews');
  // Runs the real function: without its types it is also JavaScript.
  const body = text.slice(text.indexOf('{', start) + 1, text.lastIndexOf('}', text.lastIndexOf('}', text.lastIndexOf('}') - 1) - 1));
  const run = new Function('news', 'globalPrefs', 'pageManager', 'logger', body.replace(/:(Date|int)\b/g, ''));
  const call = entries => {
    const done = [];
    const news = {
      entries,
      getLastDate: () => (entries.length ? entries[entries.length - 1].date : null),
      findFirstIndexAfterDate: () => -1,
    };
    const prefs = { getPref: () => null, setPref: name => done.push(name) };
    run(news, prefs, { showNews: () => done.push('window') }, { info() {} });
    return done;
  };
  assert.deepStrictEqual(call([]), [], 'an empty list must open nothing and save nothing');
  assert.deepStrictEqual(call([{ date: new Date() }]), ['news_date', 'window'], 'real news must still open it');
});
