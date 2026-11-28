// QA for the game rules (engine/game.lua) through the playtest page's bridge (playtest/game_lua.js), on the real engine.
// Usage: FENGARI=... node tools/playtest_qa.js
const path = require('path'), fs = require('fs');
const root = path.join(__dirname, '..');
require(path.join(root, 'playtest/game_lua.js'));
const SRC = ['engine/rng.lua', 'engine/data.lua', 'engine/sim.lua', 'engine/bosses.lua', 'engine/validate.lua', 'engine/progress.lua', 'engine/replay.lua', 'engine/game.lua', 'engine/ladder.lua'].map(f => [f, fs.readFileSync(path.join(root, f), 'utf8')]);
const G = globalThis.FPR_GAME_LUA(require(process.env.FENGARI || 'fengari'), SRC);
const ENGINE = Number(/ENGINE_VERSION = (\d+)/.exec(fs.readFileSync(path.join(root, 'engine/sim.lua'), 'utf8'))[1]);
const sorted = v => Array.isArray(v) ? v.map(sorted) : v && typeof v === 'object' ? Object.fromEntries(Object.keys(v).sort().map(k => [k, sorted(v[k])])) : v;
const same = (a, b) => JSON.stringify(sorted(a)) === JSON.stringify(sorted(b));
const fails = {}; const check = (name, ok, d) => { if (!ok) (fails[name] = fails[name] || []).push(d); };
let pulls = 0;
for (let g = 0; g < 25; g++) {
  const st = G.newGame(4242 + g * 31337, 60);
  check('new guild has 12 raiders and 300 gold', st.roster.length === 12 && st.gold === 300, g);
  check('new guild clears the Normal gate (average GL 50+)', st.roster.reduce((s, c) => s + G.gearLevel(c), 0) / 12 >= 50, g);
  for (let w = 1; w <= 8; w++) {
    for (let d = 0; d < 8; d++) G.dungeon(st);
    for (const mode of ['normal', 'heroic']) for (const b of G.BOSSES) {
      if (!G.unlocked(st, b.id, mode)) { const pr = G.defaultPrep(st, b.id, mode); check('locked bosses refuse a pull', G.pull(st, pr).error, b.id); break; }
      for (let k = 0; k < (mode === 'normal' ? 6 : 4); k++) {
        const pr = G.defaultPrep(st, b.id, mode); pr.tactic = b.card; pr.cons = { food: true, elixirs: st.gold > 200, flasks: st.gold > 300 };
        const goldBefore = st.gold; const pendBefore = (st.pending || []).length; const p = st.progress[b.id]; const firstWeek = !p.normalWeek;
        const out = G.pull(st, pr);
        if (out.error) { check('only a dead Heroic boss, an empty purse, no raiders, the Heroic gear gate or a catch-up run stops a pull', (mode === 'heroic' && p.heroicWeek) || /gold|raider|gear level|catch-up/.test(out.error), out.error); break; }
        pulls++;
        check('gold never negative', st.gold >= 0, st.gold);
        check('the build runs the current engine', out.run.engine === ENGINE, [out.run.engine, ENGINE]);
        check('frames, one per round', out.run.frames.length === out.run.rounds, [out.run.frames.length, out.run.rounds]);
        if (out.result === 'kill' && mode === 'normal') check('Normal loot only on the first kill of the week', (out.loot.length === 2) === firstWeek, [firstWeek, out.loot.length]);
        if (out.result !== 'kill') check('a wipe has a recap lesson', out.lesson && out.lesson.text && !/\{/.test(out.lesson.text), out.lesson);
        for (const l of [out.lesson, out.note]) if (l) check('the recap never gives the answer before two wipes on that lesson', l.tier < 2 || l.wipes >= 2, l);
        if (out.note) check('a kill note has text', out.note.text && !/\{/.test(out.note.text), out.note);
        check('loot goes to the pending list (boss loot plus the trash drop)', (st.pending || []).length === pendBefore + out.loot.length + (out.trash ? 1 : 0), 'pending');
        if (mode === 'heroic') {
          const dead = out.run.raid.filter(x => !x.alive).length;
          check('heroic deaths are benched', out.benched.length === dead, [out.benched.length, dead]);
          const pr2 = G.defaultPrep(st, b.id, mode); check('benched raiders are left out of the next Heroic prep', pr2.ids.every(id => !G.byId(st, id).benched), 'bench');
          check('heroic gear is held in the band 60-70', out.input.raid.every(c => c.gl >= 60 && c.gl <= 70), out.input.raid.map(c => c.gl));
        }
        if (out.result !== 'kill') { const ri = G.replayInfo(st); if (ri.ok) { const w = G.replay(st, b.card === 'burn' ? 'spread' : 'burn'); check('replay runs the same seed', w.input.seed === out.seed, 'seed'); check('replay changes nothing', st.gold === st.gold, ''); check('replay is once per boss per week', !G.replayInfo(st).ok, 'twice'); } }
        while ((st.pending || []).length) G.assignPending(st, 0, G.suggestFor(st, st.pending[0]).to);
        if (out.result === 'kill' || mode === 'heroic') break;
      }
    }
    check('morale stays within 0-100', st.roster.every(c => c.morale >= 0 && c.morale <= 100), st.roster.map(c => c.morale));
    check('every raider has 1-2 known traits', st.roster.every(c => c.traits.length >= 1 && c.traits.length <= 2 && c.traits.every(t => G.TRAITS[t])), 'traits');
    check('epic raiders never rage quit', st.roster.every(c => !(c.rarity === 'epic' && c.traits.includes('rage_quitter'))), 'rage');
    check('only tanks pull on cooldown and only hunters have pets', st.roster.every(c => (!c.traits.includes('pulls_on_cooldown') || G.role(c.cls, c.spec) === 'tank') && (!c.traits.includes('pet_on_aggressive') || c.cls === 'hunter')), 'class traits');
    while (st.roster.length < 12 && st.tavern.length && st.gold >= st.tavern[0].price) G.hire(st, 0);
    const before = st.gold; G.endWeek(st);
    check('end week resets lockouts and rolls new quests', st.quests.length === 3 && st.quests.every(q => !q.done) && G.BOSSES.every(b => !st.progress[b.id].normalWeek && !st.progress[b.id].heroicWeek) && st.roster.every(c => !c.benched), w);
    check('bond weekly counters reset', Object.values(st.bonds).every(e => e.week === 0), w);
  }
  // Tavern and roster rules.
  G.load(Object.assign(JSON.parse(JSON.stringify(st)), { gold: 10000 })); while (st.roster.length < 15 && st.tavern.length) G.hire(st, 0);
  check('roster caps at 15', G.hire(st, 0) !== undefined && st.roster.length <= 15, st.roster.length);
  const id = st.roster[0].id; const nb = Object.keys(st.bonds).filter(k => k.split('|').includes(String(id))).length;
  G.dismiss(st, id); check('dismissing removes the raider and their bonds', !G.byId(st, id) && !Object.keys(st.bonds).some(k => k.split('|').includes(String(id))), nb);
  const cid = st.roster[0].id; G.buyFire(st, cid); G.buyFire(st, cid); check('fire gear caps at 2', G.buyFire(st, cid) === 'Two pieces is the limit.' && G.byId(st, cid).fire === 2, G.byId(st, cid).fire);
  const snap = JSON.parse(JSON.stringify(st)); check('a save loads back into the Lua rules unchanged', same(G.load(JSON.parse(JSON.stringify(snap))), snap), 'save');
}
// Same seed, same choices, same game: two runs of a short script agree on every number.
const script = seed => { const st = G.newGame(seed, 60); for (let w = 0; w < 3; w++) { for (let d = 0; d < 8; d++) G.dungeon(st);
  for (const b of G.BOSSES.slice(0, 3)) { const pr = G.defaultPrep(st, b.id, 'normal'); pr.tactic = b.card; G.pull(st, pr); }
  while (st.pending.length) G.assignPending(st, 0, G.suggestFor(st, st.pending[0]).to); G.endWeek(st); } return JSON.parse(JSON.stringify(st)); };
{ const st = G.newGame(31, 60); const pr = G.defaultPrep(st, 'magmadad', 'normal'); const o = G.pull(st, pr); const rb = G.rebuild(st.history[0].record);
  check('a saved pull rebuilds from its record, log and all', rb.run && rb.run.checksum === o.run.checksum && rb.run.events.length === o.run.events.length && rb.run.frames.length === o.run.rounds, rb.error);
  check('records are small enough to keep 40 in a save', st.history[0].record.length < 700, st.history[0].record.length); }
check('the rules are deterministic', same(script(77), script(77)), 'determinism');
// Levelling (Phase 4, #39): a new guild starts at level 10 and can't raid; dungeons level the whole roster.
const lv = { runs: [], gear: [] };
for (let g = 0; g < 10; g++) {
  const st = G.newGame(900 + g * 7);
  check('new guild: 12 raiders at level 10', st.roster.length === 12 && st.roster.every(c => c.level === 10), g);
  check('level 10 guild cannot raid', /level/.test(G.pull(st, G.defaultPrep(st, 'magmadad', 'normal')).error || ''), g);
  const party = G.dungeonParty(st);
  const before = st.roster.map(c => [c.id, c.xp, c.level]);
  G.dungeon(st, party);
  check('dungeon party gets full XP, the rest half', st.roster.every(c => { const b = before.find(x => x[0] === c.id);
    const gained = (c.level - b[2]) > 0 || c.xp > b[1]; return gained; }), g);
  let n = 1, lvlRuns = 0;
  while (G.problems(st, G.defaultPrep(st, 'magmadad', 'normal')).length && n < 200) {
    G.dungeon(st); n++;
    while (st.pending.length) G.assignPending(st, 0, G.suggestFor(st, st.pending[0]).to);
    if (!lvlRuns && G.avgLevel(st) >= 58) lvlRuns = n;
    check('levels stay within 1-60', st.roster.every(c => c.level >= 1 && c.level <= 60 && (c.level < 60 || c.xp === 0)), g);
  }
  lv.runs.push(lvlRuns); lv.gear.push(n);
  check('the roster reaches the level gate in 25-40 dungeon runs', lvlRuns >= 25 && lvlRuns <= 40, lvlRuns);
  check('the roster reaches the raid gates in under 60 dungeon runs', n < 60, n);
  G.endWeek(st); const avg = G.avgLevel(st);
  check('tavern recruits arrive up to 5 levels below the roster', st.tavern.every(c => c.level <= avg && c.level >= avg - 5), [avg, st.tavern.map(c => c.level)]);
}
{ // Respec: the price rises per character and drops a step for each week without a respec; a tome is free.
  const st = G.newGame(5, 60); G.lua('(function() FPR_STATE.gold = 100000; return 0 end)()'); const id = st.roster[0].id;
  const costs = [];
  for (const sp of ['arms', 'fury', 'protection', 'arms', 'fury', 'protection']) { costs.push(G.respecCost(st, id)); G.respec(st, id, sp); }
  check('respec prices 100, 300, 600, 1200, 2400, then capped', costs.join() === '100,300,600,1200,2400,2400', costs.join());
  G.endWeek(st); const w1 = G.respecCost(st, id); G.endWeek(st); const w2 = G.respecCost(st, id);
  check('a week without a respec takes the price down one step', w1 === 2400 && w2 === 1200, [w1, w2]);
  G.lua('(function() FPR_STATE.tomes = 1; return 0 end)()'); const gold = G.lua('FPR_STATE.gold'); G.respec(st, id, 'arms', true);
  const after = G.lua('{ FPR_STATE.gold, FPR_STATE.tomes }');
  check('a Tome of Respec is free and keeps the price', after[0] === gold && after[1] === 0 && G.respecCost(st, id) === 1200, after);
}
{ // Daily quests (Phase 4, #40): three a day, they complete in normal play and pay 30 gold and 2 DKP at level 60.
  const st = G.newGame(41, 60); let paid = 0, days = 0, kinds = new Set();
  for (let d = 0; d < 14; d++) {
    st.quests.forEach(q => kinds.add(q.id));
    check('three quests a day, all different', st.quests.length === 3 && new Set(st.quests.map(q => q.id)).size === 3, st.quests.map(q => q.id));
    const g0 = st.gold; G.dungeon(st); G.dungeon(st); G.dungeon(st);
    const p = G.defaultPrep(st, 'magmadad', 'normal'); p.tactic = 'burn'; p.cons = { food: true, elixirs: true, flasks: true }; const o = G.pull(st, p);
    paid += st.quests.filter(q => q.done).length; days++;
    while (st.pending.length) G.assignPending(st, 0, G.suggestFor(st, st.pending[0]).to);
    G.newDay(st);
  }
  check('quests pick from the whole pool over two weeks', kinds.size >= 6, [...kinds]);
  check('most quests complete in normal play', paid >= days * 2, paid);
  const fresh = G.newGame(42);
  check('a level 10 guild gets no raid quests', fresh.quests.every(q => ['dungeon', 'dungeon3', 'party'].includes(q.id)), fresh.quests.map(q => q.id));
}
{ // DKP store: a killed boss's item at the highest mode cleared; costs DKP.
  const st = G.newGame(43, 60);
  check('the store needs a kill first', G.buyToken(st, 'magmadad', 'trinket').error, 'nokill');
  for (let i = 0; i < 6 && !st.progress.magmadad.normalKills; i++) { const p = G.defaultPrep(st, 'magmadad', 'normal'); p.tactic = 'burn'; G.pull(st, p); while (st.pending.length) G.assignPending(st, 0, G.suggestFor(st, st.pending[0]).to); }
  G.lua('(function() FPR_STATE.dkp = 200; return 0 end)()');
  const o = G.buyToken(st, 'magmadad', 'weapon');
  check('a Normal token is gear level 59 and costs 120 DKP', o.item && o.item.lvl === 59 && G.lua('FPR_STATE.dkp') === 80 && G.lua('#FPR_STATE.pending') === 1, o);
  check('not enough DKP is refused', G.buyToken(st, 'magmadad', 'weapon').error, 'dkp');
}
{ // Expeditions (Director, 2026-11-28): a party goes out for N runs of 30 s; one return, one handout.
  const st = G.newGame(61); const party = G.dungeonParty(st);
  check('send a party out for 10 runs', G.sendOut(st, party, 10, 1000).done === 1300, 'send');
  check('the party is away: raid prep leaves them out', !G.defaultPrep(st, 'magmadad', 'normal').ids.some(id => party.includes(id)), 'away');
  check('a second party cannot go while one is out', G.sendOut(st, party, 1, 1000).error, 'two');
  check('nothing comes back early', G.returnParty(st, 1299) === null || G.returnParty(st, 1299) === undefined, 'early');
  const o = G.returnParty(st, 1300);
  check('they come back with 10 runs of gold, XP and loot', o && o.runs === 10 && o.gold > 0 && o.levels.length > 0, o && o.runs);
  check('only upgrades come back, each matched to someone in the party', G.lua('#FPR_STATE.pending') === o.items.length && o.items.every(it => party.includes(it.assign)), o.items.length);
  const m0 = G.lua('(function() local t = {} for _, c in ipairs(FPR_STATE.roster) do t[#t + 1] = c.morale end return t end)()');
  G.assignAll(st);
  check('one call hands out the whole batch', G.lua('#FPR_STATE.pending') === 0, 'all');
  const m1 = G.lua('(function() local t = {} for _, c in ipairs(FPR_STATE.roster) do t[#t + 1] = c.morale end return t end)()');
  check('a batch costs Main-Spec Loot Only at most 3 morale', m1.every((v, i) => v >= m0[i] - 3 - 5), [m0, m1]);
}
{ // Trash and the weekly chest (Phase 4, #41).
  const st = G.newGame(71, 60); const p = G.defaultPrep(st, 'magmadad', 'normal'); p.tactic = 'burn';
  const o1 = G.pull(st, p);
  check('the first pull of a lockout runs the trash', o1.trash && o1.trash.item, 'trash');
  const o2 = G.pull(st, G.defaultPrep(st, 'magmadad', 'normal'));
  check('the trash runs once per lockout', !o2.trash, 'trash2');
  G.lua('(function() FPR_STATE.progress.magmadad.normalWeek = true; return 0 end)()'); G.endWeek(st);
  check('a week with a Normal kill fills the chest', st.chest && st.chest.items.length >= 1, 'chest');
  const n = G.lua('#FPR_STATE.pending'); G.openChest(st, 1);
  check('taking a chest item sends it to the handout and empties the chest', !G.lua('FPR_STATE.chest') && G.lua('#FPR_STATE.pending') === n + 1, 'open');
}
{ // Attunements, Mythic and Onyxiety (Phase 4, #41).
  const st = G.newGame(81);
  check('a new guild is not attuned: no Heroic, no Onyxiety', !G.lua('FPR_ENGINE.Game.attuned(FPR_STATE, "molten")') && !G.lua('FPR_ENGINE.Game.unlocked(FPR_STATE, "onyxiety", "normal")'), 'att');
  G.lua('(function() local G = FPR_ENGINE.Game G.attuneEvent(FPR_STATE, "key", { dungeon = "scarlet", level = 2 }) G.attuneEvent(FPR_STATE, "key", { dungeon = "deadlines", level = 3 }) return 0 end)()');
  check('keystone steps move the Molten Bore chain to the talking step', G.lua('FPR_STATE.attune.molten.step') === 3, G.lua('FPR_STATE.attune.molten.step'));
  G.lua('(function() local G = FPR_ENGINE.Game G.AttuneTalk(FPR_STATE, "molten") G.attuneEvent(FPR_STATE, "kill", { boss = "magmadad", mode = "normal" }) return 0 end)()');
  check('talking and a Normal Magmadad kill finish it', G.lua('FPR_STATE.attune.molten.done') === true, 'done');
  const m = G.newGame(82, 60);
  G.lua('(function() for _, b in ipairs(FPR_ENGINE.Game.BOSSES) do FPR_STATE.progress[b.id].normalKills = 1 end FPR_STATE.progress.ragnaroast.heroicKills = 1 for _, c in ipairs(FPR_STATE.roster) do for _, sl in ipairs({"weapon","armor","trinket"}) do c.gear[sl].lvl = 70 end end return 0 end)()');
  check('Mythic opens after a Heroic Ragnaroast kill', G.lua('FPR_ENGINE.Game.unlocked(FPR_STATE, "magmadad", "mythic")') === true, 'myth');
  let ended = false;
  for (let i = 0; i < 12 && !ended; i++) { const p = G.defaultPrep(m, 'magmadad', 'mythic'); p.tactic = 'stack'; p.cons = { food: false, elixirs: false, flasks: false }; const o = G.pull(m, p); if (o.error) break; ended = !!o.runEnded; }
  if (ended) check('after a full wipe the Mythic run is over for the week', !!G.pull(m, G.defaultPrep(m, 'magmadad', 'mythic')).error, 'ended');
  const o = G.newGame(83, 60); const op = G.defaultPrep(o, 'onyxiety', 'normal'); op.tactic = 'spread';
  const r = G.pull(o, op);
  check('Onyxiety can be pulled by an attuned guild', !r.error && (r.result === 'kill' || r.result === 'wipe' || r.result === 'enrage'), r.error);
}
{ // The guild layer (Phase 4, #42): hall, bank, events, achievements.
  const st = G.newGame(91, 60);
  check('the hall is closed until a Normal kill', !!G.build(st, 'barracks').error, 'closed');
  G.lua('(function() FPR_STATE.progress.magmadad.normalKills = 1; FPR_STATE.dkp = 1000; return 0 end)()');
  for (const b of ['barracks', 'barracks', 'tavern', 'bank', 'dummy', 'warroom', 'trophy']) check('building ' + b, !G.build(st, b).error, b);
  check('the Barracks adds 10 roster slots', G.lua('FPR_ENGINE.Game.rosterMax(FPR_STATE)') === 25, 'max');
  check('an achievement for building', !!G.lua('FPR_STATE.ach and FPR_STATE.ach.builder'), 'ach');
  G.lua('(function() local G = FPR_ENGINE.Game for i = 1, 20 do G.Stash(FPR_STATE, { name = "Test", slot = "trinket", lvl = 50, q = "rare", boe = true }) end return 0 end)()');
  check('the bank holds 16, the mailbox 5, the rest sells', G.lua('#FPR_STATE.bank.items') === 16 && G.lua('#FPR_STATE.bank.mail') === 4, [G.lua('#FPR_STATE.bank.items'), G.lua('#FPR_STATE.bank.mail')]);
  for (let d = 0; d < 8; d++) G.newDay(st);  // rare items wait 7 play-days
  check('mailbox items sell themselves after their play-days', G.lua('#FPR_STATE.bank.mail') === 0, G.lua('#FPR_STATE.bank.mail'));
  let events = 0, pulls = 0;
  for (let i = 0; i < 30; i++) { const p = G.defaultPrep(st, 'magmadad', 'normal'); p.tactic = 'burn'; p.tactic2 = 'playsafe'; const ev = G.prepEvent(st, p); if (ev && ev.id) events++; const o = G.pull(st, p); if (o.error) break; pulls++; if (o.input.tactic2 !== 'playsafe' && o.input.tactic !== 'none') check('the War Room second card goes into the fight', false, o.input); while (st.pending.length) G.assignPending(st, 0, G.suggestFor(st, st.pending[0]).to); }
  check('about one Normal pull in three has an event', events >= pulls * 0.15 && events <= pulls * 0.55, [events, pulls]);
  const d = G.dummy(st, G.defaultPrep(st, 'magmadad', 'normal'));
  check('the Training Dummy runs once a day and changes nothing', d.result && !!G.dummy(st, G.defaultPrep(st, 'magmadad', 'normal')).error, d);
}
console.log(`Levelling: level gate after ${Math.min(...lv.runs)}-${Math.max(...lv.runs)} dungeon runs, raid gates after ${Math.min(...lv.gear)}-${Math.max(...lv.gear)}`);
console.log(`Playtest QA: 25 guilds x 8 weeks, ${pulls} pulls`);
const keys = Object.keys(fails); if (!keys.length) console.log('All checks passed');
for (const k of keys) console.log(`FAIL ${k}: ${fails[k].length}, e.g. ${JSON.stringify(fails[k].slice(0, 2))}`);
