-- Ranked run records and boards (engine/ladder.lua). Every runtime must print the same lines, and none may say FAIL.
-- Three guilds play a Heroic week and a keystone; their records verify, tampered copies don't, and two boards fed
-- the same records in different orders agree.
local ns = FPR_ENGINE
local G, Ld, R = ns.Game, ns.Ladder, ns.Replay
local out, fails = {}, 0
local function check(name, ok, why)
  out[#out + 1] = (ok and "ok   " or "FAIL ") .. name .. ((ok or not why) and "" or ("  (" .. tostring(why) .. ")"))
  if not ok then fails = fails + 1 end
end

-- A guild ready for Heroic: level 60 (attuned), gear around 62, Ragnaroast down on Normal.
local function guild(seed, gear, week)
  local st = G.NewGame(seed, { level = 60 })
  st.calWeek = week
  for _, c in ipairs(st.roster) do for _, s in ipairs({ "weapon", "armor", "trinket" }) do c.gear[s].lvl = gear end end
  for _, b in ipairs(G.BOSSES) do st.progress[b.id].normalKills = 1 end
  return st
end
local function heroicWeek(st, wrongFirst)
  for _, b in ipairs(G.BOSSES) do
    if not G.unlocked(st, b.id, "heroic") then break end
    for try = 1, 3 do
      local prep = G.DefaultPrep(st, b.id, "heroic")
      prep.tactic = (wrongFirst and try == 1) and "stack" or b.card
      prep.cons = { food = true, elixirs = true, flasks = true }
      local o = G.Pull(st, prep)
      if o.error or o.result == "kill" then break end
    end
    while #st.pending > 0 do G.AssignPending(st, 1, "sell") end
    if not st.progress[b.id].heroicWeek then break end
  end
end

local WEEK = 2915
local guilds = {}
for i = 1, 3 do
  local st = guild(7000 + i * 131, 60 + i * 2, WEEK)
  heroicWeek(st, i == 2)
  for _ = 1, 2 do G.Keystone(st, G.KeystonePrep(st)) end
  guilds[i] = st
end

-- 1. Records verify, and the verifier's score is the guild's own.
local recs = {}
for i, st in ipairs(guilds) do
  local raw = Ld.RunRecord(st, "heroic", "molten", { guild = "Guild " .. i, tag = "Raider" .. i }, 1000 + i)
  local e, why = Ld.Verify(raw)
  check("guild " .. i .. ": its Heroic run verifies", e ~= nil, why)
  check("guild " .. i .. ": the verified score is the hub's score", e and e.score == G.heroicScore(st), e and (e.score .. " vs " .. G.heroicScore(st)))
  recs[#recs + 1] = raw
  local key = Ld.KeyRecord(st, { guild = "Guild " .. i, tag = "Raider" .. i }, 2000 + i)
  if key then
    local ke, kwhy = Ld.Verify(key)
    check("guild " .. i .. ": its best keystone verifies", ke ~= nil, kwhy)
    recs[#recs + 1] = key
  end
  out[#out + 1] = string.format("guild %d score %d kills %d wipes %d benched %d", i, e and e.score or -1, e and e.kills or -1, e and e.wipes or -1, e and e.benched or -1)
end

-- 2. Tampering: every one of these must be rejected.
local raw = recs[1]
local head, rest = string.match(raw, "^([^~]*)~(.*)$")
local h = {}
for p in string.gmatch(head .. "|", "([^|]*)|") do h[#h + 1] = p end
local function withHead(i, v) local t = {} for k = 1, #h do t[k] = h[k] end t[i] = v return table.concat(t, "|") .. "~" .. rest end
local first = string.match(rest, "^([^~]*)")
local function b36(n) local d, s = "0123456789abcdefghijklmnopqrstuvwxyz", "" repeat s = string.sub(d, n % 36 + 1, n % 36 + 1) .. s; n = math.floor(n / 36) until n == 0 return s end
local dec = R.Decode(first)
local function refight(change)  -- a first fight re-made honestly (it matches its own checksum) but with one thing changed
  local input = R.Decode(first).input
  change(input)
  local c = {} for k, v in pairs(input) do c[k] = v end
  local r = ns.Simulate(c)
  return head .. "~" .. R.Encode(input, r) .. string.sub(rest, #first + 1)
end
local tampered = {
  { "a higher score", withHead(8, b36(tonumber(h[8], 36) + 500)) },
  { "another week", withHead(3, b36(WEEK + 1)) },
  { "Normal called Heroic", withHead(4, "normal") },
  { "a fight with its checksum changed", head .. "~" .. string.gsub(first, ",(%w+)$", function(c) return "," .. b36((tonumber(c, 36) + 1) % 2000000000) end) .. string.sub(rest, #first + 1) },
  { "a fight re-rolled on another seed", refight(function(i) i.seed = i.seed + 1 end) },
  { "gear above the band", refight(function(i) for _, c in ipairs(i.raid) do c.gl = 75 end end) },
  { "skill past the limit", refight(function(i) i.raid[1].skill = 150 end) },
  { "a War Room card on Heroic", refight(function(i) i.tactic2 = (i.tactic == "burn") and "spread" or "burn" end) },
  { "a fight dropped from the middle", (function()
      local parts = {} for p in string.gmatch(raw .. "~", "([^~]*)~") do parts[#parts + 1] = p end
      if #parts < 3 then return raw .. "x" end
      table.remove(parts, 2); return table.concat(parts, "~") end)() },
  { "garbage", "FPRR1|zz|~nope" },
  { "another engine", withHead(2, b36(ns.ENGINE_VERSION + 1)) },
}
for _, t in ipairs(tampered) do
  local e, why = Ld.Verify(t[2])
  check("rejects " .. t[1], e == nil, "accepted")
  out[#out + 1] = "     " .. tostring(why)
end
local kraw
for _, r in ipairs(recs) do if string.sub(r, 1, 5) == "FPRK1" then kraw = r break end end
if kraw then
  local kh, krest = string.match(kraw, "^([^~]*)~(.*)$")
  local kp = {} for p in string.gmatch(kh .. "|", "([^|]*)|") do kp[#kp + 1] = p end
  kp[6] = b36(tonumber(kp[6], 36) + 3)
  check("rejects a keystone claiming a higher key", Ld.Verify(table.concat(kp, "|") .. "~" .. krest) == nil)
  -- A keystone fight re-rolled on another seed (honest in itself, matching its own checksum) for a faster time.
  local kfirst = string.match(krest, "^([^~]*)")
  local kin = R.Decode(kfirst).input
  kin.seed = kin.seed + 1
  local kc = {} for k2, v in pairs(kin) do kc[k2] = v end
  local kr = ns.Simulate(kc)
  local krest2 = R.Encode(kin, kr) .. string.sub(krest, #kfirst + 1)
  local kp2 = {} for p in string.gmatch(kh .. "|", "([^|]*)|") do kp2[#kp2 + 1] = p end
  kp2[9] = b36(tonumber(kp2[9], 36) - R.Decode(kfirst).result.rounds + kr.rounds)
  local _, kwhy = Ld.Verify(table.concat(kp2, "|") .. "~" .. krest2)
  check("rejects a keystone fight re-rolled on another seed", Ld.Verify(table.concat(kp2, "|") .. "~" .. krest2) == nil)
  out[#out + 1] = "     " .. tostring(kwhy)
end

-- 3. Boards: the same records in any order give the same boards; repeats and a partial run change nothing.
local function boardText(b)
  local l = {}
  for _, e in ipairs(Ld.Raid(b, WEEK, "heroic", "molten")) do l[#l + 1] = e.tag .. "=" .. e.score end
  for _, e in ipairs(Ld.Keys(b, G.SeasonOf(WEEK))) do l[#l + 1] = e.tag .. "+" .. e.level .. "/" .. e.rounds end
  for _, s in ipairs(Ld.Shame(b, WEEK)) do l[#l + 1] = s.what .. ":" .. s.tag .. "=" .. s.n end
  for _, f in ipairs(Ld.Fame(b, WEEK + 1)) do l[#l + 1] = "fame:" .. f.what .. ":" .. f.tag end
  return table.concat(l, " ")
end
local a, b = Ld.NewBoard(), Ld.NewBoard()
for i = 1, #recs do Ld.Add(a, recs[i]) end
for i = #recs, 1, -1 do Ld.Add(b, recs[i]); Ld.Add(b, recs[i]) end
for _, t in ipairs(tampered) do Ld.Add(a, t[2]) end
check("two boards fed the same records in other orders agree", boardText(a) == boardText(b))
check("their digests agree", Ld.Digest(a) == Ld.Digest(b))
check("tampered records are counted and kept out", a.rejected == #tampered and #Ld.Raid(a, WEEK, "heroic", "molten") == 3)
-- A record of the same run with fewer fights (posted mid-run) never replaces the full one.
local st2 = guilds[2]
local fights = G.RankedLog(st2).heroic.molten
local partial = Ld.RunRecord({ ranked = { week = WEEK, heroic = { molten = { fights[1] } }, mythic = {} }, calWeek = WEEK, week = 1 }, "heroic", "molten", { guild = "Guild 2", tag = "Raider2" }, 999)
local before = boardText(a)
check("a partial run verifies on its own", Ld.Verify(partial) ~= nil)
Ld.Add(a, partial)
check("but doesn't replace the full run", boardText(a) == before)
-- Someone posts a valid run of their own guild under Raider1's name: their own post is refused by name, and a
-- copy passed along makes Raider1's slot disputed (neither shows) instead of replacing the real run.
local other = guild(9001, 66, WEEK)
heroicWeek(other, false)
local fake = Ld.RunRecord(other, "heroic", "molten", { guild = "Guild 1", tag = "Raider1" }, 5)
local st1 = Ld.Add(Ld.NewBoard(), fake, "Mallory")
check("a run posted by Mallory under Raider1's name is refused", st1 == "rejected")
local nb = Ld.NewBoard()
Ld.Add(nb, recs[1], "Mallory")
check("a refusal by name isn't remembered: the owner's own post still lands", Ld.Add(nb, recs[1], "Raider1") == "new")
local c1, c2 = Ld.NewBoard(), Ld.NewBoard()
for i = 1, #recs do Ld.Add(c1, recs[i]) end
Ld.Add(c1, fake)
Ld.Add(c2, fake); for i = #recs, 1, -1 do Ld.Add(c2, recs[i]) end
local function has(b, tag) for _, e in ipairs(Ld.Raid(b, WEEK, "heroic", "molten")) do if e.tag == tag then return true end end return false end
check("a run passed along under someone else's name disputes the slot, whatever the order", not has(c1, "Raider1") and not has(c2, "Raider1")
  and Ld.Disputed(c1, WEEK, "heroic", "molten")[1] == "Raider1" and Ld.Digest(c1) == Ld.Digest(c2))
-- Chunks: malformed parts are dropped, never an error.
local asm = R.Assembler()
local okA = pcall(function() asm("FPRc:abc:5:2:x"); asm("FPRc:abc:6:2:y"); asm("FPRc:abc:0:0:z"); asm("FPRc:zz:1:zzzz:q"); asm("FPRc:abc:1:2:") end)
check("malformed chunks are dropped quietly", okA)
out[#out + 1] = "board: " .. boardText(a)
out[#out + 1] = "digest: " .. Ld.Digest(a)
out[#out + 1] = fails == 0 and "ladder: all passed" or ("ladder: " .. fails .. " FAILED")
return table.concat(out, "\n")
