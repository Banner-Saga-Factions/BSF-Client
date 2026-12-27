// turn-order-bar.test.js: the row of unit portraits must appear in every battle (BSF-Client #51).
//
// Does NOT start the game. Run it on its own:
//
//   node --test tests/turn-order-bar.test.js
//
// The battle screen (battle.swf) and the bar (battle_initiative.swf) can each carry their own copy
// of the class GuiInitiative. The battle screen then throws error #1034 or drops the bar without a
// word. These tests run our loading code against a battle screen that does each. They cannot show
// which one the real screen does: seeing the bar needs the game.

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

/** The body of one method: from its opening brace to the brace that closes it. */
function body(text, name) {
  const start = text.search(new RegExp(`function ${name}\\(`));
  assert.ok(start > 0, `no function ${name}`);
  const open = text.indexOf('{', start);
  return text.slice(open + 1, text.indexOf('\n      }\n', open));
}

const HELPER = 'game/gui/page/BattleHudPageLoadHelper.as';

/** Runs the real showInitiative and placeInitiative: without their types they are also JavaScript. */
function run({ recognised, throws = false, hud = true, bar = true }) {
  const text = code(HELPER);
  const plain = s => s.replace(/:(DisplayObject|MovieClip|IGuiInitiative|TypeError)\b/g, '').replace(/ as DisplayObject\b/g, '');
  const added = [];
  const logged = [];
  const config = { logger: { info: line => logged.push(line) } };
  const clip = { parent: null, x: 7, y: 7 };
  const screen = {
    addChild(child) {
      added.push(child);
      child.parent = screen;
    },
  };
  const guihud = {
    movieClip: screen,
    set initiative(value) {
      if (throws) throw new TypeError('Error #1034');
      if (recognised && value.parent !== screen) screen.addChild(value);
    },
  };
  const make = new Function(
    '_guihud', '_initiative', 'battleHudPage', 'config',
    `function placeInitiative() {${plain(body(text, 'placeInitiative'))}}
     function showInitiative() {${plain(body(text, 'showInitiative'))}}
     return { showInitiative, placeInitiative };`
  );
  const page = { width: 1280, height: 900 };
  const methods = make(hud ? guihud : null, bar ? clip : null, page, config);
  methods.showInitiative();
  return { added, clip, page, methods, logged };
}

test('a battle screen that does not recognise the bar still gets it, once, at the bottom left', () => {
  const { added, clip } = run({ recognised: false });
  assert.strictEqual(added.length, 1);
  assert.strictEqual(added[0], clip);
  assert.deepStrictEqual([clip.x, clip.y], [0, 900]);
});

test('a battle screen that throws on the bar still gets it, and the log says so', () => {
  const { added, clip, logged } = run({ recognised: false, throws: true });
  assert.deepStrictEqual(added, [clip]);
  assert.deepStrictEqual([clip.x, clip.y], [0, 900]);
  assert.match(logged.join('\n'), /1034/);
});

test('a battle screen that adds the bar itself does not get it twice', () => {
  assert.strictEqual(run({ recognised: true }).added.length, 1);
});

test('nothing happens until both the screen and the bar are loaded', () => {
  assert.strictEqual(run({ recognised: false, hud: false }).added.length, 0);
  assert.strictEqual(run({ recognised: false, bar: false }).added.length, 0);
});

test('the bar follows the bottom edge when the window changes size', () => {
  const { clip, page, methods } = run({ recognised: false });
  page.height = 600;
  methods.placeInitiative();
  assert.strictEqual(clip.y, 600);
  assert.match(body(code('game/gui/page/BattleHudPage.as'), 'resizeHandler'), /battleHudPageLoadHelper\.placeInitiative\(\);/);
});

test('whichever of the two files loads last shows the bar, before the bar is set up', () => {
  const text = code(HELPER);
  assert.match(body(text, 'hudLoadedHandler'), /showInitiative\(\);/);
  assert.match(body(text, 'initiativeLoadedHandler'), /showInitiative\(\);[\s\S]*_initiative\.init\(/);
});

test('the ability text and the "fled" message do not ask the battle screen for the bar', () => {
  assert.doesNotMatch(code('game/gui/InfoBarHelper.as'), /guihud/i);
});

test('the "?" help gets the bar only from the battle screen, which has none when it refused it', () => {
  const help = body(code('game/gui/page/BattleHudPage.as'), 'updateBattleHelp');
  assert.match(help, /updateHelp\(hornHelper\.horn,battleHudPageLoadHelper\.guihud\.initiative,/);
});
