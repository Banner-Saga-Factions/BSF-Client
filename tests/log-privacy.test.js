// log-privacy.test.js: secrets and personal details stay out of the game's log (#64, #95).
//
// Does NOT start the game. Run it on its own:
//
//   node --test tests/log-privacy.test.js
//
// (Plain `node --test` runs every test here, and first-battle.test.js starts the real game.)
//
// HOW IT RUNS ACTIONSCRIPT. The cleaning rules live in src/engine/core/logging/LogPrivacy.as.
// That class is written in the part of ActionScript that is also JavaScript once the type labels
// (`name:String`) are removed, so this file removes them and runs the real source. It is not a
// copy of the rules. What it cannot show is a difference between the two languages' pattern
// matching, or that the built game uses the class: that needs the check in the packaged game. The
// debug launcher is not enough (tests/addon-classes.test.js says why).

'use strict';

const test = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const path = require('node:path');

const ROOT = path.join(__dirname, '..');

function source(relative) {
  return fs.readFileSync(path.join(ROOT, 'src', relative), 'utf8').replace(/\r\n/g, '\n');
}

/** Source with comments removed, so a rule about code never matches a sentence about it. */
function code(relative) {
  return source(relative)
    .replace(/\/\*[\s\S]*?\*\//g, '')
    .replace(/^\s*\/\/.*$/gm, '');
}

function modBridgeList(name) {
  const found = new RegExp(`static const ${name}:Array = (\\[[^\\]]*\\]);`).exec(source('engine/mod/ModBridge.as'));
  assert.ok(found, `ModBridge.as no longer declares ${name}`);
  return JSON.parse(found[1]);
}

function loadLogPrivacy(folders = {}) {
  const text = source('engine/core/logging/LogPrivacy.as');
  const start = text.indexOf('{', text.indexOf('public class LogPrivacy')) + 1;
  const end = text.lastIndexOf('}', text.lastIndexOf('}') - 1);
  const body = text
    .slice(start, end)
    .replace(/\/\*[\s\S]*?\*\//g, '')
    .replace(/(public|private) static (const|var) /g, 'var ')
    .replace(/(public|private) static function/g, 'function')
    .replace(/\s*:\s*(String|int|Boolean|Array|RegExp|void|File|Error)\b/g, '');
  // Adobe's File, as far as LogPrivacy uses it. Its web address also encodes # , ; = and @, which
  // encodeURI leaves alone (seen in AIR 51.3.2).
  function File(nativePath) {
    this.nativePath = nativePath;
    const forward = nativePath.split('\\').join('/');
    const encoded = encodeURI(forward).replace(/[#,;=@]/g, c => '%' + c.charCodeAt(0).toString(16).toUpperCase());
    this.url = (forward.startsWith('//') ? 'file:' : forward.startsWith('/') ? 'file://' : 'file:///') + encoded;
  }
  File.userDirectory = new File(folders.user || 'C:\\Users\\Jean Luc');
  File.applicationStorageDirectory = new File(
    folders.storage || 'C:\\Users\\Jean Luc\\AppData\\Roaming\\TheBannerSagaFactions\\Local Store'
  );
  const ModBridge = {
    SECRET_FIELDS: modBridgeList('SECRET_FIELDS'),
    QUOTED_SECRET_FIELDS: modBridgeList('QUOTED_SECRET_FIELDS'),
    REDACTED: '[redacted]',
  };
  return new Function('File', 'ModBridge', `${body}\nreturn { scrub: scrub, protect: protect, chatText: typeof chatText === 'function' ? chatText : null };`)(File, ModBridge);
}

const KEY = '0123456789abcdef0123456789abcdef';
const STEAM_ID = '76561198012345678';

// ---------------------------------------------------------------------------
// The cleaning rules
// ---------------------------------------------------------------------------

test('a session key never survives inside a web address, registered or not', () => {
  const { scrub } = loadLogPrivacy();
  for (const line of [
    `TxnGet onResponseReceived ERROR url=services/game/${KEY} ok=false status=429 response=Too Many Requests`,
    `HttpRequest.onUrlIoError [IOErrorEvent text="Error #2032: Stream Error. URL: http://host/services/game/${KEY}"]`,
    `HttpRequest.onUrlHttpStatus GET http://host/services/session/steam/overlay/${KEY}/true: [HTTPStatusEvent]`,
    `response=Cannot POST /services/chat/global/${KEY}`,
  ]) {
    const cleaned = scrub(line);
    assert.ok(!cleaned.includes(KEY), cleaned);
    assert.ok(cleaned.includes('/[session key]'), cleaned);
  }
  assert.match(scrub(`url=services/game/${KEY} ok=false status=429`), /url=services\/game\/\[session key\] ok=false status=429/);
});

test('a registered secret is removed wherever it appears', () => {
  const { scrub, protect } = loadLogPrivacy();
  protect(KEY, '[session key]');
  protect('14000000ABCDEF', '[Steam proof]');
  assert.strictEqual(scrub(`Assigned SessionKey ${KEY}`), 'Assigned SessionKey [session key]');
  assert.strictEqual(scrub('ticket 14000000ABCDEF twice 14000000ABCDEF'), 'ticket [Steam proof] twice [Steam proof]');
});

test('an empty or very short value is not registered, or it would blank ordinary text', () => {
  const { scrub, protect } = loadLogPrivacy();
  protect(null, '[x]');
  protect('', '[x]');
  protect('123', '[x]');
  assert.strictEqual(scrub('turn 123 of battle'), 'turn 123 of battle');
});

test('every secret field the mod bridge hides is hidden in a logged message, even a broken one', () => {
  const { scrub } = loadLogPrivacy();
  const fields = [...modBridgeList('SECRET_FIELDS'), ...modBridgeList('QUOTED_SECRET_FIELDS')];
  assert.ok(fields.includes('steam_ticket'), 'the sign-out request sends the Steam proof as steam_ticket');
  for (const field of fields) {
    for (const line of [
      `Failed to process JSON response: {"${field}":"s3cret-value","turn":4}`,
      `{"${field}" : "s3cret-value`,
      `{"${field}":"s3\\"s3cret-value","turn":4}`,
      `{"${field}":{"inner":"s3cret-value"}}`,
      `{"${field}":["s3cret-value","s3cret-value"],"turn":4}`,
    ]) {
      assert.ok(!scrub(line).includes('s3cret-value'), `${line} -> ${scrub(line)}`);
    }
  }
  assert.match(scrub('{"session_key":"abc","turn":4}'), /"turn":4/);
});

test('chat text and player names are hidden in a logged message; battle details stay', () => {
  const { scrub } = loadLogPrivacy();
  const chat = JSON.stringify([
    { class: 'tbs.srv.chat.ChatMsg', msg: 'meet me, "friend" ] } ok', room: 'global', user: 42, username: 'Bjorn' },
    { class: 'tbs.srv.chat.ChatRoomMsg', display_name: 'Bjorn', room: 'global', entered: true },
  ]);
  const cleaned = scrub(`GameFsm INCOMING MSG TownState: ${chat}`);
  assert.ok(!/Bjorn|meet me|friend/.test(cleaned), cleaned);
  assert.ok(cleaned.includes('"room":"global"') && cleaned.includes('"user":42'), cleaned);

  const move = '{"class":"tbs.srv.battle.data.client.BattleMoveData","user_id":42,"battle_id":"00112233445566778899","turn":3,"entity":"42+0+raidmaster","tiles":[{"x":1,"y":2}]}';
  assert.strictEqual(scrub(`BattleFsm SILENTLY EAT OLD TURN ${move}`), `BattleFsm SILENTLY EAT OLD TURN ${move}`);
});

test('names printed as plain text by two stock lines are hidden', () => {
  const { scrub } = loadLogPrivacy();
  assert.strictEqual(scrub('    OPPONENT_NAME: Bjorn the Bold'), '    OPPONENT_NAME: [name]');
  assert.strictEqual(scrub('SteamFriends_GetPersonaName RESULT Bjorn'), 'SteamFriends_GetPersonaName RESULT [name]');
});

test('a chat line gives only its length, unless the server itself wrote it', () => {
  const { chatText } = loadLogPrivacy();
  assert.strictEqual(chatText(42, 'Bjorn', 'meet me'), '7 characters');
  assert.strictEqual(chatText(42, 'Bjorn', null), '0 characters');
  // The game's own "FRIEND has logged in" line has user 0 and holds a friend's name.
  assert.strictEqual(chatText(0, 'FRIEND', 'Bjorn has logged in.'), '20 characters');
  assert.strictEqual(chatText(42, '[server]', 'meet me'), '7 characters');
  const notice = 'Battle results could not be saved';
  assert.strictEqual(chatText(0, '[server]', notice), 'from the server: ' + notice);
  assert.match(code('engine/session/Chat.as'), /LogPrivacy\.chatText\(param1\.user,param1\.username,param1\.msg\)\);/);
});

test('a Steam ID keeps only its last four digits', () => {
  const { scrub } = loadLogPrivacy();
  for (const line of [
    `SteamUser_GetSteamID RESULT ${STEAM_ID}`,
    `StartState.handleEnteredState $$ STEAM ID=${STEAM_ID}, account 52079950`,
    `{"steam_id":"${STEAM_ID}"}`,
    `parsing arg ${STEAM_ID}`,
    // The range runs up to 76561202255233023, so newer accounts start 7656120.
    'steam=76561200012345678',
  ]) {
    const cleaned = scrub(line);
    assert.doesNotMatch(cleaned, /\d{17}/);
    assert.ok(cleaned.includes('[Steam ID ending 5678]'), cleaned);
  }
});

test('the Windows user name is hidden in every way a path is written', () => {
  const { scrub } = loadLogPrivacy();
  for (const line of [
    'AirAppInfo.loadIni checking for iniFile: file:///C:/Users/Jean%20Luc/tbs_config.ini',
    'Writing logfile to C:\\Users\\Jean Luc\\AppData\\Roaming\\TheBannerSagaFactions\\Local Store\\logs\\A-0.log.txt',
    'cwd=file:///c:/users/jean luc/Games',
    '{"path":"C:\\\\Users\\\\Jean Luc\\\\x"}',
    'Failure at C:\\Users\\JEANLU~1\\AppData\\Local\\Temp\\x.as',
  ]) {
    const cleaned = scrub(line);
    assert.ok(!/jean/i.test(cleaned), cleaned);
  }
  assert.strictEqual(
    scrub('AirAppInfo.loadIni checking for iniFile: file:///C:/Users/Jean%20Luc/tbs_config.ini'),
    'AirAppInfo.loadIni checking for iniFile: file:///[user folder]/tbs_config.ini'
  );
});

test('a user folder outside C:\\Users is hidden too', () => {
  const windows = loadLogPrivacy({ user: 'D:\\Profiles\\sigrid', storage: '\\\\server\\homes\\sigrid\\Local Store' });
  assert.ok(!windows.scrub('loading D:/Profiles/sigrid/tbs_config.ini').includes('sigrid'));
  assert.ok(!windows.scrub('Writing logfile to \\\\server\\homes\\sigrid\\Local Store\\logs').includes('sigrid'));
  const encoded = loadLogPrivacy({ user: 'D:\\Profiles\\Ann@Zee', storage: 'D:\\Profiles\\Ann@Zee\\Local Store' });
  assert.strictEqual(
    encoded.scrub('cwd=file:///D:/Profiles/Ann%40Zee/Games'),
    'cwd=file:///[user folder]/Games'
  );
  const mac = loadLogPrivacy({ user: '/Users/sigrid', storage: '/Users/sigrid/Library/x' });
  assert.ok(!mac.scrub('file:///Users/sigrid/tbs_config.ini').includes('sigrid'));
});

test('ordinary lines are left exactly as they were', () => {
  const { scrub } = loadLogPrivacy();
  for (const line of [
    'GAME START Wed Dec 23 2026',
    'BattleSyncData DIVERGENCE detected at turn 7',
    'BattleTxnKillSend 00112233445566778899, killed=42/42+0+raidmaster by 77/77+1+archer',
    'CONFIG assets=file://C:/Program Files (x86)/Steam/steamapps/common/The Banner Saga Factions/assets/',
    'Credentials.sessionKey 42 received, 32 characters',
    'Turn Hash: 123456789\n42+0+raidmaster str=9',
  ]) {
    assert.strictEqual(scrub(line), line);
  }
  assert.strictEqual(scrub(null), null);
  assert.strictEqual(scrub(''), '');
});

// ---------------------------------------------------------------------------
// The places that use them
// ---------------------------------------------------------------------------

test('CleaningLogger cleans every line, at all three levels, before any target sees it', () => {
  const text = code('engine/core/logging/CleaningLogger.as');
  assert.match(text, /class CleaningLogger extends Logger/);
  for (const level of ['debug', 'info', 'error']) {
    assert.match(
      text,
      new RegExp(`override public function ${level}\\(param1:String\\)[^}]*super\\.${level}\\(LogPrivacy\\.scrub\\(param1\\)\\);`),
      `${level}() does not clean its text`
    );
    // Any other way out of the class would be a line that was never cleaned.
    assert.strictEqual(text.split(`super.${level}(`).length, 2, `${level}() passes text on twice`);
  }
});

test('the logger the game writes its log through is the cleaning one', () => {
  // Not Log.getLogger: that makes a plain Logger, and in the packaged game the sound add-on's own.
  const text = code('game/view/GameWrapper.as');
  assert.match(text, /logger = new CleaningLogger\("TBS-" \+ param1\);/);
  // This hands it to AppInfo, which adds the log file to it.
  assert.match(text, /param2\.init\(logger\);/);
});

test('no patched file makes a plain logger', () => {
  // MockGuiContext is test code that nothing in the game uses.
  // The stock GameConfig gives a missing text table a logger that writes nowhere; only that one is let through.
  const silent = 'new Locale(new Logger("/dev/null"))';
  const makers = fs
    .readdirSync(path.join(ROOT, 'src'), { recursive: true })
    .map(file => String(file).split(path.sep).join('/'))
    .filter(file => file.endsWith('.as') && file !== 'game/gui/mock/MockGuiContext.as')
    .filter(file => /new Logger\(|Log\.getLogger/.test(code(file).replace(silent, '')));
  assert.deepStrictEqual(makers, []);
});

test('the lines that existed to print a secret or a chat message no longer do', () => {
  const loggedIn = file =>
    code(file)
      .split('\n')
      .filter(line => /(logger|param3)\.(info|debug|error)\(/.test(line))
      .join('\n');

  const chatLines = loggedIn('engine/session/Chat.as').replace(/LogPrivacy\.chatText\([^()]*\)/, '');
  assert.doesNotMatch(chatLines, /\+ param1\)|username|display_name|\.msg \+|\.msg\)/);
  // A length is fine; the value itself is not.
  assert.doesNotMatch(loggedIn('engine/session/Credentials.as'), /vbb_name|displayName|\+ (sessionKey|param1)\)/);
  assert.doesNotMatch(loggedIn('game/session/actions/AuthTxn.as'), /credentials\./);
  assert.doesNotMatch(loggedIn('game/session/actions/LogoutTxn.as'), /urlCred|sessionKey/);
  assert.doesNotMatch(loggedIn('game/session/states/AuthState.as'), /vbb_name|displayName/);
  assert.doesNotMatch(loggedIn('game/session/states/PreAuthState.as'), /steamAuthTicket(?!Handle| \?|\.length)/);
});

test('each secret is registered as soon as the game holds it', () => {
  const credentials = code('engine/session/Credentials.as');
  assert.ok(credentials.indexOf('LogPrivacy.protect(param1') > 0);
  assert.ok(credentials.indexOf('LogPrivacy.protect(param1') < credentials.indexOf('logger.info("Credentials.sessionKey'));
  assert.match(code('game/session/states/PreAuthState.as'), /LogPrivacy\.protect\(credentials\.steamAuthTicket,/);
  assert.match(code('game/session/states/DiscordSignIn.as'), /LogPrivacy\.protect\(key,/);
});

test('text that is cut short is cleaned before the cut, so half a key cannot slip through', () => {
  assert.match(code('engine/core/http/HttpAction.as'), /LogPrivacy\.scrub\(m_response\)\.substring\(0,500\)/);
  assert.match(code('engine/mod/ModBridge.as'), /LogPrivacy\.scrub\(line\)\.substring\(0,200\)/);
});

test('the mod bridge sends the helper program no session key in a web address', () => {
  const text = code('engine/mod/ModBridge.as');
  assert.strictEqual((text.match(/"url":LogPrivacy\.scrub\(url\)/g) || []).length, 2);
  assert.doesNotMatch(text, /"url":url/);
});

// ---------------------------------------------------------------------------
// Errors that nothing caught (#125)
// ---------------------------------------------------------------------------

/** A fresh UncaughtErrorLine: its counts are kept for the whole run of the game. */
function loadUncaughtErrorLine() {
  const text = source('engine/core/logging/UncaughtErrorLine.as');
  const start = text.indexOf('{', text.indexOf('public class UncaughtErrorLine')) + 1;
  const end = text.lastIndexOf('}', text.lastIndexOf('}') - 1);
  const body = text
    .slice(start, end)
    .replace(/\/\*[\s\S]*?\*\//g, '')
    .replace(/(public|private) static (const|var) /g, 'var ')
    .replace(/(public|private) static function/g, 'function')
    .replace(/\s*:\s*(String|int|Boolean|Object)\b/g, '');
  return new Function(`${body}\nreturn next;`)();
}

test('an error that nothing caught is logged by its kind, number and count only', () => {
  const next = loadUncaughtErrorLine();
  assert.strictEqual(next('TypeError', 1034), 'Nothing caught this error: TypeError #1034 (time 1)');
  assert.strictEqual(next('TypeError', 1034), 'Nothing caught this error: TypeError #1034 (time 2)');
  assert.strictEqual(
    next('flash.errors::IllegalOperationError', 0),
    'Nothing caught this error: IllegalOperationError, no number (time 1)'
  );
});

test('an error on every frame for an hour gives ten lines', () => {
  const next = loadUncaughtErrorLine();
  const lines = [];
  for (let i = 0; i < 216000; i++) {
    const line = next('TypeError', 1009);
    if (line !== null) lines.push(line);
  }
  assert.strictEqual(lines.length, 10);
  assert.strictEqual(lines[9], 'Nothing caught this error: TypeError #1009 (time 100000)');
});

test('a second kind of error is still logged while the first one repeats', () => {
  const next = loadUncaughtErrorLine();
  for (let i = 0; i < 50; i++) next('TypeError', 1009);
  assert.strictEqual(next('TypeError', 1009), null);
  assert.strictEqual(next('TypeError', 1034), 'Nothing caught this error: TypeError #1034 (time 1)');
  assert.strictEqual(next('ReferenceError', 1009), 'Nothing caught this error: ReferenceError #1009 (time 1)');
});

test('one run of the game logs at most 200 of these lines, and the last one says so', () => {
  const next = loadUncaughtErrorLine();
  const lines = [];
  for (let number = 1; number <= 1000; number++) {
    const line = next('Error', number);
    if (line !== null) lines.push(line);
  }
  assert.strictEqual(lines.length, 200);
  assert.strictEqual(
    lines[199],
    'Nothing caught this error: Error #200 (time 1). No more of these lines will be written in this run.'
  );
  assert.ok(!lines[198].includes('No more'));
});

test('the error watcher never reads the words of an error, and never cancels or stops one', () => {
  const text = code('engine/core/logging/UncaughtErrorWatcher.as');
  assert.doesNotMatch(text, /\.message|\.text\b|\.name\b|getStackTrace|toString|String\(/);
  assert.doesNotMatch(text, /preventDefault|stopPropagation|stopImmediatePropagation/);
  // The line is made from the kind and the number: handing over the error itself would write its words.
  assert.deepStrictEqual(text.match(/UncaughtErrorLine\.next\([^;]*;/g), [
    'UncaughtErrorLine.next(getQualifiedClassName(thrown),number);',
  ]);
  // What was thrown is only ever tested, measured or asked for its number, never joined into text.
  assert.doesNotMatch(text, /\+\s*(thrown|param1|event)\b(?!\.errorID)|\b(thrown|event)\s*\+/);
  // Error(x) and ErrorEvent(x) are not safe here: Error(x) makes a NEW error, whose number is 0.
  assert.doesNotMatch(text, /[^\w.](Error|ErrorEvent)\(/);
  // The only text it can write: the finished line, and the fixed sentence for a dead listener.
  const written = [...text.matchAll(/\.(?:error|info|debug)\(([^;]*)\);/g)].map(match => match[1]);
  assert.deepStrictEqual(written, ['CANNOT_WATCH', 'line']);
});

test('the game starts the error watcher as soon as it has a log, and on every file it loads', () => {
  const main = code('GameMainAir.as');
  const watch = main.indexOf('UncaughtErrorWatcher.start(loaderInfo.uncaughtErrorEvents,wrappers[0].logger);');
  assert.ok(watch > main.indexOf('wrappers.push(_loc2_);'), 'not started, or started before there is a log');
  assert.ok(watch < main.indexOf('appInfo.loadIni('), 'started later than it could be');
  // An error in a loaded file's own listener does not reach the main file (#125).
  const loader = code('engine/resource/loader/DisplayResourceLoader.as');
  const file = loader.indexOf('UncaughtErrorWatcher.watchFile(loader);');
  assert.ok(file > 0 && file < loader.indexOf('loader.loadBytes('), 'a loaded file is not watched from its start');
});

// Listeners for a finished load (#125). In the packaged game nobody hears an error in one of these.

/** A fresh LoadListenerGuard, and the list of errors it has passed to UncaughtErrorWatcher.note. */
function loadListenerGuard() {
  const text = code('engine/core/logging/LoadListenerGuard.as');
  const start = text.indexOf('{', text.indexOf('public class LoadListenerGuard')) + 1;
  const end = text.lastIndexOf('}', text.lastIndexOf('}') - 1);
  const body = text
    .slice(start, end)
    .replace(/(public|private) (static )?var /g, 'var ')
    .replace(/(public|private) (static )?function/g, 'function')
    .replace(/\s*:\s*(String|int|Boolean|Array|Function|Event|void|\*)(?=[\s,;)=])/g, '');
  const noted = [];
  const watcher = { note: thrown => noted.push(thrown) };
  const guard = new Function('UncaughtErrorWatcher', `${body}\nreturn { adding, removing };`)(watcher);
  return { ...guard, noted };
}

test('an error in a finished-load listener is noted once and thrown again unchanged', () => {
  const { adding, noted } = loadListenerGuard();
  const failure = new TypeError('canary');
  const event = {};
  const seen = [];
  const wrapped = adding('complete', e => { seen.push(e); throw failure; }, false, false);
  assert.throws(() => wrapped(event), thrown => thrown === failure);
  assert.deepStrictEqual(noted, [failure]);
  assert.strictEqual(seen[0], event);
  const quiet = adding('complete', e => seen.push(e), false, false);
  quiet(event);
  assert.strictEqual(seen.length, 2);
  assert.strictEqual(noted.length, 1);
});

test('a wrapped finished-load listener can be removed, and adding it twice gives one wrapper', () => {
  const { adding, removing } = loadListenerGuard();
  const first = () => {};
  const second = () => {};
  const wrapped = adding('complete', first, false, false);
  const other = adding('complete', second, false, false);
  assert.notStrictEqual(wrapped, first);
  assert.notStrictEqual(wrapped, other);
  assert.strictEqual(adding('complete', first, false, false), wrapped);
  assert.strictEqual(removing('complete', first, false), wrapped);
  assert.strictEqual(removing('complete', second, false), other);
  // Let go once removed: a picture shared by many battles must not keep every old listener alive.
  assert.strictEqual(removing('complete', first, false), first);
});

test('the guard leaves every other kind of listener alone', () => {
  const { adding, removing } = loadListenerGuard();
  const listener = () => {};
  assert.strictEqual(adding('unload', listener, false, false), listener);
  assert.strictEqual(adding('complete', listener, true, false), listener);
  assert.strictEqual(adding('complete', listener, false, true), listener);
  assert.strictEqual(adding('complete', null, false, false), null);
  const wrapped = adding('complete', listener, false, false);
  // Removing one of another kind must not forget the wrapped one.
  assert.strictEqual(removing('unload', listener, false), listener);
  assert.strictEqual(removing('complete', listener, true), listener);
  assert.strictEqual(removing('complete', listener, false), wrapped);
});

test('pictures, screens and battle animations send their finished-load listeners through the guard', () => {
  for (const file of [
    'engine/resource/DisplayResource.as',
    'engine/resource/AnimClipResource.as',
    'engine/battle/def/IsoAnimLibraryResource.as',
  ]) {
    const text = code(file);
    assert.match(text, /private var \w+:LoadListenerGuard = new LoadListenerGuard\(\);/, file);
    assert.match(text, /override public function addEventListener\([^)]*\) : void\s*\{\s*super\.addEventListener\(param1,\w+\.adding\(param1,param2,param3,param5\),param3,param4,param5\);\s*\}/, file);
    assert.match(text, /override public function removeEventListener\([^)]*\) : void\s*\{\s*super\.removeEventListener\(param1,\w+\.removing\(param1,param2,param3\),param3\);\s*\}/, file);
  }
});

/** The watcher's own note() and handlers, run with a list in place of the log. */
function uncaughtErrorWatcher() {
  const text = code('engine/core/logging/UncaughtErrorWatcher.as');
  const start = text.indexOf('public static function note(');
  const end = text.indexOf('private static function write(');
  assert.ok(start > 0 && end > start, 'UncaughtErrorWatcher no longer has note() before write()');
  const body = text
    .slice(start, end)
    .replace(/(public|private) static function/g, 'function')
    .replace(/\s*:\s*(Boolean|UncaughtErrorEvent|void|\*)(?=[\s,;)=])/g, '')
    // A weak Dictionary finds an error by identity, as a WeakSet does.
    .replaceAll('param1 is Error', 'param1 instanceof Error')
    .replaceAll('param1 in s_noted', 's_noted.has(param1)')
    .replaceAll('s_noted[param1] = true', 's_noted.add(param1)');
  const written = [];
  const names = ['s_noted', 'EventPhase', 'write'];
  const make = new Function(...names, `${body}\nreturn { note, mainErrorHandler, fileErrorHandler };`);
  return { ...make(new WeakSet(), { AT_TARGET: 2 }, thrown => written.push(thrown)), written };
}

test('an error the guard notes is written once, also when the watcher hears it as well', () => {
  const { note, mainErrorHandler, fileErrorHandler, written } = uncaughtErrorWatcher();
  const failure = new TypeError('canary');
  note(failure);
  assert.deepStrictEqual(written, [failure]);
  note(failure);
  mainErrorHandler({ error: failure, eventPhase: 2 });
  fileErrorHandler({ error: failure });
  assert.strictEqual(written.length, 1);
  // Any other error is still written, even one of the same kind.
  const others = [new TypeError('canary'), new TypeError('canary')];
  mainErrorHandler({ error: others[0], eventPhase: 2 });
  fileErrorHandler({ error: others[1] });
  assert.ok(written.length === 3 && written[1] === others[0] && written[2] === others[1]);
  // One that came up from a loaded file: fileErrorHandler writes those.
  mainErrorHandler({ error: new TypeError('canary'), eventPhase: 3 });
  assert.strictEqual(written.length, 3);
  // A thrown text is never remembered: that would silence it for good.
  note('canary');
  note('canary');
  assert.strictEqual(written.length, 5);
  const text = code('engine/core/logging/UncaughtErrorWatcher.as');
  // Held weakly, so that a noted error can be let go.
  assert.match(text, /s_noted:Dictionary = new Dictionary\(true\);/);
  // An error while a line is being written must not start another line.
  assert.match(text, /static function write\([^)]*\) : void\s*\{\s*if\(s_writing \|\| !s_logger\)\s*\{\s*return;/);
});
