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
  assert.match(code('game/gui/PrivacyLine.as'), /ADDRESS:String = "https:\/\/bsf-server\.duckdns\.org\/privacy";/);
});

test('every launch gets the line, after everything else is added', () => {
  const text = code('GameMainAir.as');
  const setup = text.slice(text.indexOf('private function doSetup()'), text.indexOf('private function parseParties('));
  assert.match(setup, /\n {9}addChild\(privacyLine\);\s*\}\s*$/, 'must be the last step of doSetup, inside no condition');
});

test('the game asks no address for news at launch', () => {
  const text = code('game/cfg/GameConfig.as');
  assert.doesNotMatch(text, /URLLoader|URLRequest|news\.json/);
  assert.match(text, /news = new NewsDef\(\);/, 'the news popup reads this, so it must never be empty');
});
