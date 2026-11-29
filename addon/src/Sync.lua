-- Flight Path Raiders: leaderboard sync over addon messages (design doc 11, Phase 4 issue #43).
--
-- Every ranked run (and the season's best keystone) is posted to the guild channel as a run record
-- (engine/ladder.lua). Each client checks every record it gets by replaying it against that week's seed, and
-- keeps only the ones that check out. Boards are worked out from the kept records, so two clients that hold
-- the same records show the same boards.
--
-- Messages (prefix FPRaiders; at most 250 bytes each, sent a few a second):
--   h:<digest>:<0|1>   hello: what I hold (a hash of my record ids). 0 = first hello, 1 = a reply.
--   i:<id>,<id>,...    inventory: the ids I hold (whispered to someone whose digest differs from mine).
--   q:<id>             please send me this record (whispered).
--   FPRc:...           a record in chunks (engine/replay.lua's chunk format), to the guild or whispered.
-- On login a client says hello; whoever holds something different replies with their own hello and both
-- swap inventories, then ask for what they miss. New records go to the whole guild once.
--
-- Practice guildies (simulated, until beta): four made-up guilds play the same week with the real engine and
-- their records go through the same checks. They stay on this client and are never sent to the guild.
local _, ns = ...
local S = {}
ns.Sync = S
S.PREFIX = "FPRaiders"  -- our own prefix, so another addon's "FPR" messages never reach us
S.PER_TICK = 4
S.queue, S.jobs, S.asm, S.asked, S.served = {}, {}, {}, {}, {}
S.stats = { sent = 0, got = 0, rejected = 0, lastWhy = nil }
S.SIM = {
  { guild = "Soft Enrage", tag = "Mossbeard", gear = 62, sense = 85, key = 4 },
  { guild = "Bench Pressers", tag = "Quillfeather", gear = 64, sense = 70, key = 6 },
  { guild = "Ready Check Failed", tag = "Tinkerbolt", gear = 60, sense = 55, key = 3 },
  { guild = "Loot Council Survivors", tag = "Ashvale", gear = 66, sense = 90, key = 7 },
}
S.SIM_BY = {}
for _, g in ipairs(S.SIM) do S.SIM_BY[g.tag] = g end

local function G() return ns.Game end
local function Ld() return ns.Ladder end
function S.Board() ns.db.board = ns.db.board or Ld().NewBoard(); return ns.db.board end
function S.SimBoard() ns.db.simBoard = ns.db.simBoard or Ld().NewBoard(); return ns.db.simBoard end
-- The boards the player sees: guildies' records and, while practice guildies are on, theirs.
function S.View()
  local v = Ld().NewBoard()
  for id, r in pairs(S.Board().recs) do v.recs[id] = r end
  v.disputed = S.Board().disputed
  if ns.db.settings.guildies ~= false then for id, r in pairs(S.SimBoard().recs) do v.recs[id] = r end end
  return v
end
function S.Me()
  local n = UnitName and UnitName("player")
  return (type(n) == "string" and n ~= "") and n or "You"
end
function S.Who()
  local wow = IsInGuild and IsInGuild() and GetGuildInfo and GetGuildInfo("player")
  return { guild = ns.db.boardName or wow or (S.Me() .. "'s raid team"), tag = S.Me() }
end
-- The name without a realm, so a guildie from a connected realm matches the name in their own records.
local function short(sender)
  return (string.match(sender or "", "^([^%-]+)")) or sender
end
local function canSend(channel) return channel == "WHISPER" or (IsInGuild and IsInGuild()) end

function S.Send(msg, channel, target) S.queue[#S.queue + 1] = { msg, channel or "GUILD", target } end
function S.Job(fn) S.jobs[#S.jobs + 1] = fn end
-- Sends a few queued messages and does one piece of slow work (checking a record, a practice guildie's week).
function S.Pump(budget)
  local n = 0
  while n < (budget or S.PER_TICK) and #S.queue > 0 do
    local m = table.remove(S.queue, 1)
    if canSend(m[2]) and C_ChatInfo and C_ChatInfo.SendAddonMessage then
      C_ChatInfo.SendAddonMessage(S.PREFIX, m[1], m[2], m[3]); S.stats.sent = S.stats.sent + 1
    end
    n = n + 1
  end
  local job = table.remove(S.jobs, 1)
  if job then
    local ok, err = pcall(job)
    if not ok then S.stats.lastWhy = tostring(err) end
    if ns.Board and ns.Board.page == "Boards" and ns.Board.Render then ns.Board.Render() end
  end
  return #S.queue + #S.jobs
end
function S.Busy() return #S.queue + #S.jobs end

local function sendRecord(raw, channel, target)
  for _, chunk in ipairs(ns.Replay.Chunk(raw)) do S.Send(chunk, channel, target) end
end
-- Checks a record from a guildie (as a job, since it replays every fight) and keeps it if it holds.
-- broadcast: the sender posted it to the whole guild, so it must be their own run. A whispered record is one
-- we asked for (passed along by whoever had it).
local function take(raw, sender, broadcast)
  S.Job(function()
    local status, why = Ld().Add(S.Board(), raw, broadcast and sender or nil)
    if status == "rejected" then S.stats.rejected = S.stats.rejected + 1; S.stats.lastWhy = (sender or "?") .. ": " .. tostring(why)
    elseif status == "new" or status == "better" then S.stats.got = S.stats.got + 1 end
  end)
end
S.Take = take

function S.Hello(reply, target)
  S.Send("h:" .. Ld().Digest(S.Board()) .. ":" .. (reply and "1" or "0"), target and "WHISPER" or "GUILD", target)
end
local function inventory(target)
  local ids, line = Ld().Ids(S.Board()), ""
  for _, id in ipairs(ids) do
    if #line + #id + 1 > 230 then S.Send("i:" .. line, "WHISPER", target); line = "" end
    line = (line == "") and id or (line .. "," .. id)
  end
  if line ~= "" then S.Send("i:" .. line, "WHISPER", target) end
end

local onMessage
function S.OnMessage(prefix, msg, channel, sender)
  if prefix ~= S.PREFIX or type(msg) ~= "string" or #msg > 255 then return end
  local ok, err = pcall(onMessage, msg, channel, sender)
  if not ok then S.stats.lastWhy = "A message from " .. tostring(sender) .. " was garbled: " .. tostring(err) end
end
onMessage = function(msg, channel, sender)
  local who = short(sender)
  if who == S.Me() then return end
  local board = S.Board()
  local kind, rest = string.match(msg, "^(%a):(.*)$")
  if string.sub(msg, 1, 5) == "FPRc:" then
    local key = who .. ":" .. (channel == "WHISPER" and "w" or "g")
    S.asm[key] = S.asm[key] or ns.Replay.Assembler()
    local raw = S.asm[key](msg)
    if raw then
      if channel == "WHISPER" then
        if S.asked[Ld().Hash(raw)] then take(raw, who, false) end  -- whispers only for records we asked for
      else take(raw, who, true) end
    end
  elseif kind == "h" then
    local digest, r = string.match(rest, "^([%w%.]+):(%d)$")
    if digest and digest ~= Ld().Digest(board) then
      if r == "0" then S.Hello(true, who) end
      inventory(who)
    end
  elseif kind == "i" then
    for id in string.gmatch(rest, "[%w]+") do
      if not board.recs[id] and not board.bad[id] and not (board.drop and board.drop[id]) and not S.asked[id] then
        S.asked[id] = true; S.Send("q:" .. id, "WHISPER", who)
      end
    end
  elseif kind == "q" then
    local r = board.recs[rest]
    if r and not S.served[who .. ":" .. rest] then S.served[who .. ":" .. rest] = true; sendRecord(r.raw, "WHISPER", who) end
  end
end

-- After a ranked pull or a keystone: post this week's run (or the season's best key) to the guild.
-- The record is made now (cheap); checking it waits for a job. Made now, so a weekly reset between the pull
-- and the job can't lose the week's last fight.
function S.PostRun(mode, raid)
  local raw = Ld().RunRecord(ns.db.guild, mode, raid, S.Who(), ns.Core.Now())
  S.Job(function()
    if not raw then return end
    local status, why = Ld().Add(S.Board(), raw)
    if status == "new" or status == "better" then sendRecord(raw, "GUILD")
    elseif status == "rejected" then S.stats.lastWhy = "Your own run didn't check out: " .. tostring(why) end
  end)
end
function S.PostKey()
  local raw = Ld().KeyRecord(ns.db.guild, S.Who(), ns.Core.Now())
  S.Job(function()
    if not raw then return end
    local status = Ld().Add(S.Board(), raw)
    if status == "new" or status == "better" then sendRecord(raw, "GUILD") end
  end)
end

-- ------------------------------------------------------------------ practice guildies
-- One made-up guild plays this week: Heroic in the Molten Bore (picking the right card about `sense`% of the
-- time) and two keystones. Its records are checked like anyone's and kept on the practice board.
local function simWeek(g, i, week)
  local game = G()
  local st = game.NewGame((game.WeekSeed(week) + i * 7919) % 2147483646 + 1, { level = 60 })
  st.calWeek = week
  for _, c in ipairs(st.roster) do
    for _, s in ipairs({ "weapon", "armor", "trinket" }) do c.gear[s].lvl = g.gear end
    c.skill10 = 300 + g.sense * 4   -- a few weeks of raiding behind them
    for _, b in ipairs(game.BOSSES) do c.fam10[b.id] = g.sense end
  end
  for _, b in ipairs(game.BOSSES) do st.progress[b.id].normalKills = 1 end
  local cards = { "spread", "stack", "burn", "playsafe" }
  local roll = (week * 31 + i * 17) % 100
  for bi, b in ipairs(game.BOSSES) do
    if not game.unlocked(st, b.id, "heroic") then break end
    for try = 1, 3 do
      roll = (roll * 37 + bi * 11 + try) % 100
      local prep = game.DefaultPrep(st, b.id, "heroic")
      prep.tactic = (roll < g.sense or try == 3) and b.card or cards[1 + roll % 4]
      prep.cons = { food = true, elixirs = true, flasks = g.gear >= 64 }
      local o = game.Pull(st, prep)
      if o.error or o.result == "kill" then break end
    end
    st.pending = {}
    if not st.progress[b.id].heroicWeek then break end
  end
  local raw = Ld().RunRecord(st, "heroic", "molten", g, 0)
  if raw then local status = Ld().Add(S.SimBoard(), raw) end
  st.keystone = { level = g.key, best = 0, dkpWeek = 0, dungeon = 1 + (week + i) % 3 }
  for _ = 1, 2 do game.Keystone(st, game.KeystonePrep(st)) end
  local key = Ld().KeyRecord(st, g, 0)
  if key then Ld().Add(S.SimBoard(), key) end
end
function S.Guildies(week)
  if ns.db.prunedWeek ~= week then ns.db.prunedWeek = week; Ld().Prune(S.Board(), week); Ld().Prune(S.SimBoard(), week) end
  if ns.db.settings.guildies == false or ns.db.guildiesWeek == week then return end
  ns.db.guildiesWeek = week
  for i, g in ipairs(S.SIM) do S.Job(function() simWeek(g, i, week) end) end
end

-- ------------------------------------------------------------------ start
local ticker
function S.Init()
  if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then C_ChatInfo.RegisterAddonMessagePrefix(S.PREFIX) end
  local f = CreateFrame("Frame")
  f:RegisterEvent("CHAT_MSG_ADDON")
  f:SetScript("OnEvent", function(_, _, prefix, msg, channel, sender) S.OnMessage(prefix, msg, channel, sender) end)
  if C_Timer and C_Timer.NewTicker and not ticker then ticker = C_Timer.NewTicker(1, function() S.Pump() end) end
  local st = ns.Core.Guild()
  local week = G().WeekOf(st)
  Ld().Prune(S.Board(), week); Ld().Prune(S.SimBoard(), week)
  S.Hello(false)
  S.Guildies(week)
end
