// installer-name.test.js: our version's own name and icon (BSF-Client #136).
//
// Does NOT start the game. Run it on its own:
//
//   node --test tests/installer-name.test.js
//
// It only reads files. It cannot show what Windows draws, or what an update over an older copy leaves behind.

'use strict';

const test = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const path = require('node:path');

const NAME = 'Factions (The Banner Saga Community Version)';
const OLD_NAME = 'The Banner Saga Factions (Community Server)';
const ICON = 'bsf-community.ico';

const root = path.join(__dirname, '..');
const read = relative => fs.readFileSync(path.join(root, relative), 'utf8').replace(/\r\n/g, '\n');

const iss = () => read('installer/bsf-factions.iss').replace(/^\s*;.*$/gm, '');

/** The lines of one [Section] of the installer script, comments and blank lines left out. */
function section(name) {
  const found = iss().split(/^\[(\w+)\]$/m);
  const at = found.indexOf(name);
  assert.ok(at > 0, `the installer script has no [${name}] section`);
  return found[at + 1].split('\n').filter(line => line.trim() !== '');
}

test('the setup, the page before installing and the window title use one name', () => {
  assert.ok(iss().includes(`#define AppName "${NAME}"\n`), 'AppName');
  assert.ok(read('scripts/build-installer.ps1').includes(`\n${NAME} - version $Version\n`), 'the page before installing');
  assert.ok(read('META-INF/AIR/application.xml').includes(`<title>${NAME}</title>`), 'the window title');
});

test('the IDs that tie versions and saved games together are unchanged', () => {
  assert.ok(section('Setup').includes('AppId={{C3815D4A-7F3C-4C3B-819D-3C85992BFDA9}'));
  assert.ok(read('META-INF/AIR/application.xml').includes('<id>TheBannerSagaFactions</id>'));
});

test('a new version removes the two old shortcuts, and the small update file also the old program files', () => {
  assert.deepStrictEqual(section('InstallDelete'), [
    `Type: files; Name: "{userprograms}\\${OLD_NAME}.lnk"`,
    `Type: files; Name: "{userdesktop}\\${OLD_NAME}.lnk"`,
    '#ifdef UpdateOnly',
    'Type: filesandordirs; Name: "{app}\\win32\\*"',
    '#endif',
  ]);
});

test('the shortcuts, "Apps & features" and the setup file show the new icon', () => {
  assert.ok(section('Setup').includes(`SetupIconFile=${ICON}`));
  assert.ok(section('Setup').includes(`UninstallDisplayIcon={app}\\${ICON}`));
  assert.ok(section('Files').includes(`Source: "${ICON}"; DestDir: "{app}"; Flags: ignoreversion`));
  const shortcuts = section('Icons');
  assert.strictEqual(shortcuts.length, 2);
  for (const line of shortcuts) assert.ok(line.includes(`; IconFilename: "{app}\\${ICON}"`), line);
});

test('the icon file holds all seven sizes', () => {
  const file = fs.readFileSync(path.join(root, 'installer', ICON));
  assert.deepStrictEqual([file.readUInt16LE(0), file.readUInt16LE(2)], [0, 1], 'not an .ico file');
  const sizes = [];
  for (let i = 0; i < file.readUInt16LE(4); i++) {
    const at = 6 + 16 * i;
    const [width, height] = [file[at] || 256, file[at + 1] || 256];
    assert.strictEqual(width, height);
    assert.ok(file.readUInt32LE(at + 12) + file.readUInt32LE(at + 8) <= file.length, 'the file is cut short');
    sizes.push(width);
  }
  assert.deepStrictEqual(sizes.sort((a, b) => a - b), [16, 24, 32, 48, 64, 128, 256]);
});
