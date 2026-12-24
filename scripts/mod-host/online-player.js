// online-player.js - plays this PC's side of an ONLINE battle, so that an in-game check needs nobody at
// the keyboard for the fighting. The other side is another device or person. For offline practice
// battles use runner.js instead, which can have the computer play both sides.
//
// ONLY on a local or test server, against somebody who knows: in a real match this is cheating.
//
// USE: put it in a TEST COPY of the game that holds OUR build (the Steam build never starts it), in
// place of the usual helper:
//   .\scripts\install-mod-host.ps1 -GamePath <test copy>\win32
//   Copy-Item .\scripts\mod-host\online-player.js <test copy>\win32\mods\host.js -Force
// A person signs in and starts the match; from unit placement on, this plays.
//
// THE PLAYER: hit the weakest enemy it can reach, else step closer, else end the turn. Modelled on
// runner.js --player armor-first, and copied because the game folder gets this one file only.
//
// OUTPUT, beside it in mods\: status.json (the turn and how many units each side has left) and
// transcript.jsonl (what the game sent, except its answers to our commands. It holds names, player
// numbers and chat, so never share it).
//
// An earlier version played one battle of 60 turns to the last unit against a Steam Deck (2026-12-23).
'use strict';
const fs = require('fs'), path = require('path');
const TRANSCRIPT = path.join(__dirname, 'transcript.jsonl'), STATUS = path.join(__dirname, 'status.json');
try { fs.writeFileSync(TRANSCRIPT, ''); fs.writeFileSync(STATUS, '{}'); } catch (e) {}
const log = m => process.stderr.write(m + '\n');
const pause = ms => new Promise(r => setTimeout(r, ms));
let nextId = 1; const pending = new Map();
function send(cmd, args) {
  const id = nextId++;
  return new Promise(resolve => {
    const t = setTimeout(() => { pending.delete(id); resolve({ ok: false, reason: 'no answer in 5 s' }); }, 5000);
    pending.set(id, r => { clearTimeout(t); resolve(r); });
    process.stdout.write(JSON.stringify(Object.assign({ id, cmd }, args)) + '\n');
  });
}
const stat = (u, n) => (u.stats && u.stats[n] ? u.stats[n].current : 0);
const foot = (u, at) => { const s = u.size || { width: 1, length: 1 }, p = at || u.tile; return { l: p.x, f: p.y, r: p.x + s.width, b: p.y + s.length }; };
function gap(a, b) {
  let x = 0, y = 0;
  if (b.l >= a.r) x = b.l - a.r + 1; else if (a.l >= b.r) x = a.l - b.r + 1;
  if (b.f >= a.b) y = b.f - a.b + 1; else if (a.f >= b.b) y = a.f - b.b + 1;
  return x + y;
}
async function playTurn(state) {
  const me = state.units.find(u => u.id === state.turn.entityId);
  const foes = state.units.filter(u => !u.playerControlled && u.alive && u.tile);
  const end = async why => { const r = await send('battle_end_turn'); return why + (r.ok ? '' : ' (end refused: ' + r.reason + ')'); };
  if (!me || !me.tile || !foes.length) return end('ended');
  const deadline = Date.now() + 9000;            // leaves room in a 15 s turn, the shortest clock it has met
  foes.sort((a, b) => stat(a, 'strength') - stat(b, 'strength') || gap(foot(me), foot(a)) - gap(foot(me), foot(b)));
  const max = stat(me, 'range') || 1, min = max > 1 ? 2 : 1, mv = stat(me, 'movement');
  const tiles = [];
  for (let dx = -mv; dx <= mv; dx++) for (let dy = -mv; dy <= mv; dy++) {
    const d = Math.abs(dx) + Math.abs(dy);
    if (d && d <= mv) tiles.push({ x: me.tile.x + dx, y: me.tile.y + dy, d });
  }
  // Some melee units (Strongarm, Lancer) have a range number above 1, yet their basic attack reaches one
  // tile. The game names the attack even when it refuses it, and that name tells them from archers.
  let lo = min, hi = max;
  const swing = async args => {
    const r = await send('battle_attack', args);
    if (/^abl_melee_/.test(r.ability || '')) lo = hi = 1; else if (/^abl_spear_/.test(r.ability || '')) lo = 1;
    return !!r.ok;
  };
  const attack = async e => (stat(me, 'strength') - stat(e, 'armor') <= 1 && await swing({ target: e.id, ability: 'armor' })) || swing({ target: e.id });
  const move = async t => !!(await send('battle_move', { x: t.x, y: t.y })).ok;
  for (const e of foes) {
    if (Date.now() > deadline) return end('out of time, ended');
    if (await attack(e)) return 'attacked';      // the game judges the reach
    const good = tiles.filter(t => { const g = gap(foot(me, t), foot(e)); return g >= lo && g <= hi; }).sort((a, b) => a.d - b.d);
    for (const t of good) {
      if (Date.now() > deadline) break;
      if (!await move(t)) continue;
      for (const o of [e, ...foes.filter(f => f !== e)]) if (await attack(o)) return 'moved and attacked';
      await settle(me.id, t); return end('moved, ended');
    }
  }
  const from = t => Math.min(...foes.map(e => gap(foot(me, t), foot(e)))), here = from(me.tile);
  for (const t of tiles.map(t => Object.assign({ g: from(t) }, t)).filter(t => t.g < here).sort((a, b) => a.g - b.g || a.d - b.d)) {
    if (Date.now() > deadline) break;
    if (await move(t)) { await settle(me.id, t); return end('stepped closer, ended'); }
  }
  return end('ended');
}
async function settle(id, t) {
  for (let i = 0; i < 20; i++) {
    const s = await send('battle_state'), u = (s.units || []).find(v => v.id === id);
    if (!u || !u.alive || !u.tile || (u.tile.x === t.x && u.tile.y === t.y)) return;
    await pause(200);
  }
}
async function main() {
  let last = null, key = '';
  for (;;) {
    await pause(400);
    const s = await send('battle_state');
    if (!s || s.inBattle === undefined) continue;
    const units = s.units || [], alive = mine => units.filter(u => u.alive && u.playerControlled === mine).length;
    const info = { at: new Date().toTimeString().slice(0, 8), inBattle: s.inBattle, online: s.online, state: s.state, finished: s.finished, turn: s.turn && s.turn.number, ours: alive(true), theirs: alive(false) };
    try { fs.writeFileSync(STATUS, JSON.stringify(info)); } catch (e) {}
    if (!s.inBattle || s.finished) { last = null; continue; }
    if (s.state === 'BattleStateDeploy') {
      if (key !== s.battleId) { await pause(3000); const r = await send('battle_deploy_ready'); if (r.ok) key = s.battleId; log('online-player: deploy ready ' + (r.ok ? 'accepted' : 'refused: ' + r.reason)); }
      continue;
    }
    if (s.state !== 'BattleStateTurnLocal' || !s.turn || !s.turn.playerControlled || s.turn.committed || s.turn.number === last) continue;
    last = s.turn.number;
    log('online-player: turn ' + last + ', ours ' + info.ours + ' alive, theirs ' + info.theirs + ' alive: ' + await playTurn(s));
  }
}
let buf = '', started = false;
process.stdin.setEncoding('utf8');
process.stdin.on('data', c => {
  buf += c; let i;
  while ((i = buf.indexOf('\n')) >= 0) {
    const line = buf.slice(0, i).trim(); buf = buf.slice(i + 1); if (!line) continue;
    let m; try { m = JSON.parse(line); } catch (e) { log('online-player: an unreadable line of ' + line.length + ' characters'); continue; }
    if (m.event === 'RESULT' || m.event === 'ERROR') { const f = pending.get(m.id); pending.delete(m.id); if (f) f(m.event === 'ERROR' ? { ok: false, reason: 'error' } : m.result || {}); continue; }
    try { fs.appendFileSync(TRANSCRIPT, line + '\n'); } catch (e) {}
    if (m.event === 'BRIDGE_READY' && !started) { started = true; log('bridge ready, online-player on'); main().catch(e => log('online-player stopped: ' + e.message)); }
  }
});
process.stdin.on('end', () => process.exit(0));
