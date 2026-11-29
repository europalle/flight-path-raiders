-- Flight Path Raiders: hub, roster, tavern, journal and settings. Layouts follow ux/hifi.
-- Every rule lives in engine/game.lua (ns.Game); pages only draw state and call it.
local _, ns = ...
local P = ns.Pages
local UI = ns.UI
local function G() return ns.Game end
local function B() return ns.Board end

local function confirm(text, yes, yesLabel)
  B().OpenModal(function()
    UI.panel(280, 200, 400, 140, "panel", "rule")
    UI.text(300, 222, text, { size = 14, w = 360, wrap = true, h = 60 })
    UI.button(300, 288, 170, 38, yesLabel or "Yes", function() B().CloseModal(); yes() end)
    UI.button(490, 288, 170, 38, "Cancel", function() B().CloseModal() end)
  end)
end
P.confirm = confirm

-- Which boss and mode to suggest next: the first one this week's lockout still has open.
local function nextTarget(st)
  for _, mode in ipairs({ "normal", "heroic" }) do
    for _, b in ipairs(G().BOSSES) do
      if G().unlocked(st, b.id, mode) then
        local p = st.progress[b.id]
        if not p[mode .. "Week"] then return b, mode end
      end
    end
  end
end
local function bossState(st, b)
  local p = st.progress[b.id]
  local n = p.normalWeek and "N done" or p.normalKills > 0 and "N open" or "N new"
  local h = not G().heroicOpen(st) and "H locked" or p.heroicWeek and "H done" or p.heroicWipes > 0 and ("H " .. p.heroicWipes .. " wipes") or "H open"
  return n .. " · " .. h
end
-- "in 2 days 4 hours": time to the server's weekly reset.
function P.untilReset()
  local s = ns.Core.UntilReset()
  local d, h = math.floor(s / 86400), math.floor((s % 86400) / 3600)
  if d > 0 then return "in " .. d .. (d == 1 and " day " or " days ") .. h .. (h == 1 and " hour" or " hours") end
  local m = math.floor((s % 3600) / 60)
  return "in " .. h .. " h " .. m .. " min"
end
local function bossArt(x, y, w, h, b)
  if ns.MEDIA.bosses and ns.MEDIA.bosses[b.id] then UI.tex(x, y, w, h, "boss-" .. b.id)
  else UI.rect(x, y, w, h, "barbg"); UI.text(x, y + h / 2 - 14, string.sub(b.name, 1, 1), { head = true, size = 26, col = "muted", w = w, justify = "CENTER" }) end
end
P.bossArt = bossArt

-- ------------------------------------------------------------------ hub
function P.Hub(st)
  local g = G()
  local b, mode = nextTarget(st)
  UI.panel(24, 100, 912, 150)
  if b then
    bossArt(40, 114, 210, 122, b)
    local ready, benched = 0, 0
    for _, c in ipairs(st.roster) do if c.benched then benched = benched + 1 else ready = ready + 1 end end
    UI.text(270, 120, "Next: " .. b.name .. " (" .. g.MODES[mode].label .. ")", { head = true, size = 20 })
    UI.text(270, 150, "Boss " .. b.index .. " of 5 · " .. ready .. " ready" .. (benched > 0 and (", " .. benched .. " benched until reset") or ""), { size = 12.5, col = "muted" })
    local lp = st.lastPull
    if lp then UI.text(270, 172, "Last pull: " .. g.BOSS[lp.prep.boss].name .. ", " .. (lp.result == "kill" and "kill" or (lp.result .. ", boss at " .. lp.bossPct .. "%")) .. ".", { size = 12.5 }) end
    UI.button(756, 146, 162, 62, "Prep pull", function() B().Go("Prep", { boss = b.id, mode = mode }) end, { kind = "primary", size = 20 })
    if st.chest then UI.button(756, 214, 162, 30, "Weekly chest!", function() P.Chest() end, { size = 13, tip = "Last week filled it: pick one" }) end
    -- The officer's note: the one next thing worth doing in the first weeks (Settings can turn it off).
    local goal = ns.db.settings.tips ~= false and g.NextGoal(st)
    if goal then
      UI.icon(270, 206, 16, "scroll")
      UI.text(292, 204, "Officer: " .. goal.text, { size = 12, col = "accent", w = 450, wrap = true, h = 34 })
      UI.button(266, 200, 480, 40, nil, function()
        if goal.page == "Loot" then P.LootWindow() elseif goal.page == "SendOut" then if not st.expedition then P.SendOut() end
        else B().Go(goal.page, goal.args) end
      end, { kind = "row", tip = "Officer's note: click to go there" })
    end
  else
    UI.text(270, 140, "Everything is dead this week.", { head = true, size = 20 })
    UI.text(270, 170, "The lockouts reset with the server " .. P.untilReset() .. ".", { size = 13, col = "muted" })
  end
  -- Raids: every boss, every mode; Onyxiety's Lair on its own row (Phase 4).
  UI.text(24, 262, "The Molten Bore", { head = true, size = 16 })
  local MODE_SHORT = { normal = "N", heroic = "H", mythic = "M" }
  for i, bb in ipairs(g.RAID_BOSSES) do
    local y = 286 + (i - 1) * 40
    UI.panel(24, y, 440, 34, "row")
    UI.text(36, y + 10, bb.name, { size = 13, w = 150 })
    UI.text(190, y + 11, bb.raid or bossState(st, bb), { size = 11.5, col = "muted", w = 136 })
    local p = st.progress[bb.id]
    for k, m in ipairs({ "normal", "heroic", "mythic" }) do
      local open = g.unlocked(st, bb.id, m)
      local done = p and p[m .. "Week"] and m ~= "normal"
      local tip = not open and ((bb.id == "onyxiety" and not g.attuned(st, "onyxiety")) and "Finish her attunement (Journal)."
        or (m ~= "normal" and not g.attuned(st, "molten")) and "Finish the Molten Bore attunement (Journal)."
        or m == "heroic" and "Kill Ragnaroast on Normal, then the bosses in order each week."
        or m == "mythic" and "Kill Ragnaroast on Heroic first. A full wipe ends the Mythic run for the week."
        or "Kill the boss before it first.") or done and ("Dead on " .. g.MODES[m].label .. " until the weekly reset.") or g.MODES[m].label
      UI.button(330 + (k - 1) * 46, y + 3, 42, 28, MODE_SHORT[m], function() B().Go("Prep", { boss = bb.id, mode = m }) end,
        { size = 11.5, disabled = not open or done, tip = tip })
    end
  end
  -- This week.
  UI.text(484, 262, "This week", { head = true, size = 16 })
  -- Dungeon runs (Director, 2026-11-28): send a party out for 1, 5 or 10 runs; they come back with everything at once.
  local now = ns.Core.Now()
  local e = st.expedition
  if e then
    local left = g.ExpeditionLeft(st, now)
    if left > 0 then
      local done = 1 - left / (e.runs * g.EXPEDITION.secPerRun)
      UI.panel(484, 286, 220, 40, "row")
      UI.bar(492, 312, 204, 6, done, "accent")
      -- The runs tick past: which one they're on, and for a few seconds after each, the dungeon's last boss going down.
      local per = g.EXPEDITION.secPerRun
      local gone = math.max(0, now - (e.start or (e.done - e.runs * per)))
      local run = math.min(e.runs, math.floor(gone / per) + 1)
      local justDone = math.floor(gone / per)
      local D = g.DUNGEONS[1 + ((e.batch or 1) + justDone - 1) % #g.DUNGEONS]
      local flash = justDone >= 1 and (gone % per) < 4 and D
      if flash then
        UI.text(494, 292, ns.Data.BOSSES[D.bosses[#D.bosses]].name:match("(%S+)$") .. " down!", { size = 12, w = 96, col = "good" })
      else
        UI.text(494, 292, "Run " .. run .. "/" .. e.runs .. " · " .. string.format("%d:%02d", math.floor(left / 60), left % 60), { size = 12, w = 96 })
      end
      -- The party's faces, bobbing along the road.
      local t = GetTime and GetTime() or 0
      for i, id in ipairs(e.ids) do
        local c = g.byId(st, id)
        local hop = (ns.db.settings.motion == "reduced") and 0 or math.floor(math.abs(math.sin(t * 3 + i)) * 3)
        if c then UI.portrait(592 + (i - 1) * 21, 289 - hop, 19, c.cls, c.look) end
      end
      local lines = {}
      for r = 1, math.min(justDone, 10) do
        local Dr = g.DUNGEONS[1 + ((e.batch or 1) + r - 1) % #g.DUNGEONS]
        lines[#lines + 1] = "Run " .. r .. ": " .. Dr.name .. ", cleared"
      end
      UI.button(484, 286, 220, 40, nil, nil, { kind = "row", tip = e.runs .. " dungeon runs. Back in " .. string.format("%d:%02d", math.floor(left / 60), left % 60) .. "." .. (#lines > 0 and ("\n" .. table.concat(lines, "\n")) or "") })
      B().TickWhile(function() return st.expedition ~= nil end)
    else
      UI.button(484, 286, 220, 40, "They're back! Open the report", function()
        local o = g.Return(st, ns.Core.Now())
        if o then P.Report(o) end
      end, { kind = "primary", size = 13 })
    end
  else
    UI.button(484, 286, 220, 40, "Send them out", function() P.SendOut() end, { tip = "Send up to five on dungeon runs: 30 seconds a run. Loot comes back in one go." })
  end
  -- Loot waiting takes this spot when there is some; otherwise it's the keystone (Phase 4).
  local pend = #st.pending
  if pend > 0 then
    UI.button(712, 286, 224, 40, "Loot waiting: " .. pend, function() P.LootWindow() end, { kind = "primary", size = 13 })
  else
    local ki = g.KeystoneInfo(st)
    local ready = g.avgLevel(st) >= g.LEVEL.cap
    UI.button(712, 286, 224, 40, "Keystone +" .. ki.level, function() B().Go("Keystone") end,
      { disabled = not ready, tip = ready and ("This week: " .. g.AFFIX_TEXT[ki.affixes[1]][1] .. " and " .. g.AFFIX_TEXT[ki.affixes[2]][1] .. ". Best: +" .. ki.best) or "Keystones need level 60." })
  end
  UI.button(484, 334, 220, 40, "Leaderboards", function() B().Go("Boards") end, { tip = "Lockouts reset " .. P.untilReset() .. ". Guildies' ranked runs, checked by replay." })
  UI.button(712, 334, 224, 40, "DKP store (" .. st.dkp .. ")", function() P.DKPStore() end, { tip = "Spend DKP on a boss's item for the highest mode you've cleared." })
  UI.text(484, 382, "Heroic score: " .. UI.money(g.heroicScore(st)) .. " (best " .. UI.money(st.bestScore) .. ")", { size = 12, col = "muted", w = 452 })
  -- Today's quests (Phase 4): they complete on their own during normal play.
  UI.text(484, 404, "Today's quests", { head = true, size = 14 })
  for i, q in ipairs(st.quests or {}) do
    local y = 404 + i * 21
    UI.icon(484, y, 14, q.done and "check" or "scroll")
    UI.text(504, y + 1, q.text .. (q.need > 1 and not q.done and (" (" .. q.got .. "/" .. q.need .. ")") or ""), { size = 12, col = q.done and "good" or "ink", w = 330 })
    UI.text(836, y + 1, q.done and "Done" or ("30 g · 2 DKP"), { size = 11.5, col = "muted", w = 100, justify = "RIGHT" })
    if q.giver then UI.button(480, y - 2, 456, 20, nil, nil, { kind = "row", tip = q.giver }) end
  end
  -- One line under the quests: low morale first, else the latest news.
  local low = {}
  for _, c in ipairs(st.roster) do if c.morale < 40 then low[#low + 1] = c.name .. " " .. c.morale end end
  if #low > 0 then
    UI.icon(484, 494, 14, "warn")
    UI.text(504, 494, #low .. " low on morale: " .. table.concat(low, ", ") .. ". Under 20 they may quit at the end of the week.", { size = 11.5, w = 432, wrap = true, h = 30 })
  elseif #st.news > 0 then
    UI.text(484, 494, st.news[#st.news], { size = 11.5, col = "muted", w = 452, wrap = true, h = 30 })
  end
end

-- ------------------------------------------------------------------ roster
function P.Roster(st, args)
  local g = G()
  -- Layout follows ux/hifi/roster-*.svg. Filters by role along the top.
  local counts = { tank = 0, healer = 0, damage = 0 }
  for _, c in ipairs(st.roster) do local r = g.role(c.cls, c.spec) counts[r] = counts[r] + 1 end
  local filter = args.filter or "all"
  local x = 24
  for _, f in ipairs({ { "all", "All " .. #st.roster }, { "tank", "Tanks " .. counts.tank }, { "healer", "Healers " .. counts.healer }, { "damage", "Damage " .. counts.damage } }) do
    local w = #f[2] * 7 + 30
    UI.button(x, 100, w, 28, f[2], function() B().Go("Roster", { filter = f[1], sel = args.sel }) end, { kind = filter == f[1] and "selected" or "normal", size = 12 })
    x = x + w + 6
  end
  local list = {}
  for _, c in ipairs(st.roster) do if filter == "all" or g.role(c.cls, c.spec) == filter then list[#list + 1] = c end end
  local sel = args.sel and g.byId(st, args.sel) or list[1] or st.roster[1]
  local cols = { { 70, "Name" }, { 178, "Class · spec" }, { 316, "Lv" }, { 342, "GL" }, { 374, "Morale" }, { 456, "Status" } }
  for _, c in ipairs(cols) do UI.text(c[1], 137, c[2], { size = 11, col = "muted" }) end
  for i, c in ipairs(list) do
    local y = 156 + (i - 1) * 24
    local on = sel and c.id == sel.id
    UI.panel(24, y, 520, 22, "row", on and "accent" or "rule")
    UI.portrait(28, y + 1, 20, c.cls, c.look, c.benched)
    UI.text(70, y + 4, c.name, { size = 12.5, col = c.benched and "muted" or "ink", w = 52 })
    UI.traitBadges(124, y + 4, c)
    UI.icon(178, y + 4, 14, "class-" .. c.cls)
    UI.text(196, y + 4, UI.title(c.cls) .. " · " .. g.specName(c.cls, c.spec), { size = 12, w = 118 })
    UI.text(316, y + 4, tostring(g.level(c)), { size = 12, col = g.level(c) < g.LEVEL.cap and "accent" or "ink" })
    UI.text(342, y + 4, tostring(g.gearLevel(c)), { size = 12 })
    UI.bar(374, y + 8, 36, 7, c.morale / 100, UI.moraleCol(c.morale))
    UI.text(416, y + 4, tostring(c.morale), { size = 11.5, col = UI.moraleCol(c.morale) })
    if c.morale < 40 then UI.icon(440, y + 4, 13, "warn") end
    if c.benched then UI.rect(456, y + 3, 60, 16, "bad"); UI.text(456, y + 5, "Benched", { size = 11, col = "badtext", w = 60, justify = "CENTER" })
    elseif g.isAway(st, c.id) then UI.text(456, y + 4, "Away", { size = 12, col = "accent" })
    else UI.text(456, y + 4, (st.week - c.joined < 2) and "New" or "Ready", { size = 12, col = "muted" }) end
    UI.button(24, y, 520, 22, nil, function() B().Go("Roster", { sel = c.id, filter = filter }) end, { kind = "row", tip = "Show " .. c.name .. UI.traitTip(c) })
  end
  if #list < 14 then UI.text(24, 496, "Roster " .. #st.roster .. " / " .. g.ECON.rosterMax, { size = 12, col = "muted" }) end
  if not sel then return end
  local c = sel
  UI.panel(560, 100, 376, 424, nil, nil, true)
  UI.portrait(578, 118, 72, c.cls, c.look, c.benched)
  UI.text(662, 120, c.name, { head = true, size = 22 })
  UI.text(662, 150, c.race .. " " .. UI.title(c.cls) .. " · " .. g.specName(c.cls, c.spec) .. " · " .. g.RARITY[c.rarity].label, { size = 12, col = "muted", w = 260 })
  local lv = g.level(c)
  UI.text(704, 170, "Level " .. lv .. " · GL " .. g.gearLevel(c) .. " · skill " .. math.floor(c.skill10 / 10), { size = 12 })
  if lv < g.LEVEL.cap then
    UI.bar(704, 188, 150, 5, (c.xp or 0) / g.xpNeed(lv), "accent")
    UI.button(704, 184, 150, 12, nil, nil, { kind = "row", tip = (c.xp or 0) .. " / " .. g.xpNeed(lv) .. " XP to level " .. (lv + 1) })
  end
  UI.text(578, 202, "Traits", { size = 12, col = "muted" })
  local y = 222
  for _, t in ipairs(c.traits) do
    local tr = g.TRAITS[t]
    UI.panel(578, y, 340, 40, "row"); UI.text(588, y + 3.5, tr.name, { size = 12.5 })
    UI.text(588, y + 20.5, tr.text, { size = 11.5, col = "muted", w = 322 })
    UI.button(578, y, 340, 40, nil, nil, { kind = "row", tip = tr.name .. ": " .. tr.text })
    y = y + 44
  end
  local extra = y - 266  -- 0 with one trait; the rest of the panel moves down with a second
  UI.text(578, 272 + extra, "Morale", { size = 12, col = "muted" })
  UI.bar(640, 276 + extra, 220, 10, c.morale / 100, UI.moraleCol(c.morale)); UI.text(870, 272 + extra, tostring(c.morale), { size = 13, w = 48, justify = "RIGHT" })
  UI.text(578, 290 + extra, "Under 20 they may quit at the end of the week.", { size = 11.5, col = "muted" })
  local gy = 316 + extra
  local step = extra > 0 and 28 or 30
  UI.text(578, gy, "Gear", { size = 12, col = "muted" })
  for k, slot in ipairs({ "weapon", "armor", "trinket" }) do
    local it = c.gear[slot]
    local ry = gy + 20 + (k - 1) * step
    UI.panel(578, ry, 340, 26, "row"); UI.icon(586, ry + 5, 16, slot == "armor" and UI.itemIcon(it, g.ARMOR[c.cls]) or slot)
    UI.text(608, ry + 6, it.name, { size = 12, col = it.q == "epic" and UI.T().rarity.epic or it.q == "rare" and UI.T().rarity.rare or "ink", w = 240 })
    UI.text(858, ry + 6, "GL " .. it.lvl .. (it.ench and "+" .. g.ENCHANT.levels or ""), { size = 12, w = 52, justify = "RIGHT", col = it.ench and "good" or "ink" })
    if g.FLAVOUR[it.name] then UI.button(578, ry, 260, 26, nil, nil, { kind = "row", tip = it.name .. "\n" .. g.FLAVOUR[it.name] }) end
    -- Enchant (gold sink): +1 level on this piece until it's replaced.
    local ec = g.EnchantCost(c, slot)
    if ec then
      UI.button(784, ry + 3, 70, 20, ec .. " g", function()
        local r = g.Enchant(st, c.id, slot)
        B().Toast(r.error or r.msg); if not r.error then ns.Audio.Play("build") end; B().Render()
      end, { size = 11, disabled = st.gold < ec, tip = "Enchant " .. it.name .. ": +" .. g.ENCHANT.levels .. " gear level for " .. ec .. " gold. A new piece in this slot comes without it." })
    end
  end
  local rcost = g.RespecCost(st, c.id)
  local tomes = st.tomes or 0
  local canRespec = st.gold >= rcost or tomes > 0
  UI.button(578, 460, 112, 40, "Respec " .. rcost .. " g", function()
    B().OpenModal(function()
      UI.panel(280, 170, 400, 210, "panel", "rule", true)
      UI.text(300, 188, "Respec " .. c.name, { head = true, size = 16 })
      UI.text(300, 212, "Costs " .. rcost .. " gold; the next one costs more. The price drops a step each week without one." ..
        (tomes > 0 and (" You have " .. tomes .. " Tome" .. (tomes > 1 and "s" or "") .. " of Respec: free, and the price stays.") or ""), { size = 11.5, col = "muted", w = 360 })
      local specs = g.SPECS[c.cls]
      for i, sp in ipairs(specs) do
        local cur = sp[1] == c.spec
        UI.button(300 + (i - 1) * (360 / #specs), 256, 360 / #specs - 6, 40, sp[2], function()
          B().Toast(g.Respec(st, c.id, sp[1], tomes > 0)); B().CloseModal()
        end, { kind = cur and "selected" or "normal", size = 12, disabled = cur or not canRespec, tip = cur and "Current spec" or (tomes > 0 and "Uses a Tome of Respec" or (rcost .. " gold")) })
      end
      UI.button(560, 320, 100, 36, "Cancel", function() B().CloseModal() end)
    end)
  end, { size = 12.5, disabled = not canRespec, tip = not canRespec and "Not enough gold." or "Change spec" })
  UI.button(698, 460, 132, 40, "Fire " .. c.fire .. "/2 · " .. g.ECON.fireGear .. " g", function() B().Toast(g.BuyFire(st, c.id)); B().Render() end,
    { size = 12.5, disabled = c.fire >= 2 or st.gold < g.ECON.fireGear, tip = "Fire resistance for Ragnaroast. Two pieces at most." })
  local back = math.floor(g.RARITY[c.rarity].cost * g.ECON.dismissBack / 100 + 0.5)
  UI.button(838, 460, 80, 40, "Dismiss", function()
    confirm("Dismiss " .. c.name .. "? You get " .. back .. " gold back, and every friendship they had is gone.", function() B().Toast(g.Dismiss(st, c.id)); B().Go("Roster") end, "Dismiss")
  end, { size = 12.5, disabled = #st.roster <= 1 })
  UI.text(578, 503, "Dismiss gives back " .. back .. " gold and ends every friendship.", { size = 11, col = "muted" })
end

-- ------------------------------------------------------------------ keystones (Phase 4, #41)
local KEYSEL = { dungeon = 1 }
function P.Keystone(st, args)
  local g = G()
  B().crumb = "Keystone"
  local ki = g.KeystoneInfo(st)
  if args.dungeon then KEYSEL.dungeon = args.dungeon end
  local prep = g.KeystonePrep(st, KEYSEL.dungeon)
  -- Left: the key and this week's affixes.
  UI.panel(24, 100, 440, 410)
  UI.icon(40, 116, 40, "lock")
  UI.text(90, 112, "Keystone +" .. ki.level, { head = true, size = 26 })
  UI.text(90, 146, "Best this season: " .. (ki.best > 0 and ("+" .. ki.best) or "none yet") .. " · DKP this week " .. ki.dkpWeek .. " of " .. g.KEY.dkpWeek, { size = 12, col = "muted", w = 360 })
  UI.text(40, 178, "Clear all three bosses within 60 rounds in all: the key goes up one. A wipe or the timer: down one.", { size = 12, w = 410, wrap = true, h = 34 })
  UI.text(40, 222, "This week", { head = true, size = 16 })
  for i, a in ipairs(ki.affixes) do
    local t = g.AFFIX_TEXT[a]
    local y = 250 + (i - 1) * 66
    UI.panel(40, y, 408, 58, "row")
    UI.text(54, y + 6, t[1] .. (i == 1 and " · base" or " · weekly"), { size = 13.5 })
    UI.text(54, y + 26, t[2], { size = 11.5, col = "muted", w = 384, wrap = true, h = 30 })
  end
  local K = g.KEY
  UI.text(40, 396, "Rewards: " .. (K.gold + K.goldPer * ki.level) .. " gold, " .. K.dkp .. " DKP (up to " .. K.dkpWeek .. " a week) and one item, gear level " .. math.min(K.item[2], K.item[1] + ki.level) .. ".", { size = 12, w = 408, wrap = true, h = 34 })
  -- Right: dungeon and party.
  UI.panel(478, 100, 458, 410)
  UI.text(494, 112, "Dungeon", { head = true, size = 16 })
  for i, d in ipairs(g.DUNGEONS) do
    UI.button(494 + (i - 1) * 146, 138, 140, 36, d.name, function() B().Go("Keystone", { dungeon = i }) end,
      { size = 12, kind = KEYSEL.dungeon == i and "selected" or "normal" })
  end
  for i, bid in ipairs(g.DUNGEONS[KEYSEL.dungeon].bosses) do
    UI.tex(494 + (i - 1) * 146, 180, 26, 26, "dboss-" .. bid)
    UI.text(524 + (i - 1) * 146, 186, ns.Data.BOSSES[bid].name, { size = 11, col = "muted", w = 112 })
  end
  UI.text(494, 212, "Party", { head = true, size = 16 })
  for i, id in ipairs(prep.ids) do
    local c = g.byId(st, id)
    local y = 240 + (i - 1) * 44
    UI.panel(494, y, 426, 40, "row")
    UI.portrait(500, y + 4, 32, c.cls, c.look)
    UI.text(540, y + 4, c.name, { size = 13 })
    UI.text(540, y + 21, UI.title(g.role(c.cls, c.spec)) .. " · " .. g.specName(c.cls, c.spec), { size = 11.5, col = "muted" })
    UI.text(780, y + 12, "GL " .. g.gearLevel(c), { size = 12.5, w = 60 })
    UI.traitBadges(860, y + 12, c)
    UI.button(494, y, 426, 40, nil, nil, { kind = "row", tip = c.name .. UI.traitTip(c) })
  end
  local probs = g.KeystoneProblems(st, prep)
  if #probs > 0 then UI.icon(494, 466, 14, "warn"); UI.text(514, 466, probs[1], { size = 12, w = 300 }) end
  UI.button(780, 460, 140, 44, "Start key", function()
    local o = g.Keystone(st, prep)
    if o.error then B().Toast(o.error); B().Render() return end
    if o.ladder then ns.Sync.PostKey() end
    ns.Audio.Play("pull")
    B().Go("KeystoneResult", { out = o })
  end, { kind = "primary", size = 18, disabled = #probs > 0, tip = probs[1] })
end
-- The run, boss by boss, against the 60-round timer; the boxes fill in one after another.
function P.KeystoneResult(st, args)
  local g = G()
  local o = args.out
  B().crumb = "Keystone · " .. o.dungeon .. " +" .. o.level
  args.opened = args.opened or (GetTime and GetTime() or 0)
  local age = (ns.db.settings.motion == "reduced") and 99 or ((GetTime and GetTime() or 0) - args.opened)
  if age < 3 then B().Animate(3) end
  local clear = o.result == "clear"
  if not args.sounded then args.sounded = true; ns.Audio.Play(clear and "keyclear" or "keyfail") end
  UI.panel(24, 100, 912, 120)
  UI.text(40, 112, clear and ("Cleared! The key goes to +" .. o.next) or ("Failed. The key drops to +" .. o.next), { head = true, size = 24, col = clear and "good" or "bad" })
  local t = math.min(1, age / 1.6)
  local used = math.floor(o.rounds * t + 0.5)
  UI.text(40, 152, "Timer: " .. used .. " of " .. g.KEY.maxRounds .. " rounds" .. (o.timeout and " (over time)" or ""), { size = 13 })
  UI.bar(40, 176, 880, 14, math.min(1, used / g.KEY.maxRounds), (o.rounds > g.KEY.maxRounds) and "bad" or "accent")
  UI.text(40, 196, g.AFFIX_TEXT[o.affixes[1]][1] .. " · " .. g.AFFIX_TEXT[o.affixes[2]][1], { size = 11.5, col = "muted" })
  for i = 1, 3 do
    local x = 24 + (i - 1) * 308
    UI.panel(x, 232, 296, 140, "row")
    local fgt = o.fights[i]
    local a = math.max(0, math.min(1, (age - 0.5 * i) / 0.4))
    -- Before each result lands: the boss portrait shakes for a moment ("fighting").
    local fighting = fgt and fgt.id and a <= 0 and age > 0.5 * i - 0.5
    if fighting then
      local sh = math.floor(math.sin(age * 40) * 3)
      UI.tex(x + 196 + sh, 244, 88, 88, "dboss-" .. fgt.id)
      UI.text(x + 14, 276, "Fighting...", { size = 16, col = "muted" })
    end
    if fgt and a > 0 then
      if fgt.id then UI.tex(x + 196, 244, 88, 88, "dboss-" .. fgt.id, { alpha = a, dim = fgt.result == "kill" and false }) end
      UI.text(x + 14, 244, fgt.boss, { head = true, size = 16, alpha = a, w = 180 })
      local won = fgt.result == "kill"
      UI.text(x + 14, 276 - (1 - a) * 8, won and "Down" or (fgt.result == "enrage" and "Enraged" or "Wiped"), { size = 20 + (1 - a) * 14, col = won and "good" or "bad", alpha = a })
      UI.text(x + 14, 310, fgt.rounds .. " rounds · " .. fgt.survivors .. " standing", { size = 12.5, alpha = a })
      if fgt.line then UI.text(x + 14, 338, fgt.line, { size = 11.5, col = "muted", alpha = a, w = 270, wrap = true, h = 30 }) end
    elseif not fgt then
      UI.text(x + 14, 290, "Not reached", { size = 13, col = "muted" })
    end
  end
  if age > 2 then
    local y = 390
    if clear then
      UI.text(40, y, "+" .. (o.gold or 0) .. " gold · +" .. (o.dkp or 0) .. " DKP" .. (o.item and (" · " .. o.item.name .. " (GL " .. o.item.lvl .. ")") or ""), { size = 14 })
      for _, q in ipairs(o.quests or {}) do y = y + 24; UI.text(40, y, "Quest done: " .. q.text, { size = 12.5, col = "good" }) end
    else
      UI.text(40, y, "No rewards. Try another dungeon, or gear up and come back.", { size = 13 })
    end
  end
  if #st.pending > 0 and age > 2 then
    UI.button(560, 460, 180, 44, "Loot waiting: " .. #st.pending, function() P.LootWindow() end, { kind = "primary", size = 14 })
  end
  UI.button(750, 460, 170, 44, "Run it again", function() B().Go("Keystone") end, { size = 15 })
  UI.button(24, 474, 140, 36, "Hub", function() B().Go("Hub") end)
end

-- ------------------------------------------------------------------ weekly chest (Phase 4, #41)
function P.Chest()
  local g = G()
  local opened = GetTime and GetTime() or 0
  B().Animate(1.5)
  B().OpenModal(function(st)
    local ch = st.chest
    if not ch then return false end
    local age = (ns.db.settings.motion == "reduced") and 99 or ((GetTime and GetTime() or 0) - opened)
    UI.panel(180, 110, 600, 320, "panel", "rule", true)
    UI.icon(200, 128, 36, "chest")
    UI.text(246, 126, "The weekly chest", { head = true, size = 22 })
    UI.text(246, 156, "Last week filled it. Pick one; the rest stays in the vault.", { size = 12, col = "muted" })
    local opts = {}
    for i, it in ipairs(ch.items) do opts[#opts + 1] = { key = i, it = it } end
    if ch.tome then opts[#opts + 1] = { key = "tome" } end
    local wcard = math.floor((560 - (#opts - 1) * 10) / #opts)
    for k, o in ipairs(opts) do
      local x = 200 + (k - 1) * (wcard + 10)
      local a = math.max(0, math.min(1, (age - 0.3 * k) / 0.35))
      UI.panel(x, 186, wcard, 170, "row")
      if o.it then
        UI.rect(x + 2, 188, wcard - 4, 4, UI.T().rarity[o.it.q] or "accent", a)
        UI.icon(x + (wcard - 48) / 2, 204 - math.floor((1 - a) * 16), 48, UI.itemIcon(o.it), { alpha = math.max(0.15, a) })
        UI.text(x + 8, 262, o.it.name, { size = 13, col = UI.T().rarity[o.it.q] or "ink", w = wcard - 16, justify = "CENTER", alpha = a })
        UI.text(x + 8, 284, "Gear level " .. o.it.lvl .. " · " .. (o.it.slot == "armor" and (UI.title(o.it.type) .. " armor") or UI.title(o.it.slot)), { size = 11.5, col = "muted", w = wcard - 16, justify = "CENTER", alpha = a })
        UI.text(x + 8, 302, o.it.from:gsub("^Weekly chest: ", "From "), { size = 11.5, col = "muted", w = wcard - 16, justify = "CENTER", alpha = a })
      else
        UI.icon(x + (wcard - 48) / 2, 204, 48, "book", { alpha = math.max(0.15, a) })
        UI.text(x + 8, 262, "Tome of Respec", { size = 13, w = wcard - 16, justify = "CENTER", alpha = a })
        UI.text(x + 8, 284, "One free respec", { size = 11.5, col = "muted", w = wcard - 16, justify = "CENTER", alpha = a })
      end
      UI.button(x + 8, 318, wcard - 16, 32, "Take it", function()
        local r = g.OpenChest(st, o.key)
        if not r.error then ns.Audio.Play("chest") end
        ns.Audio.Play("assign")
        if r.error then B().Toast(r.error) elseif r.tome then B().Toast("A Tome of Respec, into the bank.") end
        B().CloseModal()
        if r.item then P.LootWindow() end
      end, { size = 12.5, kind = k == 1 and "primary" or "normal" })
    end
    UI.button(640, 380, 120, 36, "Later", function() B().CloseModal() end)
  end)
end

-- ------------------------------------------------------------------ dungeon runs (Phase 4, Director 2026-11-28)
function P.SendOut()
  local g = G()
  local pick = { runs = 5, ids = nil }
  B().OpenModal(function(st)
    pick.ids = pick.ids or g.DungeonParty(st)
    UI.panel(200, 110, 560, 330, "panel", "rule", true)
    UI.icon(220, 128, 30, "scroll")
    UI.text(260, 126, "Send them out", { head = true, size = 20 })
    UI.text(260, 152, "Up to five go on dungeon runs, 30 seconds each. When they're back: gold, XP and one handout of loot.", { size = 12, col = "muted", w = 480, wrap = true, h = 34 })
    UI.text(220, 196, "Party", { size = 12.5 })
    for i, id in ipairs(pick.ids) do
      local c = g.byId(st, id)
      if c then
        local x = 220 + (i - 1) * 104
        UI.panel(x, 214, 98, 56, "row")
        UI.portrait(x + 6, 222, 40, c.cls, c.look)
        UI.text(x + 50, 222, c.name, { size = 12, w = 46 })
        UI.text(x + 50, 240, "Lv " .. g.level(c), { size = 11.5, col = "muted", w = 46 })
      end
    end
    UI.text(220, 278, "The lowest level go first, then the lowest geared. Everyone at home gets half the XP.", { size = 11.5, col = "muted", w = 520 })
    UI.text(220, 306, "How long", { size = 12.5 })
    for i, n in ipairs(g.EXPEDITION.runs) do
      local secs = n * g.EXPEDITION.secPerRun
      UI.button(220 + (i - 1) * 176, 324, 170, 40, n .. (n == 1 and " run" or " runs") .. " · " .. (secs < 60 and (secs .. " s") or (math.floor(secs / 60) .. " min")),
        function() pick.runs = n end, { size = 12.5, kind = pick.runs == n and "selected" or "normal" })
    end
    UI.button(420, 380, 150, 40, "Send them", function()
      local o = g.SendOut(st, pick.ids, pick.runs, ns.Core.Now())
      if o.error then B().Toast(o.error) else ns.Audio.Play("tab"); B().Toast("Off they go: back in " .. (pick.runs * g.EXPEDITION.secPerRun) .. " seconds.") end
      B().CloseModal()
    end, { kind = "primary", size = 14 })
    UI.button(590, 380, 150, 40, "Cancel", function() B().CloseModal() end)
  end)
end
-- The report when a party comes back: everything at once, then one handout.
function P.Report(o)
  local g = G()
  ns.Audio.Play("back")
  local opened = GetTime and GetTime() or 0
  B().Animate(2.5)
  B().OpenModal(function(st)
    local age = (GetTime and GetTime() or 0) - opened
    if ns.db.settings.motion == "reduced" then age = 99 end
    local shown = 0
    UI.panel(200, 96, 560, 360, "panel", "rule", true)
    UI.icon(220, 114, 34, "chest")
    UI.text(264, 112, "The party is back", { head = true, size = 22 })
    UI.text(264, 142, o.runs .. (o.runs == 1 and " dungeon run" or " dungeon runs") .. (o.line and (". " .. o.line) or ""), { size = 12.5, col = "muted", w = 480 })
    local y = 176
    -- Lines arrive one after another, each sliding in.
    local function line(icon, text, col)
      shown = shown + 1
      local a = math.max(0, math.min(1, (age - 0.3 * shown) / 0.3))
      if a > 0 then
        local dx = math.floor((1 - a) * 30)
        UI.icon(222 + dx, y, 16, icon, { alpha = a }); UI.text(246 + dx, y, text, { size = 13, col = col or "ink", w = 490, alpha = a })
      end
      y = y + 26
    end
    line("coin", "+" .. o.gold .. " gold from the runs" .. (o.sold > 0 and (", +" .. o.soldGold .. " for " .. o.sold .. " things nobody needed (sold on the way home)") or ""))
    if #o.levels > 0 then
      local ups = {}
      for i, u in ipairs(o.levels) do if i <= 5 then ups[i] = u.name .. " " .. u.from .. "-" .. u.to end end
      line("check", "Level up: " .. table.concat(ups, ", ") .. (#o.levels > 5 and (" and " .. (#o.levels - 5) .. " more") or ""), "good")
    end
    for _, q in ipairs(o.quests) do line("scroll", "Quest done: " .. q.text .. " (+" .. q.gold .. " g, +" .. q.dkp .. " DKP)", "good") end
    if o.tomes > 0 then line("book", o.tomes == 1 and "A Tome of Respec!" or (o.tomes .. " Tomes of Respec!"), "good") end
    line("chest", #o.items == 0 and "No upgrades this time." or (#o.items .. (#o.items == 1 and " upgrade" or " upgrades") .. " to hand out, each matched to who it helps most."))
    if #o.items > 0 then
      UI.button(420, 396, 150, 44, "Hand out all", function()
        local msgs = g.AssignAll(st); ns.Audio.Play("assign"); B().Toast(#msgs .. " items handed out."); B().CloseModal()
      end, { kind = "primary", size = 15, tip = "Each item to the party member it helps most" })
      UI.button(590, 396, 150, 44, "Look first", function() B().CloseModal(); P.LootWindow() end)
    else
      UI.button(590, 396, 150, 44, "Close", function() B().CloseModal() end)
    end
  end)
end

-- ------------------------------------------------------------------ DKP store (Phase 4, #40)
function P.DKPStore()
  local g = G()
  local pick = { boss = nil, slot = "weapon", armor = "plate" }
  B().OpenModal(function(st)
    UI.panel(200, 110, 560, 330, "panel", "rule", true)
    UI.icon(220, 128, 30, "gem")
    UI.text(260, 126, "DKP store", { head = true, size = 20 })
    UI.text(260, 152, "You have " .. st.dkp .. " DKP. Pick a boss you've killed and a slot: you get its item for the highest mode you've cleared.", { size = 12, col = "muted", w = 480, wrap = true, h = 34 })
    local x = 220
    for _, b in ipairs(g.BOSSES) do
      local lvl, mode = g.TokenLevel(st, b.id)
      if lvl and not pick.boss then pick.boss = b.id end
      UI.button(x, 190, 100, 34, b.name:match("^(%S+)"), function() pick.boss = b.id end,
        { size = 12, kind = pick.boss == b.id and "selected" or "normal", disabled = not lvl, tip = lvl and (b.name .. ": " .. g.MODES[mode].label .. " items, gear level " .. lvl) or ("Kill " .. b.name .. " first.") })
      x = x + 106
    end
    for i, slot in ipairs({ "weapon", "armor", "trinket" }) do
      UI.button(220 + (i - 1) * 176, 238, 170, 34, UI.title(slot) .. " · " .. g.ECON.tokens[slot] .. " DKP", function() pick.slot = slot end,
        { size = 12, kind = pick.slot == slot and "selected" or "normal" })
    end
    if pick.slot == "armor" then
      for i, t in ipairs({ "plate", "mail", "leather", "cloth" }) do
        UI.button(220 + (i - 1) * 132, 284, 126, 30, UI.title(t), function() pick.armor = t end, { size = 11.5, kind = pick.armor == t and "selected" or "normal" })
      end
    end
    local cost = g.ECON.tokens[pick.slot]
    local lvl = pick.boss and g.TokenLevel(st, pick.boss)
    if pick.boss and lvl then
      local name = g.BOSS[pick.boss].loot[pick.slot][1]
      UI.text(220, 330, name .. ", gear level " .. lvl .. ".", { size = 13 })
    end
    UI.button(420, 380, 150, 40, "Buy " .. cost .. " DKP", function()
      local o = g.BuyToken(st, pick.boss, pick.slot, pick.armor)
      if o.error then B().Toast(o.error) else B().Toast("Bought " .. o.item.name .. ".") ; B().CloseModal(); P.LootWindow() end
    end, { kind = "primary", size = 14, disabled = not lvl or st.dkp < cost, tip = not lvl and "Kill a boss first." or st.dkp < cost and "Not enough DKP." or nil })
    UI.button(590, 380, 150, 40, "Close", function() B().CloseModal() end)
  end)
end

-- ------------------------------------------------------------------ tavern
function P.Tavern(st)
  local g = G()
  -- Layout follows ux/hifi/tavern-*.svg.
  local head = UI.text(24, 104, "The Bench & Barrel", { head = true, size = 20 })
  UI.text(math.max(214, 24 + head:GetStringWidth() + 10), 111, #st.tavern .. " recruits this week · new faces at the weekly reset", { size = 12, col = "muted" })
  local cost = g.RerollCost(st)
  UI.button(790, 100, 146, 36, "Reroll " .. cost .. " g", function() B().Toast(g.Reroll(st)); B().Render() end,
    { disabled = st.gold < cost, tip = "The price doubles with every reroll this week." })
  for i, c in ipairs(st.tavern) do
    local x, y = 24 + (i - 1) * 184, 144
    local rc = c.rarity ~= "common" and UI.T().rarity[c.rarity] or nil
    UI.panel(x, y, 176, 346, "panel", rc or "rule")
    UI.rect(x + 8, y + 8, 160, 132, "barbg")
    UI.tex(x + 56, y + 12, 64, 128, "body-" .. c.cls .. "-" .. (c.look or 0) .. "-" .. UI.theme)
    if c.cls == "warlock" then UI.rect(x + 100, y + 12, 64, 16, "accent", 1, "plate"); UI.text(x + 100, y + 14, "Rare find", { size = 11, col = "badtext", w = 64, justify = "CENTER" }) end
    UI.text(x + 10, y + 148, c.name, { head = true, size = 18 })
    UI.icon(x + 11, y + 175, 14, "class-" .. c.cls); UI.text(x + 30, y + 175, c.race .. " " .. UI.title(c.cls), { size = 12, w = 140 })
    UI.text(x + 10, y + 193, g.specName(c.cls, c.spec), { size = 12, col = "muted", w = 90 })
    UI.text(x + 96, y + 193, "Lv " .. g.level(c) .. " · GL " .. g.gearLevel(c), { size = 12, w = 72, justify = "RIGHT" })
    local pips = ({ common = 1, rare = 2, epic = 3, legendary = 4 })[c.rarity] or 1
    for k = 1, 4 do UI.rect(x + 11 + (k - 1) * 9, y + 219, 6, 6, k <= pips and UI.T().rarity[c.rarity] or "barbg") end
    UI.text(x + 54, y + 214, g.RARITY[c.rarity].label, { size = 12, col = UI.T().rarity[c.rarity] })
    UI.text(x + 10, y + 237, "Traits", { size = 11, col = "muted" })
    for k, t in ipairs(c.traits) do
      local ty = y + 254 + (k - 1) * 18
      UI.text(x + 10, ty, g.TRAITS[t].name, { size = 12, w = 158 })
      UI.button(x + 6, ty - 2, 164, 18, nil, nil, { kind = "row", tip = g.TRAITS[t].name .. ": " .. g.TRAITS[t].text })
    end
    local full = #st.roster >= g.rosterMax(st)
    local sc = g.SweetenCost(c)
    if sc then
      UI.button(x + 64, y + 233, 104, 20, "Sweeten " .. sc .. " g", function()
        local r = g.Sweeten(st, i); B().Toast(r.error or r.msg); B().Render()
      end, { size = 11, disabled = st.gold < sc, tip = "Offer a signing bonus: " .. c.name .. " rolls new traits. Once per recruit." })
    end
    UI.button(x + 8, 442, 160, 40, "Hire " .. UI.money(c.price) .. " g", function() B().Toast(g.Hire(st, i)); B().Render() end,
      { disabled = full or st.gold < c.price, tip = full and ("Roster full (" .. g.rosterMax(st) .. "). Dismiss someone first.") or st.gold < c.price and "Not enough gold." or nil })
  end
  UI.icon(26, 498, 16, "warn")
  UI.text(48, 498.5, "Roster " .. #st.roster .. " / " .. g.rosterMax(st) .. ". Hired raiders start at morale 70 and count as new for 2 weeks. Hover a trait for what it does.", { size = 11.5, col = "muted" })
end

-- ------------------------------------------------------------------ the guild (Phase 4, #42): hall, bank, achievements
function P.Guild(st, args)
  local g = G()
  local open = g.hallOpen(st)
  -- The hall.
  UI.panel(24, 100, 300, 424, nil, nil, true)
  UI.text(40, 112, "Guild hall", { head = true, size = 20 })
  UI.text(40, 140, open and ("Built with DKP. You have " .. st.dkp .. ".") or "Opens at average level 60 with a Normal raid kill.", { size = 11.5, col = open and "muted" or "warn", w = 270 })
  for i, b in ipairs(g.HALL) do
    local y = 164 + (i - 1) * 58
    local lvl = (st.hall and st.hall[b.id]) or 0
    local cost = g.HallCost(st, b.id)
    UI.panel(36, y, 276, 52, "row")
    -- Just built: the row glows and a rising "built" stamp, for a moment.
    local age = args.built == b.id and ((GetTime and GetTime() or 0) - (args.builtAt or 0)) or 99
    if age < 1.6 and ns.db.settings.motion ~= "reduced" then
      UI.rect(36, y, 276, 52, "good", 0.35 * (1 - age / 1.6), "row")
      UI.text(150, y + 14 - age * 14, "Built!", { head = true, size = 18 + (1 - math.min(1, age * 3)) * 10, col = "good", alpha = 1 - age / 1.6, w = 120, justify = "CENTER", outline = true })
      B().Animate(1.6 - age)
    end
    UI.text(46, y + 5, b.name .. (lvl > 0 and (#b.costs > 1 and (" " .. lvl .. "/" .. #b.costs) or " · built") or ""), { size = 13, col = lvl > 0 and "good" or "ink", w = 170 })
    UI.text(46, y + 24, b.text, { size = 11, col = "muted", w = 170, wrap = true, h = 26 })
    if cost then
      UI.button(222, y + 10, 82, 32, cost .. " DKP", function()
        local r = g.Build(st, b.id)
        if r.error then B().Toast(r.error) else ns.Audio.Play("build"); B().Toast(r.built .. " built! " .. (r.say or "")); args.built = b.id; args.builtAt = GetTime and GetTime() or 0 end
        B().Render()
      end, { size = 11.5, disabled = not open or st.dkp < cost, tip = not open and "The hall isn't open yet." or st.dkp < cost and "Not enough DKP." or ("Build " .. b.name) })
    end
  end
  -- The bank and mailbox.
  UI.panel(334, 100, 300, 424, nil, nil, true)
  UI.text(350, 112, "Guild Bank", { head = true, size = 20 })
  if not st.bank then
    UI.text(350, 144, "Build it in the hall. Bind on Equip gear (about 1 in 8 dungeon drops) waits here for whoever needs it later.", { size = 12, col = "muted", w = 270, wrap = true, h = 80 })
  else
    UI.text(350, 140, #st.bank.items .. " of " .. g.bankSlots(st) .. " slots · mailbox " .. #st.bank.mail .. "/" .. g.BANK.mailMax, { size = 11.5, col = "muted" })
    local slots = g.bankSlots(st)
    for i = 1, math.min(slots, 32) do
      local it = st.bank.items[i]
      local x, y = 350 + ((i - 1) % 8) * 34, 160 + math.floor((i - 1) / 8) * 34
      UI.rect(x, y, 30, 30, "barbg")
      if it then
        UI.icon(x + 3, y + 3, 24, UI.itemIcon(it))
        UI.button(x, y, 30, 30, nil, function() P.BankItem("bank", i) end, { kind = "row", tip = it.name .. "\nGear level " .. it.lvl .. (it.slot == "armor" and (", " .. it.type) or "") .. "\nClick to give it to someone or sell it" })
      end
    end
    local my = 160 + math.ceil(math.min(slots, 32) / 8) * 34 + 8
    UI.text(350, my, "Mailbox", { size = 12.5 })
    for i, it in ipairs(st.bank.mail) do
      local x = 350 + (i - 1) * 34
      UI.rect(x, my + 20, 30, 30, "barbg"); UI.icon(x + 3, my + 23, 24, UI.itemIcon(it))
      UI.button(x, my + 20, 30, 30, nil, function() P.BankItem("mail", i) end, { kind = "row", tip = it.name .. "\nGear level " .. it.lvl .. "\nSells itself after " .. math.max(0, (it.mailUntil or 0) - (st.days or 0)) .. " play-days" })
    end
    if st.bank.tabs < g.BANK.tabs then
      UI.button(350, 478, 268, 34, "Second tab · " .. UI.money(g.BANK.tab2Gold) .. " gold", function()
        local r = g.BuyTab(st); if r.error then B().Toast(r.error) end; B().Render()
      end, { size = 12, disabled = st.gold < g.BANK.tab2Gold })
    end
  end
  -- Achievements, titles and the codex.
  UI.panel(644, 100, 292, 424, nil, nil, true)
  UI.text(660, 112, "Achievements", { head = true, size = 20 })
  local titles = g.Titles(st)
  UI.text(660, 140, #titles > 0 and ("Titles: " .. table.concat(titles, ", ")) or "No titles yet.", { size = 11.5, col = "muted", w = 260, wrap = true, h = 30 })
  local y = 172
  for _, a in ipairs(g.ACHIEVEMENTS) do
    local got = st.ach and st.ach[a.id]
    UI.icon(660, y + 1, 14, got and "check" or "lock")
    UI.text(680, y, a.name, { size = 11.5, col = got and "ink" or "muted", w = 240 })
    UI.button(656, y - 2, 268, 20, nil, nil, { kind = "row", tip = a.name .. ": " .. a.text .. (a.title and ("\nTitle: " .. a.title) or "") .. (got and ("\nDone in week " .. got) or "") })
    y = y + 20
  end
  local cx = st.codex or { classes = {}, traits = {}, rarities = {} }
  local nc, nt = 0, 0
  for _ in pairs(cx.classes) do nc = nc + 1 end
  for _ in pairs(cx.traits) do nt = nt + 1 end
  UI.text(660, 462, "Codex: " .. nc .. " of 9 classes, " .. nt .. " of 19 traits recruited", { size = 11.5, col = "muted", w = 264 })
  local partied = st.partyWeek == st.week
  UI.button(656, 488, 132, 28, partied and "Partied this week" or ("Guild party " .. g.PARTY.cost .. " g"), function()
    local r = g.GuildParty(st); B().Toast(r.error or r.msg); if not r.error then ns.Audio.Play("chest") end; B().Render()
  end, { size = 11, disabled = partied or st.gold < g.PARTY.cost, tip = "Once a week: everyone +" .. g.PARTY.morale .. " morale." })
  local trophy = st.hall and (st.hall.trophy or 0) > 0
  local np = 0
  for _ in pairs(st.plaques or {}) do np = np + 1 end
  UI.button(794, 488, 132, 28, "Trophy Hall (" .. np .. ")", function() P.Trophies() end,
    { size = 11, disabled = not trophy, tip = trophy and ("Plaques for your kills. Best Heroic score " .. UI.money(st.bestScore or 0) .. ".") or "Build the Trophy Hall first." })
end
-- Giving a banked item to someone (it binds when equipped) or selling it.
function P.BankItem(where, i)
  local g = G()
  B().OpenModal(function(st)
    local list = st.bank and (where == "mail" and st.bank.mail or st.bank.items)
    local it = list and list[i]
    if not it then return false end
    UI.panel(230, 120, 500, 300, "panel", "rule", true)
    UI.icon(250, 138, 36, UI.itemIcon(it))
    UI.text(296, 136, it.name, { head = true, size = 17, col = UI.T().rarity[it.q] or "ink" })
    UI.text(296, 162, "Gear level " .. it.lvl .. " · " .. (it.slot == "armor" and (UI.title(it.type) .. " armor") or UI.title(it.slot)) .. " · binds when equipped", { size = 11.5, col = "muted" })
    local cands = {}
    for _, c in ipairs(st.roster) do
      if g.canWear(c, it) then cands[#cands + 1] = { c = c, gain = it.lvl - c.gear[it.slot].lvl } end
    end
    table.sort(cands, function(a, b) if a.gain ~= b.gain then return a.gain > b.gain end return a.c.id < b.c.id end)
    for k = 1, math.min(6, #cands) do
      local cd = cands[k]
      local x, y = 250 + ((k - 1) % 3) * 156, 196 + math.floor((k - 1) / 3) * 48
      UI.button(x, y, 150, 42, "", function() B().Toast(g.FromBank(st, where, i, cd.c.id)); ns.Audio.Play("assign"); B().CloseModal() end,
        { kind = k == 1 and cd.gain > 0 and "selected" or "normal", tip = "Give it to " .. cd.c.name .. UI.traitTip(cd.c) })
      UI.portrait(x + 6, y + 6, 30, cd.c.cls, cd.c.look)
      UI.text(x + 42, y + 13, cd.c.name, { size = 12, w = 66 })
      UI.text(x + 100, y + 13, (cd.gain > 0 and "+" or "") .. cd.gain, { size = 12, w = 34, justify = "RIGHT" })
    end
    if #cands == 0 then UI.text(250, 210, "Nobody on the roster can wear this.", { size = 12, col = "muted" }) end
    UI.button(250, 360, 160, 40, "Sell " .. g.sellValue(it) .. " g", function() B().Toast(g.SellFromBank(st, where, i)); B().CloseModal() end)
    UI.button(560, 360, 150, 40, "Close", function() B().CloseModal() end)
  end)
end

-- ------------------------------------------------------------------ attunements (Phase 4, #41)
function P.Attunements(st)
  local g = G()
  UI.panel(24, 136, 912, 388, nil, nil, true)
  UI.text(44, 150, "Attunements", { head = true, size = 22 })
  UI.text(44, 180, "Each chain attunes the guild once. Every raider then needs one catch-up dungeon run (a dungeon party or a keystone) before their first ranked pull.", { size = 12, col = "muted", w = 860 })
  for k, id in ipairs(g.ATTUNE_ORDER) do
    local ch, a = g.ATTUNE[id], st.attune and st.attune[id] or { step = 99, got = 0, done = true }
    local x = 44 + (k - 1) * 446
    UI.text(x, 214, ch.name .. (a.done and " · attuned" or ""), { head = true, size = 17, col = a.done and "good" or "ink" })
    for i, step in ipairs(ch.steps) do
      local y = 244 + (i - 1) * 42
      local done = a.done or i < a.step
      local now = not a.done and i == a.step
      UI.panel(x, y, 430, 36, now and "row" or "panel", now and "accent" or "rule")
      UI.icon(x + 8, y + 10, 16, done and "check" or (now and "scroll" or "lock"))
      UI.text(x + 32, y + 10, step.text .. ((now and (step.need or 1) > 1) and (" (" .. a.got .. "/" .. step.need .. ")") or ""), { size = 12, col = done and "muted" or "ink", w = now and step.ev == "talk" and 300 or 390 })
      if now and step.ev == "talk" then
        UI.button(x + 340, y + 4, 84, 28, "Talk", function()
          local r = g.AttuneTalk(st, id)
          if r[1] then B().Toast(r[1].say or "Done."); if r[1].finished then B().Toast("Attuned: " .. r[1].finished .. "!") end end
          ns.Audio.Play("assign"); B().Render()
        end, { kind = "primary", size = 12 })
      end
    end
  end
  local behind = {}
  for _, c in ipairs(st.roster) do if not c.caught then behind[#behind + 1] = c.name end end
  if #behind > 0 then UI.text(44, 500, "Still need a catch-up dungeon run: " .. table.concat(behind, ", "), { size = 12, w = 860 }) end
end

-- ------------------------------------------------------------------ journal
local function stripFill(s) return (string.gsub(s, "{%w+}", "...")) end
function P.Journal(st, args)
  local g = G()
  local view = args.view or ((args.boss == "onyxiety") and "onyx" or "molten")
  local sel = g.BOSS[args.boss or (view == "onyx" and "onyxiety" or "magmadad")]
  -- Three views (Phase 4): the Molten Bore, Onyxiety's Lair, and the attunement chains.
  for k, v in ipairs({ { "molten", "Molten Bore" }, { "onyx", "Onyxiety" }, { "attune", "Attunements" } }) do
    UI.button(24 + (k - 1) * 86, 100, 82, 28, v[2], function() B().Go("Journal", { view = v[1] }) end, { size = 11.5, kind = view == v[1] and "selected" or "normal" })
  end
  if view == "attune" then return P.Attunements(st) end
  for i, b in ipairs(view == "onyx" and { g.ONYX } or g.BOSSES) do
    local y = 136 + (i - 1) * 76
    local seen = st.progress[b.id].pulls > 0
    local found, total = 0, #b.abilities
    for _, a in ipairs(b.abilities) do if (st.journal[b.id] or {})[a.id] then found = found + 1 end end
    UI.panel(24, y, 250, 68, "row", b.id == sel.id and "accent" or "rule")
    if seen then bossArt(32, y + 8, 52, 52, b) else UI.rect(32, y + 8, 52, 52, "barbg"); UI.icon(48, y + 24, 20, "lock") end
    UI.text(94, y + 11, seen and b.name or "Not reached yet", { size = 13, col = seen and "ink" or "muted" })
    if seen then
      UI.text(94, y + 29.5, bossState(st, b), { size = 11.5, col = "muted" })
      UI.text(94, y + 46.5, found .. "/" .. total .. " abilities found", { size = 11.5 })
    end
    UI.button(24, y, 250, 68, nil, function() B().Go("Journal", { boss = b.id }) end, { kind = "row", disabled = not seen, tip = seen and ("Read about " .. b.name) or "Not reached yet" })
  end
  local b = sel
  UI.panel(288, 100, 648, 424, nil, nil, true)
  bossArt(306, 118, 170, 120, b)
  UI.text(492, 122, b.name, { head = true, size = 24 })
  local p = st.progress[b.id]
  UI.text(492, 156, (b.raid and b.raid or ("Boss " .. b.index .. " of 5")) .. " · pulled " .. p.pulls .. (p.pulls == 1 and " time · " or " times · ") .. p.normalKills .. " Normal and " .. p.heroicKills .. " Heroic kills", { size = 12, col = "muted", w = 430 })
  UI.text(492, 179.5, b.pull, { size = 12.5, w = 430 })
  local fam = 0
  if #st.roster > 0 then
    local ids = {}
    for _, c in ipairs(st.roster) do ids[#ids + 1] = c.id end
    fam = g.famAvg(st, ids, b.id)
  end
  UI.panel(492, 206, 236, 26, "row")
  UI.text(504, 212, "Your raid knows this fight:", { size = 11.5 }); UI.bar(668, 215, 50, 8, fam / 10, "accent")
  UI.text(306, 249, "Abilities", { head = true, size = 17 })
  local y = 276
  for _, a in ipairs(b.abilities) do
    local wk = (st.journal[b.id] or {})[a.id]
    UI.panel(306, y, 612, 46, wk and "row" or "panel", "rule")
    if wk then
      UI.icon(316, y + 15, 16, "check")
      UI.text(342, y + 6, a.name, { size = 13 }); UI.text(842, y + 8, "found week " .. wk, { size = 11, col = "muted", w = 66, justify = "RIGHT" })
      UI.text(342, y + 25.5, a.text, { size = 11.5, col = "muted", w = 566 })
    else
      UI.text(318, y + 11, "?", { head = true, size = 20, col = "muted" })
      UI.text(342, y + 6, "Not seen yet", { size = 13, col = "muted" })
      UI.text(342, y + 25.5, "Pull again: it shows up later in the fight.", { size = 11.5, col = "muted" })
    end
    y = y + 52
  end
  y = math.max(y, 432)
  UI.text(306, y + 3, "Worked out", { head = true, size = 17 }); y = y + 27
  local any = false
  for _, l in ipairs(g.LESSONS[b.id] or {}) do
    local tier = (st.lessonTier or {})[b.id .. ":" .. l.id] or -1
    if tier >= 1 and y < 500 then
      any = true
      local solid = tier >= 2
      UI.panel(306, y, 612, 26, solid and "row" or "panel", solid and "good" or "rule")
      if solid then UI.icon(314, y + 5, 16, "check") end
      UI.text(334, y + 6, stripFill(solid and l.t[3] or ("Clue: " .. l.t[2])), { size = 11.5, col = solid and "ink" or "muted", w = 576 })
      y = y + 30
    end
  end
  if not any then UI.text(306, y, "Nothing yet. The recap after each wipe gets clearer as your raid learns the fight.", { size = 12, col = "muted" }) end
end

-- ------------------------------------------------------------------ settings
function P.Settings(st, args)
  -- Layout follows ux/hifi/settings-*.svg: sections on the left, the chosen one on the right.
  B().tabs = false
  local s = ns.db.settings
  local section = args.section or "Display"
  UI.panel(24, 70, 200, 454)
  for i, t in ipairs({ "Display", "Playback", "Accessibility", "Guild data" }) do
    UI.button(36, 84 + (i - 1) * 48, 176, 40, t, function() B().Go("Settings", { section = t }) end, { kind = t == section and "selected" or "normal", size = 13.5 })
  end
  UI.panel(238, 70, 698, 454, nil, nil, true)
  local function seg(x, y, opts, cur, set, w)
    for i, o in ipairs(opts) do
      UI.button(x + (i - 1) * (w + 6), y, w, 34, o[2], function() set(o[1]); B().Render() end, { kind = o[1] == cur and "selected" or "normal", size = 12.5 })
    end
  end
  -- label(y): y is the hi-fi baseline of the label; the addon draws from the top of the line.
  local function label(y, a, b) UI.text(262, y - 13.5, a, { size = 13.5 }); if b then UI.text(262, y + 6.5, b, { size = 11.5, col = "muted" }) end end
  local function heading(y, t) UI.text(262, y - 18, t, { head = true, size = 18 }) end
  local function playback(top)
    heading(top + 18, "Playback")
    label(top + 54, "Motion", "Summary only skips playback")
    seg(440, top + 34, { { "animated", "Full" }, { "summary", "Summary only" } }, s.playback, function(v) s.playback = v end, 120)
    label(top + 110, "Speed")
    seg(440, top + 92, { { 1, "x1" }, { 2, "x2" }, { 4, "x4" } }, s.speed or 1, function(v) s.speed = v end, 64)
  end
  if section == "Display" then
    heading(104, "Board")
    label(140, "Theme", "Auto follows the time of day")
    seg(440, 120, { { "light", "Field Journal" }, { "dark", "Midnight" }, { "auto", "Auto" } }, s.theme, function(v) s.theme = v end, 136)
    label(196, "Size", "Same as /fpr scale")
    UI.button(440, 178, 40, 30, "-", function() B().SetScale((s.scale or 1) - 0.05) end, { tip = "Smaller" })
    UI.text(486, 184, math.floor((s.scale or 1) * 100 + 0.5) .. "%", { size = 14, w = 60, justify = "CENTER" })
    UI.button(552, 178, 40, 30, "+", function() B().SetScale((s.scale or 1) + 0.05) end, { tip = "Bigger" })
    label(250, "Position", "Lost it? /fpr reset")
    UI.button(440, 232, 150, 36, "Reset to centre", function() s.point = nil; B().ApplyPosition() end, { size = 12.5 })
    playback(288)
    heading(452, "Checks")
    label(486, "Self-test", "Every golden fight, here")
    UI.button(440, 466, 150, 38, "Run self-test", function() ns.SelfTestRun(); B().Render() end, { size = 13 })
    if ns.lastSelfTest then UI.text(602, 474, ns.lastSelfTest, { size = 12, col = ns.lastSelfTestOk and "good" or "bad", w = 210 }) end
  elseif section == "Playback" then
    playback(86)
    UI.text(262, 250, "Playback replays a pull that is already decided. Skipping never changes the result.", { size = 12, col = "muted", w = 640 })
  elseif section == "Accessibility" then
    heading(104, "Keyboard and sound")
    label(140, "Keyboard", "Tab moves between buttons; Enter presses; Escape lets go")
    seg(560, 120, { { true, "On" }, { false, "Off" } }, s.keys ~= false, function(v) s.keys = v end, 64)
    label(196, "Sounds", "Every sound also shows on screen")
    seg(560, 176, { { true, "On" }, { false, "Off" } }, s.sound ~= false, function(v) s.sound = v end, 64)
    label(252, "Effects", "Reduced: no shaking, no floating numbers")
    seg(560, 232, { { "full", "Full" }, { "reduced", "Reduced" } }, s.motion or "full", function(v) s.motion = v end, 90)
    label(308, "Officer's notes", "One suggested next step on the hub in the first weeks")
    seg(560, 288, { { true, "On" }, { false, "Off" } }, s.tips ~= false, function(v) s.tips = v end, 64)
    UI.text(262, 348, "In combat the board hands every key back to the game.", { size = 12, col = "muted", w = 640 })
  else
    heading(104, "Guild data")
    UI.text(262, 122, "Your guild is saved with your account (FlightPathRaidersDB). Week " .. st.week .. ", " .. #st.roster .. " raiders.", { size = 12.5, w = 640 })
    label(180, "New guild", "Starts over. This one is gone for good.")
    UI.button(560, 160, 150, 36, "New guild", function()
      confirm("Start a new guild? This one is gone for good.", function() ns.db.guild = nil; B().Go("Hub") end, "Start over")
    end, { size = 12.5 })
    label(236, "Board name: " .. ns.Sync.Who().guild, "Your runs post under it. /fpr name changes it")
    label(292, "Practice guildies", "Four made-up guilds on your boards until beta")
    seg(560, 272, { { true, "On" }, { false, "Off" } }, s.guildies ~= false, function(v) s.guildies = v; if v then ns.db.guildiesWeek = nil; ns.Sync.Guildies(G().WeekOf(st)) end end, 64)
    label(348, "Practice reset", "Normal lockouts reset; kills pay nothing until the server's reset")
    UI.button(560, 328, 150, 36, "Practice reset", function()
      confirm("Reset the Normal lockouts for practice? Until the server's weekly reset, kills pay no gold, DKP or loot, and Heroic and Mythic wait.", function()
        B().Toast(G().PracticeReset(st)); B().Render() end, "Practice reset")
    end, { size = 12.5 })
  end
  UI.button(820, 466, 96, 40, "Done", function() B().Go("Hub") end, { kind = "primary", size = 19 })
end

-- ------------------------------------------------------------------ leaderboards (Phase 4, #43)
-- Built from checked run records only (engine/ladder.lua): your guildies' and, until beta, practice guildies'.
function P.Boards(st, args)
  local g, Ld, S = G(), ns.Ladder, ns.Sync
  args.opened = args.opened or (GetTime and GetTime() or 0)
  local age = (ns.db.settings.motion == "reduced") and 99 or ((GetTime and GetTime() or 0) - args.opened)
  if age < 1.5 then B().Animate(1.5 - age) end
  -- Rows slide in one after another the first moment the page opens.
  local function slide(i) local a = math.max(0, math.min(1, (age - 0.08 * i) / 0.25)) return a, math.floor((1 - a) * 24) end
  local view = S.View()
  local week = g.WeekOf(st)
  local mode, raid = args.mode or "heroic", args.raid or "molten"
  local me = S.Me()
  local function who(e)
    local sim = S.SIM_BY[e.tag] ~= nil
    return e.guild .. " (" .. e.tag .. ")", sim, e.tag == me
  end
  -- This week's ranked board.
  UI.panel(24, 100, 300, 424, nil, nil, true)
  UI.text(40, 112, "This week", { head = true, size = 20 })
  UI.text(40, 140, "Resets " .. P.untilReset() .. ". Best score per guild.", { size = 11.5, col = "muted", w = 270 })
  for i, m in ipairs({ { "heroic", "Heroic" }, { "mythic", "Mythic" } }) do
    UI.button(40 + (i - 1) * 60, 162, 56, 28, m[2], function() B().Go("Boards", { mode = m[1], raid = raid }) end, { kind = m[1] == mode and "selected" or "normal", size = 11.5 })
  end
  for i, r in ipairs({ { "molten", "Molten" }, { "onyx", "Onyxiety" } }) do
    UI.button(164 + (i - 1) * 76, 162, 72, 28, r[2], function() B().Go("Boards", { mode = mode, raid = r[1] }) end, { kind = r[1] == raid and "selected" or "normal", size = 11, tip = g.RAIDS[r[1]] })
  end
  local rows = Ld.Raid(view, week, mode, raid)
  local disputed = Ld.Disputed(view, week, mode, raid)
  if #disputed > 0 then
    UI.text(40, 482, "Disputed (two different runs under one name): " .. table.concat(disputed, ", "), { size = 11, col = "bad", w = 270 })
  end
  for i = 1, math.min(9, #rows) do
    local e = rows[i]
    local y = 198 + (i - 1) * 34
    local sa, sdx = slide(i)
    local name, sim, mine = who(e)
    UI.panel(36 + sdx, y, 276, 30, "row")
    UI.text(44 + sdx, y + 8, i .. ".", { alpha = sa, size = 12.5, w = 22, col = i == 1 and "good" or "ink" })
    UI.text(66 + sdx, y + 3, e.guild, { alpha = sa, size = 12, w = 160, col = mine and "good" or "ink" })
    UI.text(66 + sdx, y + 17, e.tag .. (sim and " · practice" or ""), { alpha = sa, size = 11, w = 160, col = "muted" })
    UI.text(226 + sdx, y + 8, UI.money(e.score), { alpha = sa, size = 12.5, w = 78, justify = "RIGHT" })
    UI.button(36, y, 276, 30, nil, nil, { kind = "row", tip = name .. "\n" .. e.kills .. " kills, " .. e.wipes .. " wipes, " .. e.benched .. " benched\n" .. e.fights .. " pulls, every one replayed and checked" })
  end
  if #rows == 0 then UI.text(40, 206, "No " .. g.MODES[mode].label .. " runs in " .. g.RAIDS[raid] .. " yet this week.", { size = 12, col = "muted", w = 270, wrap = true, h = 40 }) end
  local mine = 0
  for _, e in ipairs(rows) do if e.tag == me then mine = e.score end end
  UI.text(40, 504, "Your score: " .. UI.money(g.rankedScore(st, mode)), { size = 11.5, col = "muted", w = 270 })
  -- The keystone ladder.
  local season = g.SeasonOf(week)
  UI.panel(334, 100, 300, 424, nil, nil, true)
  UI.text(350, 112, "Keystone ladder", { head = true, size = 20 })
  UI.text(350, 140, "Season " .. season .. ": highest key, then fewest rounds.", { size = 11.5, col = "muted", w = 270 })
  local keys = Ld.Keys(view, season)
  for i = 1, math.min(10, #keys) do
    local e = keys[i]
    local y = 164 + (i - 1) * 34
    local sa, sdx = slide(i)
    local name, sim, mineK = who(e)
    UI.panel(346 + sdx, y, 276, 30, "row")
    UI.text(354 + sdx, y + 8, i .. ".", { alpha = sa, size = 12.5, w = 22, col = i == 1 and "good" or "ink" })
    UI.text(376 + sdx, y + 3, e.guild, { alpha = sa, size = 12, w = 160, col = mineK and "good" or "ink" })
    UI.text(376 + sdx, y + 17, e.tag .. (sim and " · practice" or ""), { alpha = sa, size = 11, w = 160, col = "muted" })
    UI.text(536 + sdx, y + 8, "+" .. e.level .. " · " .. e.rounds .. "r", { alpha = sa, size = 12.5, w = 78, justify = "RIGHT" })
    UI.button(346, y, 276, 30, nil, nil, { kind = "row", tip = name .. "\n+" .. e.level .. " in " .. e.rounds .. " rounds" })
  end
  if #keys == 0 then UI.text(350, 172, "No keystones cleared this season yet.", { size = 12, col = "muted", w = 270 }) end
  -- Halls of fame and shame.
  UI.panel(644, 100, 292, 424, nil, nil, true)
  UI.text(660, 112, "Hall of fame", { head = true, size = 20 })
  local fame = Ld.Fame(view, week)
  local y = 144
  for i = 1, math.min(6, #fame) do
    local f = fame[i]
    UI.icon(660, y + 1, 14, "chest")
    UI.text(680, y, (f.week and ("Week " .. (f.week - week + st.week)) or ("Season " .. f.season .. ", #" .. f.place)) .. ": " .. f.what, { size = 11, col = "muted", w = 244 })
    UI.text(680, y + 15, f.who .. (f.score and (" · " .. UI.money(f.score)) or (" · +" .. f.level)), { size = 11.5, w = 244 })
    y = y + 36
  end
  if #fame == 0 then UI.text(660, y, "Each week's winners land here at the reset.", { size = 11.5, col = "muted", w = 260 }); y = y + 24 end
  y = math.max(y + 8, 300)
  UI.text(660, y, "Hall of shame", { head = true, size = 17 })
  y = y + 28
  local shame = Ld.Shame(view, week)
  for _, s in ipairs(shame) do
    UI.icon(660, y + 1, 14, "warn")
    UI.text(680, y, s.what .. ": " .. s.who .. " (" .. s.n .. ")", { size = 11.5, w = 244 })
    y = y + 22
  end
  if #shame == 0 then UI.text(660, y, "Nobody has embarrassed themselves yet.", { size = 11.5, col = "muted", w = 260 }) end
  local stt = S.stats
  UI.text(660, 480, "Checked by replay: " .. stt.got .. " kept, " .. stt.rejected .. " turned away", { size = 11, col = "muted", w = 264 })
  if stt.lastWhy then UI.button(656, 496, 272, 20, nil, nil, { kind = "row", tip = "Last record turned away:\n" .. stt.lastWhy }) ; UI.text(660, 500, "Why was one turned away?", { size = 11, col = "muted", w = 264 }) end
end

-- The Trophy Hall: a plaque for every boss and mode killed (gold, cosmetic).
function P.Trophies()
  local g = G()
  B().OpenModal(function(st)
    UI.panel(150, 96, 660, 380, "panel", "rule", true)
    UI.icon(170, 114, 30, "chest")
    UI.text(212, 112, "The Trophy Hall", { head = true, size = 20 })
    UI.text(212, 138, "A plaque for every boss and mode you've killed. Only for show. Six earns a title.", { size = 12, col = "muted", w = 560 })
    local modes = { "normal", "heroic", "mythic" }
    for m, mode in ipairs(modes) do UI.text(400 + (m - 1) * 130, 166, g.MODES[mode].label, { size = 12.5, col = "muted", w = 120, justify = "CENTER" }) end
    for i, b in ipairs(g.RAID_BOSSES) do
      local y = 186 + (i - 1) * 40
      UI.panel(170, y, 620, 34, "row")
      UI.text(182, y + 10, b.name, { size = 12.5, w = 210 })
      for m, mode in ipairs(modes) do
        local x = 400 + (m - 1) * 130
        local has = st.plaques and st.plaques[b.id .. ":" .. mode]
        if has then
          UI.icon(x + 4, y + 9, 16, "check"); UI.text(x + 24, y + 10, "On the wall", { size = 11.5, col = "good", w = 96 })
        else
          local cost, why = g.PlaqueCost(st, b.id, mode)
          UI.button(x, y + 4, 120, 26, UI.money(cost or g.PLAQUE[mode]) .. " g", function()
            local r = g.Plaque(st, b.id, mode); B().Toast(r.error or r.msg); if not r.error then ns.Audio.Play("build") end
          end, { size = 11, disabled = not cost or st.gold < cost, tip = why or ("A plaque for " .. b.name .. " on " .. g.MODES[mode].label) })
        end
      end
    end
    UI.button(670, 430, 120, 34, "Close", function() B().CloseModal() end)
  end)
end
