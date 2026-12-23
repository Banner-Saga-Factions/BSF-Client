// addon-classes.test.js: our build must not rely on a class that the game's add-ons replace (#95).
//
// Does NOT start the game. Run it on its own:
//
//   node --test tests/addon-classes.test.js
//
// The sound and Steam add-ons each carry their own 2013 copies of some of the game's classes. In the
// packaged game the sound add-on's Logger replaces ours, and the others probably do the same: a file
// in src/ with the same class name is compiled in and then never used. The debug launcher (run-adl.ps1)
// runs without the add-ons, so there our copy does run and everything looks fine. That is how the log
// cleaning of #95 passed every check and still leaked in the packaged game. See docs/architecture.md,
// "The add-ons replace same-named classes too".

'use strict';

const test = require('node:test');
const assert = require('node:assert');
const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');

const SRC = path.join(__dirname, '..', 'src');
const GAME = process.env.BSF_GAME_PATH || 'C:\\Program Files (x86)\\Steam\\steamapps\\common\\The Banner Saga Factions\\win32';

/** Every class in the two add-ons, from their catalog.xml files. They have not changed since 2013. */
const ADDON_CLASSES = [
  'air.fmod.ane.FmodFevPreloader',
  'air.fmod.ane.FmodFevResource',
  'air.fmod.ane.FmodFsbResource',
  'air.fmod.ane.FmodSoundDefBundle',
  'air.fmod.ane.FmodSoundDriver',
  'air.steamworks.ane.SteamworksAne',
  'engine.core.logging.ILogTarget',
  'engine.core.logging.ILogger',
  'engine.core.logging.Log',
  'engine.core.logging.Logger',
  'engine.core.logging.targets.DebugLogEvent',
  'engine.core.logging.targets.DebugLogTarget',
  'engine.core.util.Refcount',
  'engine.def.EngineJsonDef',
  'engine.resource.AssetIndex',
  'engine.resource.IResource',
  'engine.resource.Resource',
  'engine.resource.ResourceGroup',
  'engine.resource.ResourceManager',
  'engine.resource.ResourceMonitor',
  'engine.resource.ResourceTree',
  'engine.resource.URLBinaryResource',
  'engine.resource.URLResource',
  'engine.resource.def.DefResource',
  'engine.resource.event.ResourceLoadedEvent',
  'engine.resource.loader.IResourceLoader',
  'engine.resource.loader.IURLResourceLoader',
  'engine.resource.loader.URLResourceLoader',
  'engine.sound.IFevPreloader',
  'engine.sound.ISoundDefBundle',
  'engine.sound.ISoundDefBundleListener',
  'engine.sound.ISoundDriver',
  'engine.sound.NullSoundDefBundle',
  'engine.sound.NullSoundDriver',
  'engine.sound.SoundDriverEvent',
  'engine.sound.config.FmodSoundSystem',
  'engine.sound.config.ISoundSystem',
  'engine.sound.config.SoundSystemEvent',
  'engine.sound.def.ISoundDef',
  'engine.sound.def.ISoundLibrary',
  'engine.sound.def.SoundDef',
  'engine.sound.def.SoundLibrary',
  'engine.sound.def.SoundLibraryVars',
  'engine.sound.view.ISound',
  'engine.sound.view.ISoundController',
  'engine.sound.view.SampleSound',
  'engine.sound.view.SoundController',
  'engine.sound.view.StreamingSound',
  'engine.steamworks.ISteamworks',
  'engine.steamworks.SteamworksCallbackEvent',
];

/** Same name as an add-on class, and safe: our copy only repairs what the decompiler broke, so it
 *  does what the add-on's copy does. Never add a file here that changes what the game does. Each has
 *  the SHA-256 of its text, because players would not get an edit to it. */
const SAME_BEHAVIOUR = {
  'engine.resource.ResourceTree': '36b11e612d3c396910ecaf409b38fc0fd1c83b00ee32db4fee9f1b4a28f78568',
  'engine.sound.NullSoundDriver': '74e776439e7611706b3462f9ad53f0b7f71945d7373aba3a6a1e286fa51ab37e',
};

function patchedClasses() {
  return fs
    .readdirSync(SRC, { recursive: true })
    .map(String)
    .filter(file => file.endsWith('.as'))
    .map(file => file.slice(0, -3).split(/[\\/]/).join('.'));
}

test('no patched file has the same class name as one in an add-on', () => {
  const patched = patchedClasses();
  assert.ok(patched.length > 40, `only ${patched.length} patched files found: is src/ where this test looks?`);
  const replaced = patched.filter(name => ADDON_CLASSES.includes(name) && !(name in SAME_BEHAVIOUR));
  assert.deepStrictEqual(
    replaced,
    [],
    'in the packaged game an add-on\'s 2013 copy of these runs instead of ours: put the change in a class with a new name'
  );
});

test('the list of harmless ones has no leftovers', () => {
  const patched = patchedClasses();
  for (const name of Object.keys(SAME_BEHAVIOUR)) {
    assert.ok(patched.includes(name) && ADDON_CLASSES.includes(name), `${name} no longer needs its exception`);
  }
});

test('the harmless ones have not been edited', () => {
  for (const [name, expected] of Object.entries(SAME_BEHAVIOUR)) {
    const text = fs.readFileSync(`${path.join(SRC, ...name.split('.'))}.as`, 'utf8').replace(/\r\n/g, '\n');
    const actual = crypto.createHash('sha256').update(text).digest('hex');
    assert.strictEqual(actual, expected, `${name} was edited, but the packaged game runs the add-on's copy instead`);
  }
});

test('the list of add-on classes matches the installed game', t => {
  const extensions = path.join(GAME, 'META-INF', 'AIR', 'extensions');
  if (!fs.existsSync(extensions)) {
    t.skip(`the game is not installed at ${GAME}`);
    return;
  }
  const found = new Set();
  for (const id of fs.readdirSync(extensions)) {
    const catalog = fs.readFileSync(path.join(extensions, id, 'catalog.xml'), 'utf8');
    for (const [, name] of catalog.matchAll(/<def id="([^"]+)"/g)) {
      found.add(name.replace(':', '.'));
    }
  }
  assert.deepStrictEqual([...found].sort(), [...ADDON_CLASSES].sort());
});
