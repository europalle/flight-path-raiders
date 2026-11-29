-- /fpr selftest: runs the golden fights and the fuzz run inside the client and compares them with the
-- results every other runtime gives (tests/golden.txt, baked in as ns.GOLDEN by tools/build_addon.py).
local _, ns = ...

-- Lua 5.1 can't yield through pcall, so inside the coroutine errors are caught by coroutine.resume instead.
local function call(protect, fn, ...)
  if protect then return pcall(fn, ...) end
  return true, fn(...)
end
local function run(protect)
  local Print = ns.Core.Print
  local t0 = debugprofilestop()
  local ok, golden = call(protect, ns.SelfTest.golden)
  if not ok then return Print("|cffff6060SELFTEST FAILED|r: the engine raised an error: " .. tostring(golden)) end
  local t1 = debugprofilestop()
  local okf, fuzz = call(protect, ns.SelfTest.fuzz, 2000)
  if not okf then return Print("|cffff6060SELFTEST FAILED|r: the fuzz run raised an error: " .. tostring(fuzz)) end
  local t2 = debugprofilestop()
  local got = "engine " .. ns.ENGINE_VERSION .. "\n" .. golden .. "\n" .. fuzz
  local n = ns.SelfTest.fights or 0
  ns.lastSelfTestOk = got == ns.GOLDEN
  ns.lastSelfTest = ns.lastSelfTestOk and ("Passed, engine " .. ns.ENGINE_VERSION) or "Failed: see chat"
  if got == ns.GOLDEN then
    Print(string.format("|cff60ff60selftest passed|r: engine %d, %d golden fights and the fuzz run match every other runtime. %.1f ms per fight.",
      ns.ENGINE_VERSION, #ns.Fixtures, (t2 - t0) / (#ns.Fixtures + 2000 + 60)))
  else
    Print("|cffff6060SELFTEST FAILED|r: results differ from the other runtimes. First lines:")
    Print("expected: " .. string.sub(ns.GOLDEN, 1, 120))
    Print("got: " .. string.sub(got, 1, 120))
  end
  return got == ns.GOLDEN
end

-- In the client the self-test runs a few dozen fights per frame (about 2,000 in all), so the game never
-- stalls for more than a frame. sync = true runs it in one go (headless tests).
function ns.SelfTestRun(sync)
  if sync then return run(true) end
  if ns.selfTestRunning then return end
  ns.selfTestRunning = true
  ns.lastSelfTest = "Running..."
  ns.Core.Print("selftest running: about 2,000 fights, a few seconds")
  local co = coroutine.create(function()
    ns.SelfTest.yield = coroutine.yield
    local r = run(false)
    ns.SelfTest.yield = nil
    return r
  end)
  local driver = CreateFrame("Frame")
  driver:SetScript("OnUpdate", function(self)
    local ok, err = coroutine.resume(co)
    if not ok then ns.Core.Print("|cffff6060SELFTEST FAILED|r: " .. tostring(err)); ns.lastSelfTest = "Failed: see chat"; ns.lastSelfTestOk = false end
    if not ok or coroutine.status(co) == "dead" then
      self:SetScript("OnUpdate", nil); ns.selfTestRunning = false; ns.SelfTest.yield = nil
      if ns.Board and ns.Board.Render then ns.Board.Render() end
    end
  end)
end

-- /fpr apicheck (beta install): which WoW: Forever APIs the addon leans on are really there, and which sound
-- cues found a sound. One line each, OK or MISSING, so the install checklist can be filled in from chat.
function ns.ApiCheck()
  local P = ns.Core.Print
  local function line(ok, what, detail) P((ok and "|cff60ff60OK|r " or "|cffff6060MISSING|r ") .. what .. (detail and (": " .. detail) or "")) end
  local untilReset = C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset and C_DateAndTime.GetSecondsUntilWeeklyReset()
  line(untilReset ~= nil, "weekly reset timer", untilReset and (math.floor(untilReset / 3600) .. " h to the reset, week key " .. ns.Core.WeekKey()) or "falls back to Tuesdays 15:00 UTC")
  line(GetServerTime ~= nil, "server clock", GetServerTime and ("server " .. date("!%H:%M", GetServerTime()) .. " UTC, PC " .. date("!%H:%M", time()) .. " UTC") or "uses the PC clock")
  line(GetQuestResetTime ~= nil, "daily reset timer", GetQuestResetTime and (math.floor(GetQuestResetTime() / 3600) .. " h to the daily reset") or nil)
  local reg = C_ChatInfo and C_ChatInfo.IsAddonMessagePrefixRegistered and C_ChatInfo.IsAddonMessagePrefixRegistered(ns.Sync.PREFIX)
  line(C_ChatInfo and C_ChatInfo.SendAddonMessage ~= nil, "addon messages", reg and "prefix registered" or "prefix not confirmed")
  line(IsInGuild and IsInGuild(), "in a guild", IsInGuild and IsInGuild() and (GetGuildInfo("player") or "?") or "leaderboard sync needs a guild")
  line(C_Timer and C_Timer.NewTicker ~= nil, "timers (sync sends a few messages a second)")
  local found, missing = 0, {}
  for cue, names in pairs(ns.Audio.CUES) do
    local ok = false
    for _, n in ipairs(names) do if SOUNDKIT and type(SOUNDKIT[n]) == "number" then ok = true end end
    if ok then found = found + 1 else missing[#missing + 1] = cue end
  end
  table.sort(missing)
  line(#missing == 0, "sounds", found .. " cues found" .. (#missing > 0 and (", silent: " .. table.concat(missing, ", ")) or ""))
  local S = ns.Sync.stats
  P("sync so far: " .. S.sent .. " messages sent, " .. S.got .. " records kept, " .. S.rejected .. " turned away" .. (S.lastWhy and (" (last: " .. S.lastWhy .. ")") or ""))
end
