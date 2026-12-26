// saved-parties.test.js: the rules behind the saved-party buttons (#91).
//
// Does NOT start the game. Run it on its own:
//
//   node --test tests/saved-parties.test.js
//
// The first half runs src/game/session/SavedParties.as itself: without its type labels that file is also
// JavaScript. The second half only reads source. That the panel can be seen and used, and that a loaded
// party survives a restart, needs the running game.

'use strict';

const test = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const path = require('node:path');

/** Source with comments removed, so a rule about code never matches a sentence about it. */
function code(relative) {
  return fs
    .readFileSync(path.join(__dirname, '..', 'src', relative), 'utf8')
    .replace(/\r\n/g, '\n')
    .replace(/\/\*[\s\S]*?\*\//g, '')
    .replace(/^\s*\/\/.*$/gm, '');
}

function loadRules() {
  const text = code('game/session/SavedParties.as');
  const start = text.indexOf('{', text.indexOf('public class SavedParties')) + 1;
  const end = text.lastIndexOf('}', text.lastIndexOf('}') - 1);
  const body = text
    .slice(start, end)
    .replace(/public static const /g, 'var ')
    .replace(/public static function/g, 'function')
    .replace(/\s+is Array\b/g, ' instanceof Array')
    .replace(/\s*:\s*(String|int|Array|Object)\b(?!\()/g, '');
  return new Function(`${body}\nreturn { fromReply, unitsToLoad, cleanName, escapeHtml };`)();
}

const rules = loadRules();

test('the list becomes five slots, in slot order, empty ones null', () => {
  const slots = rules.fromReply({ parties: [{ slot: 3, name: 'B', party: ['b'], power: 1, missing: ['b'] }, { slot: 0, name: 'A', party: ['a'], power: 1, missing: [] }] });
  assert.deepStrictEqual(slots, [
    { name: 'A', party: ['a'], missing: [] },
    null,
    null,
    { name: 'B', party: ['b'], missing: ['b'] },
    null,
  ]);
  assert.deepStrictEqual(rules.fromReply({ parties: [] }), [null, null, null, null, null]);
});

test('a reply that is not a list is a failure, not five empty slots', () => {
  for (const reply of [null, undefined, {}, { error: 'no' }, []]) assert.strictEqual(rules.fromReply(reply), null);
});

test('only units the player still has are loaded, in the saved order', () => {
  const roster = ['c', 'a', 'b', 'reused'];
  const load = (party, missing = []) => rules.unitsToLoad({ party, missing }, roster);
  assert.deepStrictEqual(load(['a', 'b', 'c']), ['a', 'b', 'c']);
  assert.deepStrictEqual(load(['a', 'gone', 'c']), ['a', 'c'], 'not in the game’s own roster');
  assert.deepStrictEqual(load(['a', 'b'], ['b']), ['a'], 'called missing by the server');
  assert.deepStrictEqual(load(['gone', 'b'], ['b']), []);
  assert.deepStrictEqual(load(['a', 'b', 'a']), ['a', 'b'], 'the same unit twice');
});

test('a name is trimmed, cut to 24 letters, and blank means none', () => {
  assert.strictEqual(rules.cleanName('  Ranked  '), 'Ranked');
  assert.strictEqual(rules.cleanName(' \t \n'), '');
  assert.strictEqual(rules.cleanName('\0x\0'), 'x');
  assert.strictEqual(rules.cleanName('W'.repeat(30)).length, 24);
  assert.strictEqual(rules.cleanName('a'.repeat(23) + '  b'), 'a'.repeat(23));
});

test('a name cannot change how a dialog is drawn', () => {
  assert.strictEqual(rules.escapeHtml('<b>&'), '&lt;b&gt;&amp;');
  const panel = code('game/gui/SavedPartiesPanel.as');
  for (const line of panel.split('\n').filter(l => /\b(tell|ask)\("/.test(l))) {
    assert.doesNotMatch(line.replaceAll('escapeHtml(saved.name)', ''), /saved\.name|partyName/, `a dialog shows a raw name: ${line.trim()}`);
  }
  assert.ok(panel.includes('var shownName:String = SavedParties.escapeHtml(saved.name);'), 'the name Load shows is not made safe');
});

test('the three requests use the server’s addresses and fields and are never re-sent', () => {
  for (const [file, address, method, body] of [
    ['SavedPartiesFetchTxn', 'services/roster/parties', 'GET', 'null'],
    ['SavePartyTxn', 'services/roster/parties/save', 'POST', '{"slot":slot,"name":partyName,"party":party}'],
    ['DeletePartyTxn', 'services/roster/parties/delete', 'POST', '{"slot":slot}'],
  ]) {
    const text = code(`game/session/actions/${file}.as`);
    assert.ok(text.includes(`PATH:String = "${address}";`), file);
    assert.ok(text.replace(/\s/g, '').includes(`super(PATH+credentials.urlCred,HttpRequestMethod.${method},${body},callback,logger);`), file);
    assert.doesNotMatch(text, /resendOnFail/, file);
  }
});

test('Load filters the units before it touches the party', () => {
  const panel = code('game/gui/SavedPartiesPanel.as');
  const load = panel.slice(panel.indexOf('function loadParty('), panel.indexOf('function askToSave('));
  const order = ['unitsToLoad(', 'ids.length == 0', 'partyLimitsExceeded', 'config.legend.party.reset(party)', 'roster.updateParty()'].map(step => load.indexOf(step));
  assert.ok(order.every(at => at > 0), String(order));
  assert.deepStrictEqual(order, [...order].sort((a, b) => a - b));
});

test('the panel is only made where a changed party reaches the server, and goes with the screen', () => {
  const page = code('game/gui/page/ProvingGroundsPage.as');
  assert.match(page, /if\(config\.factions && !config\.accountInfo\.tutorial && !_loc1_\.guiConfig\.disabled\)\s*\{\s*savedParties = new SavedPartiesPanel\(/);
  const cleanup = page.slice(page.indexOf('function cleanup()'));
  assert.ok(cleanup.indexOf('savedParties.close();') < cleanup.indexOf('super.cleanup();'));
});
