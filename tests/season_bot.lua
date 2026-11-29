-- Season bot (Phase 4 gate checks 1-3, issue #44). Plays a 10-week season from a new level-10 guild with every
-- system, like a steady player, and measures the economy and kill rates against Tuning's targets.
--
-- The player's week (Tuning's pricing rule: an activity is about 5 minutes; 12 an hour):
--   6 play days of 60 minutes in the air: the dungeon party is out all hour (SEASON_BATCHES batches of
--   10 runs; 12 batches = back-to-back), while in the foreground the player does up to 12 five-minute things:
--   keystones when 5 are level 60, the Training Dummy once, attunement talks, the DKP store and the hall.
--   1 raid night of 60 minutes on the ground: Normal, then Heroic, then Mythic and Onyxiety, 5 minutes a pull.
-- Every day: quests roll and complete in play; at the weekly reset, the chest.
--
-- Globals in: SEASON_SEEDS (list of seeds), SEASON_WEEKS (10), SEASON_BATCHES (expedition batches an hour, 12),
-- SEASON_VERBOSE (a line per week for the first seed). Returns report lines; the last line is "season: ...".
local G, Ld = FPR_ENGINE.Game, FPR_ENGINE.Ladder
local seeds = SEASON_SEEDS or { 1 }
local WEEKS = SEASON_WEEKS or 10
local BATCHES = SEASON_BATCHES or 12
local floor = math.floor
local lines = {}
local function say(s) lines[#lines + 1] = s end

local agg = { airGold = 0, airMin = 0, groundGold = 0, groundMin = 0, dkpWeeks = {}, hallWeek = {}, used = {},
  first = { normal = { 0, 0 }, heroic = { 0, 0 }, mythic = { 0, 0 }, mythicEntry = { 0, 0 }, mythicFewWeeks = { 0, 0 } }, errors = 0, lvl60Week = {}, heroicWeek = {}, mythicWeek = {}, onyxWeek = {} }
local function use(what) agg.used[what] = (agg.used[what] or 0) + 1 end

for si, seed in ipairs(seeds) do
  local st = G.NewGame(seed)
  local now = 0
  local hallDone, hallCore, dkpTotal, dkpSpent = nil, nil, 0, 0
  local function clear() G.AssignAll(st) end
  local function gain(fn)  -- runs fn and returns the gold it brought in (net)
    local g0 = st.gold
    fn()
    return st.gold - g0
  end
  local function avgGear() local s = 0 for _, c in ipairs(st.roster) do s = s + G.gearLevel(c) end return s / #st.roster end
  local function talk() for _, ch in ipairs(G.ATTUNE_ORDER) do local r = G.AttuneTalk(st, ch) if r and #r > 0 then use("attunement talk") end end end
  local function hall()
    if not G.hallOpen(st) then return end
    local order = {}
    for _, b in ipairs(G.HALL) do if b.id ~= "bank" then order[#order + 1] = b end end
    order[#order + 1] = G.HALL_BY.bank  -- the bank last: the design doc prices the hall without it
    local function coreDone() for _, b in ipairs(G.HALL) do if b.id ~= "bank" and G.HallCost(st, b.id) then return false end end return true end
    if coreDone() and not hallCore then hallCore = st.week end
    for _, b in ipairs(order) do
      local cost = G.HallCost(st, b.id)
      if b.id == "bank" and not hallCore then cost = nil end
      if cost and st.dkp >= cost then local r = G.Build(st, b.id) if not r.error then use("hall: " .. b.id); dkpSpent = dkpSpent + cost end end
    end
    local all, noBank = true, true
    for _, b in ipairs(G.HALL) do if G.HallCost(st, b.id) then all = false; if b.id ~= "bank" then noBank = false end end end
    if noBank and not hallCore then hallCore = st.week end
    if all and not hallDone then hallDone = st.week end
  end
  local function store()
    if not hallDone then return end  -- the hall comes first
    for _, b in ipairs(G.RAID_BOSSES) do
      if G.TokenLevel(st, b.id) and st.dkp >= G.ECON.tokens.trinket + 40 then
        local r = G.BuyToken(st, b.id, "trinket")
        if not r.error then use("DKP store"); dkpSpent = dkpSpent + G.ECON.tokens.trinket; clear() end
        return
      end
    end
  end
  local function bank()
    if not st.bank then return end
    for i = #st.bank.items, 1, -1 do
      local it = st.bank.items[i]
      for _, c in ipairs(st.roster) do
        if G.canWear(c, it) and it.lvl > c.gear[it.slot].lvl and G.level(c) >= (it.req or 0) then G.FromBank(st, "bank", i, c.id); use("bank: gave a BoE"); break end
      end
    end
    if st.bank.items[1] and #st.bank.items >= G.bankSlots(st) - 2 then G.SellFromBank(st, "bank", 1); use("bank: sold") end
  end
  local function hire()
    while #st.roster < math.min(14, G.rosterMax(st)) and #st.tavern > 0 do
      local best = 1
      for i, o in ipairs(st.tavern) do if o.price < st.tavern[best].price then best = i end end
      if st.gold < st.tavern[best].price + 150 then break end
      G.Hire(st, best); use("tavern hire")
    end
  end
  -- Gold sinks (Beta polish): enchant the raid's gear and put plaques up once there's gold to spare.
  local function enchant()
    local list = {}
    for _, c in ipairs(st.roster) do list[#list + 1] = c end
    table.sort(list, function(a, b) return G.gearLevel(a) > G.gearLevel(b) end)
    for i = 1, math.min(10, #list) do
      for _, sl in ipairs({ "weapon", "armor", "trinket" }) do
        local cost = G.EnchantCost(list[i], sl)
        if cost and st.gold > cost + 800 then local r = G.Enchant(st, list[i].id, sl) if not r.error then use("enchant"); agg.sunk = (agg.sunk or 0) + cost end end
      end
    end
  end
  local function plaques()
    for _, b in ipairs(G.RAID_BOSSES) do
      for _, mode in ipairs({ "normal", "heroic", "mythic" }) do
        local cost = G.PlaqueCost(st, b.id, mode)
        if cost and st.gold > cost + 1500 then local r = G.Plaque(st, b.id, mode) if not r.error then use("plaque"); agg.sunk = (agg.sunk or 0) + cost end end
      end
    end
  end
  local function party()
    local low = 0
    for _, c in ipairs(st.roster) do if c.morale < 60 then low = low + 1 end end
    if (low >= 2 or st.gold > 3000) then local r = G.GuildParty(st) if not r.error then use("guild party"); agg.sunk = (agg.sunk or 0) + r.cost end end
  end
  local function sweeten()
    if st.gold < 2500 then return end
    for i = 1, #st.tavern do local r = G.Sweeten(st, i) if not r.error then use("sweeten"); agg.sunk = (agg.sunk or 0) + r.cost end end
  end
  local keyDungeon = 0
  local seenFirst = {}
  local function keystone()
    if G.avgLevel(st) < G.LEVEL.cap then return false end
    keyDungeon = keyDungeon % 3 + 1
    local prep = G.KeystonePrep(st, keyDungeon)
    if #G.KeystoneProblems(st, prep) > 0 then return false end
    local o = G.Keystone(st, prep)
    if o.error then return false end
    use(o.result == "clear" and "keystone cleared" or "keystone failed")
    clear()
    return true
  end
  local function dummy()
    local b = G.BOSSES[1]
    local r = G.Dummy(st, G.DefaultPrep(st, b.id, "normal"))
    if not r.error then use("training dummy") end
  end

  -- One pull with a steady player's plan: the right card, food always, more when rich, events handled.
  local function pull(boss, mode, bare)
    local prep = G.DefaultPrep(st, boss.id, mode)
    prep.tactic = boss.card
    local rich = st.gold > ((mode == "normal") and 250 or 150)
    prep.cons = { food = true, elixirs = rich, flasks = rich and (mode ~= "normal" or st.gold > 500) }
    if bare then prep.cons = { food = false, elixirs = false, flasks = false } end  -- the design doc's "no preparation"
    if mode == "mythic" and st.gold > 1500 then  -- world buffs for a Mythic night, when there's gold to spare
      prep.buffs = prep.buffs or {}
      for _, wb in ipairs(G.WB_ORDER) do if not st.buffs[wb] then prep.buffs[wb] = true; use("world buff") end end
    end
    if boss.id == "ragnaroast" then
      for _, id in ipairs(prep.ids) do local z = prep.zones[id] or prep.zones[tostring(id)] end
    end
    if #G.Problems(st, prep) > 0 then prep.cons = { food = true, elixirs = false, flasks = false } end
    if #G.Problems(st, prep) > 0 then return nil end
    if (st.hall and (st.hall.warroom or 0) > 0) and mode == "normal" then prep.tactic2 = (boss.card == "burn") and "playsafe" or "burn" end
    local ev = G.PrepEvent(st, prep)
    if ev and ev.id then
      use("event: " .. ev.id)
      G.ChooseEvent(st, (st.gold > 300 and G.EVENTS[ev.id].pay) and "pay" or "ride")
    end
    local out = G.Pull(st, prep)
    if out.error then return nil end
    if out.trash then use("trash gauntlet") end
    if out.event then use("event played") end
    clear()
    return out
  end
  local function raidNight()
    local slots = 12
    local function boss(b, mode)
      if not G.unlocked(st, b.id, mode) then return false end
      local p = st.progress[b.id]
      if p[mode .. "Week"] then return true end
      local key = b.id .. ":" .. mode
      local firstTry = not seenFirst[key]
      seenFirst[key] = true
      while slots > 0 do
        slots = slots - 1
        local out = pull(b, mode, firstTry and mode == "normal" and NO_PREP_FIRST ~= false)
        if not out then return false end
        if firstTry then
          local f = agg.first[mode]
          f[2] = f[2] + 1; if out.result == "kill" then f[1] = f[1] + 1 end
          firstTry = false
        end
        use(mode .. (out.result == "kill" and " kill" or " wipe"))
        if out.result == "kill" then if b.id == "onyxiety" then use("Onyxiety kill") end return true end
        if out.runEnded then return false end
        if mode ~= "normal" then
          local ready = 0
          for _, c in ipairs(st.roster) do if not c.benched and not G.isAway(st, c.id) then ready = ready + 1 end end
          if ready < 8 then return false end
        end
      end
      return false
    end
    for _, mode in ipairs({ "normal", "heroic", "mythic" }) do
      for _, b in ipairs(G.BOSSES) do if not boss(b, mode) then break end end
    end
    for _, mode in ipairs({ "normal", "heroic" }) do boss(G.ONYX, mode) end
    for _, mode in ipairs({ "heroic", "mythic" }) do
      for _, raid in ipairs({ "molten", "onyx" }) do
        local rec = Ld.RunRecord(st, mode, raid, { guild = "Bot", tag = "Bot" }, 0)
        if rec then
          local e, why = Ld.Verify(rec)
          use(e and "ranked record verified" or "ranked record REJECTED")
          if not e then agg.errors = agg.errors + 1; say("REJECTED " .. tostring(why)) end
        end
      end
    end
    return (12 - slots) * 5
  end

  for w = 1, WEEKS do
    local dkp0 = st.dkp + dkpSpent
    for d = 1, 7 do
      if d < 7 then
        -- A day in the air.
        local air = 0
        for b = 1, BATCHES do
          local ids = {}
          for _, id in ipairs(G.DungeonParty(st)) do ids[#ids + 1] = id end
          if #ids > 0 then
            G.SendOut(st, ids, 10, now)
            now = now + 300
            local g = gain(function() local o = G.Return(st, now) if o then use("expedition") end clear() end)
            air = air + g; agg.expGold = (agg.expGold or 0) + g
          end
        end
        local fg = 0
        for _ = 1, 3 do if fg < 12 then local g = gain(function() if keystone() then fg = fg + 1 end end); air = air + g; agg.keyGold = (agg.keyGold or 0) + g end end
        local q0 = st.gold
        talk(); hall(); store(); bank(); sweeten(); hire(); dummy(); enchant(); party()
        agg.airGold = agg.airGold + air; agg.airMin = agg.airMin + 60
        agg.spentDay = (agg.spentDay or 0) + (q0 - st.gold)
        G.NewDay(st); use("day")
      else
        -- Raid night, on the ground.
        local g0 = st.gold
        local min = raidNight()
        plaques()
        agg.groundGold = agg.groundGold + (st.gold - g0); agg.groundMin = agg.groundMin + math.max(min, 5)
        hall(); store()
      end
    end
    -- A respec a week when there's a tome (or once in week 3 for gold): a damage dealer tries another damage spec.
    if (st.tomes or 0) > 0 or w == 3 then
      for _, c in ipairs(st.roster) do
        if G.role(c.cls, c.spec) == "damage" then
          local specs = {}
          for sp in pairs(FPR_ENGINE.Data.SPECS[c.cls]) do if sp ~= c.spec and G.role(c.cls, sp) == "damage" then specs[#specs + 1] = sp end end
          table.sort(specs)
          if specs[1] then
            local tome = (st.tomes or 0) > 0
            local m = G.Respec(st, c.id, specs[1], tome)
            if string.find(m, "is now") then use(tome and "respec (tome)" or "respec (gold)") end
            break
          end
        end
      end
    end
    for _, q in ipairs(st.quests or {}) do if q.done then use("quest done") end end
    local earned = st.dkp + dkpSpent - dkp0
    dkpTotal = dkpTotal + math.max(0, earned)
    if G.heroicOpen(st) then agg.dkpWeeks[#agg.dkpWeeks + 1] = earned end
    if G.avgLevel(st) >= G.LEVEL.cap and not agg.lvl60Week[si] then agg.lvl60Week[si] = w end
    if (st.progress.ragnaroast.heroicKills or 0) > 0 and not agg.heroicWeek[si] then agg.heroicWeek[si] = w end
    if (st.progress.ragnaroast.mythicKills or 0) > 0 and not agg.mythicWeek[si] then agg.mythicWeek[si] = w end
    if (st.progress.onyxiety.normalKills or 0) > 0 and not agg.onyxWeek[si] then agg.onyxWeek[si] = w end
    if si == 1 and SEASON_VERBOSE then
      say(string.format("w%d gold %d dkp %d (+%d) level %.1f gear %.1f roster %d key +%d hall %s", w, st.gold, st.dkp, earned, G.avgLevel(st), avgGear(), #st.roster,
        (st.keystone and st.keystone.level or 0), hallDone and ("done w" .. hallDone) or "-"))
    end
    G.EndWeek(st)
    if st.chest then G.OpenChest(st, 1); use("weekly chest"); clear() end
  end
  -- Mythic lab: the season-end roster, a fresh lockout, the right card and full consumables, first pull on each
  -- boss (the season itself reaches Mythic too late for a fair count).
  -- The season's gold, before the lab below hands out its own.
  agg.endGold = (agg.endGold or 0) + st.gold
  agg.endList = agg.endList or {}
  agg.endList[#agg.endList + 1] = st.gold
  for _, lab in ipairs({ { "mythicEntry", 66 }, { "mythicFewWeeks", 74 } }) do
  G.EndWeek(st)
  st.progress.ragnaroast.heroicKills = math.max(1, st.progress.ragnaroast.heroicKills)
  for _, c in ipairs(st.roster) do for _, sl in ipairs({ "weapon", "armor", "trinket" }) do c.gear[sl].lvl = math.max(c.gear[sl].lvl, lab[2]) end end
  for _, b in ipairs(G.BOSSES) do
    for _, c in ipairs(st.roster) do c.benched = false; c.caught = true end
    local prep = G.DefaultPrep(st, b.id, "mythic")
    prep.tactic = b.card
    prep.cons = { food = true, elixirs = true, flasks = true }
    st.gold = st.gold + 1000
    st.mythicEnded = nil
    local out = G.Pull(st, prep)
    if out.error then say("mythic lab: " .. b.id .. ": " .. out.error) break end
    local f = agg.first[lab[1]]
    f[2] = f[2] + 1; if out.result == "kill" then f[1] = f[1] + 1 end
    st.progress[b.id].mythicWeek = true
    clear()
  end
  end
  if st.codex then use("codex") end
  if st.ach and next(st.ach) then use("achievement") end
  agg.hallWeek[si] = hallDone or (WEEKS + 1)

  agg.hallCore = agg.hallCore or {}
  agg.hallCore[si] = hallCore or (WEEKS + 1)
end

local function mean(t) local s = 0 for _, v in ipairs(t) do s = s + v end return #t > 0 and s / #t or 0 end
local function weeks(t) local l = {} for i = 1, #seeds do l[i] = t[i] or (WEEKS + 1) end return mean(l) end
local airH = agg.airGold / (agg.airMin / 60)
say(string.format("  of which dungeon runs %d, keystones %d an hour", floor((agg.expGold or 0) / (agg.airMin / 60)), floor((agg.keyGold or 0) / (agg.airMin / 60))))
local groundH = agg.groundMin > 0 and agg.groundGold / (agg.groundMin / 60) or 0
say(string.format("gold an hour in the air %d (target 625 +-20%%), on raid night %d", floor(airH + 0.5), floor(groundH + 0.5)))
table.sort(agg.endList or {})
local function pct(q) local l = agg.endList or {} return #l > 0 and l[math.max(1, math.ceil(#l * q))] or 0 end
say(string.format("gold at the end of the season: median %d, 90th percentile %d (target: median under 6,000, ten hours in the air); %d a week spent on enchants, plaques, parties and sweetening",
  pct(0.5), pct(0.9), floor((agg.sunk or 0) / #seeds / WEEKS + 0.5)))
say(string.format("DKP a week once Heroic is open %d (target 150 +-20%%)", floor(mean(agg.dkpWeeks) + 0.5)))
say(string.format("hall (920 DKP, without the bank) finished in week %.1f (target 6-8); with the bank, week %.1f", weeks(agg.hallCore), weeks(agg.hallWeek)))
say(string.format("level 60 by week %.1f, Heroic Ragnaroast week %.1f, Mythic Ragnaroast week %.1f, Onyxiety week %.1f",
  weeks(agg.lvl60Week), weeks(agg.heroicWeek), weeks(agg.mythicWeek), weeks(agg.onyxWeek)))
for _, m in ipairs({ "normal", "heroic", "mythic", "mythicEntry", "mythicFewWeeks" }) do
  local f = agg.first[m]
  say(string.format("%s first pull on each boss, right card: %d of %d kill (%d%%)", m, f[1], f[2], f[2] > 0 and floor(100 * f[1] / f[2] + 0.5) or 0))
end
local names = {}
for k in pairs(agg.used) do names[#names + 1] = k end
table.sort(names)
local u = {}
for _, k in ipairs(names) do u[#u + 1] = k .. " " .. agg.used[k] end
say("used: " .. table.concat(u, ", "))
-- Tuning's targets (Phase 4 gate, STATUS.md): checked only on a full run (SEASON_TARGETS).
local function rate(m) local f = agg.first[m] return f[2] > 0 and 100 * f[1] / f[2] or 0 end
local off = {}
local function within(name, v, lo, hi) if v < lo or v > hi then off[#off + 1] = string.format("%s %.0f (%s-%s)", name, v, lo, hi) end end
within("gold an hour in the air", airH, 500, 750)
within("DKP a week", mean(agg.dkpWeeks), 120, 180)
within("hall week", weeks(agg.hallCore), 6, 8)
within("season-end gold (median)", pct(0.5), 0, 6000)
within("Normal first pull %", rate("normal"), 60, 80)
within("Heroic right card %", rate("heroic"), 40, 60)
within("Mythic a few weeks in %", rate("mythicFewWeeks"), 15, 30)
for _, need in ipairs({ "expedition", "quest done", "DKP store", "trash gauntlet", "keystone cleared", "weekly chest", "attunement talk", "normal kill",
  "heroic kill", "mythic kill", "Onyxiety kill", "hall: warroom", "bank: sold", "event played", "codex", "training dummy", "ranked record verified", "tavern hire", "enchant", "plaque", "guild party", "sweeten" }) do
  if not agg.used[need] then off[#off + 1] = "never used: " .. need end
end
if SEASON_TARGETS then say("targets: " .. (#off == 0 and "all on target" or table.concat(off, "; "))) end
say("season: " .. (agg.errors == 0 and "ok" or (agg.errors .. " errors")))
return table.concat(lines, "\n")
