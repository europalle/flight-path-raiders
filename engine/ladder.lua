-- Flight Path Raiders: ranked run records and the guild's leaderboards (design doc 11, Phase 4).
--
-- A run record is a week's ranked run (one mode, one raid) or a season's best keystone, as one string:
--   FPRR1|<engine>|<week>|<mode>|<raid>|<guild>|<tag>|<score>|<drama>|<time>~<fight>~<fight>...
--   FPRK1|<engine>|<week>|<season>|<dungeon>|<level>|<guild>|<tag>|<rounds>|<time>|<n>~<fight>~<fight>~<fight>
--   (n: how many keys the guild had started that week; the fights' seeds come from the week, dungeon, level and n)
-- Each fight is a replay record (engine/replay.lua). Numbers are base 36; guild and tag escape %|/,.~ as %XX.
--
-- Verify rebuilds every fight and accepts the record only if all of it holds:
--   every fight matches its checksum (the engine rebuilt the same fight);
--   ranked raids: each fight's seed is that week's seed for its place in the run, the bosses come in order and
--     none is fought after its kill, nobody who died comes back, gear sits in the ranked band, no War Room card,
--     a full Mythic wipe ends the run, and the score is what G.RunScore makes of the rebuilt fights;
--   keystones: the dungeon's three bosses in order, all killed within 60 rounds in all, this week's affixes,
--     a party of five, the key level the header says.
-- What it can't check: that the raiders exist in the poster's guild, or who sent the record. Characters are
-- held to sane limits (skill, familiarity, morale, gear) instead. Ranked fights can be solved offline with the
-- open engine; that was accepted (Director, 2026-11-18).
--
-- A board is plain data ({ recs = { [id] = { raw, e } } }) so the addon can save it. The leaderboards, the hall
-- of fame and the hall of shame are all worked out from the records, so two clients with the same records
-- show the same boards, whatever order the records arrived in.
local _, ns = ...
if not ns then ns = FPR_ENGINE or {}; FPR_ENGINE = ns end
local Ld = {}
ns.Ladder = Ld
Ld.KEEP_WEEKS = 20

local floor = math.floor
local DIG = "0123456789abcdefghijklmnopqrstuvwxyz"
local function b36(n)
  n = floor(n)
  if n == 0 then return "0" end
  local neg = n < 0
  if neg then n = -n end
  local s = ""
  while n > 0 do local d = n % 36; s = string.sub(DIG, d + 1, d + 1) .. s; n = floor(n / 36) end
  return (neg and "-" or "") .. s
end
local function n36(s)
  if type(s) ~= "string" or s == "" then error("FPR: bad number", 0) end
  local neg = string.sub(s, 1, 1) == "-"
  local v = tonumber(neg and string.sub(s, 2) or s, 36)
  if not v then error("FPR: bad number", 0) end
  return neg and -v or v
end
local function esc(s) return (string.gsub(s or "", "[%%|/,%.~]", function(c) return string.format("%%%02X", string.byte(c)) end)) end
local function unesc(s) return (string.gsub(s, "%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)) end
local function split(s, sep)
  local out, start = {}, 1
  while true do
    local i = string.find(s, sep, start, true)
    if not i then out[#out + 1] = string.sub(s, start); return out end
    out[#out + 1] = string.sub(s, start, i - 1); start = i + 1
  end
end
function Ld.Hash(s)
  local h = 5381.0  -- floats: Fengari's integers are 32-bit
  for i = 1, #s do h = (h * 33.0 + string.byte(s, i)) % 2147483647 end
  return b36(h)
end
local function clean(name, n) name = tostring(name or ""); name = string.gsub(name, "[%c]", ""); return string.sub(name, 1, n) end

-- ---------------------------------------------------------------- making records
-- who = { guild = "Guild name", tag = "Poster" }. Returns nil when there is no run this week.
function Ld.RunRecord(st, mode, raid, who, now)
  local G = ns.Game
  local fights = (G.RankedLog(st)[mode] or {})[raid]
  if not fights or #fights == 0 then return nil end
  local recs = {}
  for i, f in ipairs(fights) do recs[i] = f.rec end
  local score = G.RunScore(mode, fights)
  return table.concat({ "FPRR1", b36(ns.ENGINE_VERSION), b36(G.WeekOf(st)), mode, raid, esc(clean(who.guild, 24)), esc(clean(who.tag, 24)),
    b36(score), b36(st.dramaWeek or 0), b36(now or 0) }, "|") .. "~" .. table.concat(recs, "~")
end
function Ld.KeyRecord(st, who, now)
  local G = ns.Game
  local br = st.keystone and st.keystone.bestRun
  if not br or br.season ~= G.SeasonOf(G.WeekOf(st)) then return nil end
  return table.concat({ "FPRK1", b36(ns.ENGINE_VERSION), b36(br.week), b36(br.season), br.dungeon, b36(br.level), esc(clean(who.guild, 24)), esc(clean(who.tag, 24)),
    b36(br.rounds), b36(now or 0), b36(br.n or 0) }, "|") .. "~" .. table.concat(br.recs, "~")
end

-- ---------------------------------------------------------------- checking records
local function sane(c, ranked, mode)
  local G = ns.Game
  if type(c.name) ~= "string" or c.name == "" then return "a raider has no name" end
  if (c.skill or 0) > 100 or (c.fam or 0) > floor(ns.Progress.RULES.fam_cap / 10) or (c.morale or 0) > 100 then
    return c.name .. " has skill, familiarity or morale past the limit"
  end
  if (c.firegear or 0) > 2 then return c.name .. " has too much fire resistance gear" end
  local band = ranked and ((mode == "mythic") and G.ECON.mythicBand or G.ECON.heroicBand) or { 1, G.ECON.mythicLoot[2] }
  if not c.gl or c.gl < band[1] or c.gl > band[2] then return c.name .. "'s gear level " .. tostring(c.gl) .. " is outside " .. band[1] .. "-" .. band[2] end
  return nil
end
local function rebuild(rec)
  local r, input = ns.Replay.Verify(rec)
  if not r then return nil, input end
  local dead = {}
  for i = 1, #r.raid do if not r.raid[i].alive then dead[#dead + 1] = input.raid[i].name end end
  return { input = input, result = r.result, rounds = r.rounds, dead = dead, size = #input.raid }
end

local function verifyRaid(h, fights)
  local G = ns.Game
  if #h ~= 10 then return nil, "the header has " .. #h .. " parts, not 10" end
  local e = { kind = "raid", week = n36(h[3]), mode = h[4], raid = h[5], guild = unesc(h[6]), tag = unesc(h[7]), score = n36(h[8]),
    drama = n36(h[9]), t = n36(h[10]) }
  if e.mode ~= "heroic" and e.mode ~= "mythic" then return nil, "only Heroic and Mythic runs are ranked" end
  if not G.RAIDS[e.raid] then return nil, "unknown raid" end
  if #fights == 0 or #fights > 40 then return nil, "a run has 1 to 40 fights" end
  local order = {}
  for _, b in ipairs(G.RAID_BOSSES) do if G.raidOf(b.id) == e.raid then order[#order + 1] = b.id end end
  local nextBoss, gone, built, ended = 1, {}, {}, false
  for i, rec in ipairs(fights) do
    if ended then return nil, "fight " .. i .. " comes after a full Mythic wipe ended the run" end
    local f, why = rebuild(rec)
    if not f then return nil, "fight " .. i .. ": " .. tostring(why) end
    local inp = f.input
    if inp.mode ~= e.mode then return nil, "fight " .. i .. " is not " .. e.mode end
    if inp.boss ~= order[nextBoss] then return nil, "fight " .. i .. " is " .. tostring(inp.boss) .. "; the run needs " .. tostring(order[nextBoss]) .. " next" end
    if inp.seed ~= G.RankedSeed(e.week, G.BOSS[inp.boss].index, e.mode, i - 1) then return nil, "fight " .. i .. " was not fought on that week's seed" end
    if inp.tactic2 then return nil, "fight " .. i .. " has a War Room card (Normal only)" end
    if #inp.raid < 1 or #inp.raid > 10 then return nil, "fight " .. i .. " has " .. #inp.raid .. " raiders" end
    local names = {}
    for _, c in ipairs(inp.raid) do
      if names[c.name] then return nil, "two raiders called " .. c.name end
      names[c.name] = true
      if gone[c.name] then return nil, c.name .. " died earlier in the run and was benched" end
      local bad = sane(c, true, e.mode)
      if bad then return nil, "fight " .. i .. ": " .. bad end
    end
    for _, n in ipairs(f.dead) do gone[n] = true end
    if f.result == "kill" then nextBoss = nextBoss + 1 end
    if e.mode == "mythic" and #f.dead == f.size then ended = true end
    built[i] = f
  end
  local score, parts = G.RunScore(e.mode, built)
  if score ~= e.score then return nil, "the score says " .. e.score .. " but the fights make " .. score end
  e.kills, e.wipes, e.benched, e.fights = parts.kills, parts.wipes, parts.benched, #fights
  return e
end

local function verifyKey(h, fights)
  local G = ns.Game
  if #h ~= 11 then return nil, "the header has " .. #h .. " parts, not 11" end
  local e = { kind = "key", n = n36(h[11]), week = n36(h[3]), season = n36(h[4]), dungeon = h[5], level = n36(h[6]), guild = unesc(h[7]), tag = unesc(h[8]),
    rounds = n36(h[9]), t = n36(h[10]) }
  if G.SeasonOf(e.week) ~= e.season then return nil, "week and season don't agree" end
  local D, di
  for i, d in ipairs(G.DUNGEONS) do if d.id == e.dungeon then D, di = d, i end end
  if not D then return nil, "unknown dungeon" end
  if #fights ~= #D.bosses then return nil, "a keystone has " .. #D.bosses .. " fights" end
  local affixes = G.AffixesFor(e.week)
  local total = 0
  for i, rec in ipairs(fights) do
    local f, why = rebuild(rec)
    if not f then return nil, "fight " .. i .. ": " .. tostring(why) end
    local inp = f.input
    if inp.mode ~= "keystone" or inp.boss ~= D.bosses[i] then return nil, "fight " .. i .. " is not " .. D.name .. "'s boss " .. i end
    if inp.key ~= e.level then return nil, "fight " .. i .. " is not a +" .. e.level end
    if e.n < 0 or e.n > 500 or inp.seed ~= G.KeySeed(e.week, di, e.level, i, e.n) then return nil, "fight " .. i .. " was not fought on that week's seed" end
    local a = inp.affixes or {}
    if #a ~= #affixes or a[1] ~= affixes[1] or a[2] ~= affixes[2] then return nil, "fight " .. i .. " doesn't have that week's affixes" end
    if #inp.raid ~= 5 then return nil, "a keystone party is 5" end
    for _, c in ipairs(inp.raid) do local bad = sane(c, false) if bad then return nil, bad end end
    if f.result ~= "kill" then return nil, "fight " .. i .. " is not a kill" end
    total = total + f.rounds
  end
  if total ~= e.rounds then return nil, "the record says " .. e.rounds .. " rounds; the fights take " .. total end
  if total > G.KEY.maxRounds then return nil, "over the " .. G.KEY.maxRounds .. "-round timer" end
  e.fights = #fights
  return e
end

-- Returns the entry (what boards need) or nil, why.
function Ld.Verify(raw)
  if type(raw) ~= "string" or #raw > 60000 then return nil, "not a record" end
  local parts = split(raw, "~")
  local h = split(parts[1], "|")
  local fights = {}
  for i = 2, #parts do fights[#fights + 1] = parts[i] end
  local ok, e, why = pcall(function()
    if (h[1] == "FPRR1" or h[1] == "FPRK1") and n36(h[2]) ~= ns.ENGINE_VERSION then
      return nil, "made with engine " .. n36(h[2]) .. "; this client runs engine " .. ns.ENGINE_VERSION
    end
    if h[1] == "FPRR1" then return verifyRaid(h, fights) end
    if h[1] == "FPRK1" then return verifyKey(h, fights) end
    return nil, "not a run record"
  end)
  if not ok then return nil, "damaged record: " .. tostring(e) end
  if not e then return nil, why end
  e.id = Ld.Hash(raw)
  return e
end

-- ---------------------------------------------------------------- boards
function Ld.NewBoard() return { recs = {}, bad = {}, checked = 0, rejected = 0 } end
local function slot(e)
  if e.kind == "raid" then return "r:" .. e.week .. ":" .. e.mode .. ":" .. e.raid .. ":" .. e.tag end
  return "k:" .. e.season .. ":" .. e.tag
end
-- Which of two records for the same slot stands: the longer run (a later post of the same run), or the
-- better key (higher, then fewer rounds). Ties: the smaller id, so every client picks the same one.
local function better(a, b)
  if a.kind == "raid" then
    if a.fights ~= b.fights then return a.fights > b.fights end
  else
    if a.level ~= b.level then return a.level > b.level end
    if a.rounds ~= b.rounds then return a.rounds < b.rounds end
  end
  return a.id < b.id
end
-- Adds a record that has passed Verify (entry e). Returns "new", "better", "kept" or "known".
local function fightsOf(raw) return string.match(raw, "^[^~]*~(.*)$") or "" end
-- Raid runs: a later post of the same run repeats the earlier fights and adds more. Two posts for one player
-- and week that are not one run (someone posting under another's name) make the slot disputed: neither shows,
-- on every client, whichever arrived first.
function Ld.Put(board, raw, e)
  if board.recs[e.id] then return "known" end
  board.drop = board.drop or {}
  board.disputed = board.disputed or {}
  local s = slot(e)
  if board.disputed[s] then board.drop[e.id] = true; return "disputed" end
  board.recs[e.id] = { raw = raw, e = e }
  for id, r in pairs(board.recs) do
    if id ~= e.id and slot(r.e) == s then
      if e.kind == "raid" then
        local a, b = fightsOf(raw), fightsOf(r.raw)
        local long, short = a, b
        if #b > #a then long, short = b, a end
        if long ~= short and string.sub(long, 1, #short + 1) ~= short .. "~" then
          board.recs[id] = nil; board.recs[e.id] = nil; board.drop[id] = true; board.drop[e.id] = true
          board.disputed[s] = true
          return "disputed"
        end
      end
      if better(e, r.e) then board.recs[id] = nil; board.drop[id] = true; return "better" end
      board.recs[e.id] = nil; board.drop[e.id] = true; return "kept"
    end
  end
  return "new"
end
function Ld.Disputed(board, week, mode, raid)
  local out = {}
  for s in pairs(board.disputed or {}) do
    local w, m, r, tag = string.match(s, "^r:(%d+):(%a+):(%a+):(.*)$")
    if tonumber(w) == week and m == mode and r == raid then out[#out + 1] = tag end
  end
  table.sort(out)
  return out
end
-- Checks and adds. Returns status, entry or why. sender: who posted it to the guild themselves (their own
-- run must carry their name); nil for a record passed along on request.
function Ld.Add(board, raw, sender)
  local id = Ld.Hash(raw)
  if board.recs[id] or (board.drop and board.drop[id]) then return "known" end
  if board.bad[id] then return "rejected", board.bad[id] end
  local e, why = Ld.Verify(raw)
  board.checked = board.checked + 1
  if not e then board.bad[id] = why; board.rejected = board.rejected + 1; return "rejected", why end
  if sender and e.tag ~= sender then
    -- Not cached: the same record may still arrive honestly from its owner or on request.
    board.rejected = board.rejected + 1
    return "rejected", sender .. " posted a run under " .. e.tag .. "'s name"
  end
  return Ld.Put(board, raw, e), e
end
-- Drops records older than KEEP_WEEKS (and keystone seasons older than the last two).
function Ld.Prune(board, week)
  local function trim(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end if n > 2000 then for k in pairs(t) do t[k] = nil end end end
  trim(board.drop); trim(board.bad)
  for s in pairs(board.disputed or {}) do local w = tonumber(string.match(s, "^r:(%d+):")) if w and w < week - Ld.KEEP_WEEKS then board.disputed[s] = nil end end
  for id, r in pairs(board.recs) do
    local e = r.e
    if (e.kind == "raid" and e.week < week - Ld.KEEP_WEEKS) or (e.kind == "key" and e.season < ns.Game.SeasonOf(week) - 1) then board.recs[id] = nil end
  end
end
-- The ids worth offering to a guildie: everything kept. Sorted, so the digest is the same everywhere.
function Ld.Ids(board)
  local ids = {}
  for id in pairs(board.recs) do ids[#ids + 1] = id end
  table.sort(ids)
  return ids
end
function Ld.Digest(board) local ids = Ld.Ids(board) return Ld.Hash(table.concat(ids, ",")) .. "." .. #ids end

local function entries(board, f)
  local out = {}
  for _, r in pairs(board.recs) do if f(r.e) then out[#out + 1] = r.e end end
  return out
end
-- Ranked board: best score per player for a mode and raid in one week. Ties: fewer wipes, then the earlier finish.
function Ld.Raid(board, week, mode, raid)
  local l = entries(board, function(e) return e.kind == "raid" and e.week == week and e.mode == mode and e.raid == raid end)
  table.sort(l, function(a, b)
    if a.score ~= b.score then return a.score > b.score end
    if a.wipes ~= b.wipes then return a.wipes < b.wipes end
    if a.t ~= b.t then return a.t < b.t end
    return a.id < b.id
  end)
  return l
end
-- Keystone ladder: highest key cleared this season, then fewest rounds.
function Ld.Keys(board, season)
  local l = entries(board, function(e) return e.kind == "key" and e.season == season end)
  table.sort(l, function(a, b)
    if a.level ~= b.level then return a.level > b.level end
    if a.rounds ~= b.rounds then return a.rounds < b.rounds end
    if a.t ~= b.t then return a.t < b.t end
    return a.id < b.id
  end)
  return l
end
-- Hall of fame: each finished week's winners (Heroic and Mythic, each raid) and each finished season's top three keys.
function Ld.Fame(board, week)
  local G = ns.Game
  local out, weeks = {}, {}
  for _, r in pairs(board.recs) do if r.e.kind == "raid" and r.e.week < week then weeks[r.e.week] = true end end
  local wl = {}
  for w in pairs(weeks) do wl[#wl + 1] = w end
  table.sort(wl, function(a, b) return a > b end)
  for _, w in ipairs(wl) do
    for _, mode in ipairs({ "mythic", "heroic" }) do
      for _, raid in ipairs({ "molten", "onyx" }) do
        local top = Ld.Raid(board, w, mode, raid)[1]
        if top then out[#out + 1] = { week = w, what = G.MODES[mode].label .. ", " .. G.RAIDS[raid], who = top.guild, tag = top.tag, score = top.score } end
      end
    end
  end
  local season = G.SeasonOf(week)
  for s = season - 1, season - 2, -1 do
    local l = Ld.Keys(board, s)
    for i = 1, math.min(3, #l) do out[#out + 1] = { season = s, place = i, what = "Keystones", who = l[i].guild, tag = l[i].tag, level = l[i].level } end
  end
  return out
end
-- Hall of shame for one week: most wipes, most benchings, most loot drama (the drama count is the poster's word).
function Ld.Shame(board, week)
  local sums = {}
  for _, e in ipairs(entries(board, function(e) return e.kind == "raid" and e.week == week end)) do
    local s = sums[e.tag] or { guild = e.guild, tag = e.tag, wipes = 0, benched = 0, drama = 0 }
    s.wipes = s.wipes + e.wipes; s.benched = s.benched + e.benched; s.drama = math.max(s.drama, e.drama)
    sums[e.tag] = s
  end
  local out = {}
  for _, k in ipairs({ { "wipes", "Most wipes" }, { "benched", "Most benchings" }, { "drama", "Most loot council drama" } }) do
    local best
    for _, s in pairs(sums) do
      if s[k[1]] > 0 and (not best or s[k[1]] > best[k[1]] or (s[k[1]] == best[k[1]] and s.tag < best.tag)) then best = s end
    end
    if best then out[#out + 1] = { what = k[2], who = best.guild, tag = best.tag, n = best[k[1]] } end
  end
  return out
end

return Ld
