-- Flight Path Raiders: addon core. Namespace, saved data, slash commands.
local ADDON, ns = ...
ns.ADDON = ADDON
local Core = {}
ns.Core = Core

local SAVE_VERSION = 2
local DEFAULTS = {
  version = SAVE_VERSION,
  settings = { scale = 1.0, theme = "auto", point = nil, playback = "animated", speed = 1, sound = true, keys = true, motion = "full", guildies = true, tips = true },
  guild = nil,          -- the game state (engine/game.lua), created on first open; one guild per account (design doc)
}

local function copyDefaults(src, dst)
  for k, v in pairs(src) do
    if type(v) == "table" then
      if type(dst[k]) ~= "table" then dst[k] = {} end
      copyDefaults(v, dst[k])
    elseif dst[k] == nil then
      dst[k] = v
    end
  end
end

function Core.Print(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cffe0a040Flight Path Raiders:|r " .. tostring(msg))
end

-- Save data migrations: each step upgrades one version. Nothing is ever deleted silently.
local MIGRATIONS = {
  [1] = function(db) end,  -- 1 to 2: adds the guild (created on first open) and the playback speed (a default)
}

-- The guild, created the first time anyone asks for it. A guild from an older rules version is kept as-is;
-- engine/game.lua bumps st.v when a migration is needed.
-- The daily reset (quests, tavern): the day number at the server's daily quest reset. Verify at install that
-- GetQuestResetTime matches WoW: Forever's reset.
-- The server's clock (GetServerTime), so moving the PC's clock changes nothing; time() only where it's missing.
function Core.Now()
  if GetServerTime then return GetServerTime() end
  return (time and time()) or 0
end
local function dayKey()
  local untilReset = (GetQuestResetTime and GetQuestResetTime()) or 0
  return math.floor(math.floor((Core.Now() + untilReset) / 3600 + 0.5) / 24)
end
local WEEK_FALLBACK = 486000  -- no API: Tuesdays 15:00 UTC (1970-01-06 15:00 was a Tuesday)
-- The weekly reset: the server's next weekly reset, in hours and then weeks since 1970, so it stays the same
-- number all week and every client on the realm agrees on it (the ranked seeds and affixes hang on it).
function Core.WeekKey()
  local now = Core.Now()
  local untilReset = C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset and C_DateAndTime.GetSecondsUntilWeeklyReset()
  if not untilReset then untilReset = 604800 - ((now - WEEK_FALLBACK) % 604800) end
  return math.floor(math.floor((now + untilReset) / 3600 + 0.5) / 168)
end
function Core.UntilReset()
  local now = Core.Now()
  local s = C_DateAndTime and C_DateAndTime.GetSecondsUntilWeeklyReset and C_DateAndTime.GetSecondsUntilWeeklyReset()
  return s or (604800 - ((now - WEEK_FALLBACK) % 604800))
end
function Core.Guild()
  if not ns.db.guild then
    ns.db.guild = ns.Game.NewGame(((time and time()) or 1) % 2147483646 + 1)
    ns.db.dayKey = dayKey()
  end
  ns.Game.Upgrade(ns.db.guild)
  -- The server's weekly reset ends the guild's week (once, however many weeks went by).
  local st = ns.db.guild
  local wk = Core.WeekKey()
  if st.calWeek ~= wk then
    if st.calWeek then ns.Game.EndWeek(st) end
    st.calWeek = wk
    if ns.Sync and ns.db.settings then ns.Sync.Guildies(wk) end
  end
  local k = dayKey()
  if ns.db.dayKey ~= k then
    if ns.db.dayKey then ns.Game.NewDay(ns.db.guild) end
    ns.db.dayKey = k
  end
  return ns.db.guild
end

local function loadSave()
  FlightPathRaidersDB = FlightPathRaidersDB or {}
  local db = FlightPathRaidersDB
  local v = db.version or SAVE_VERSION
  while v < SAVE_VERSION do
    local step = MIGRATIONS[v]
    if step then step(db) end
    v = v + 1
  end
  copyDefaults(DEFAULTS, db)
  db.version = SAVE_VERSION
  ns.db = db
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(_, event, name)
  if event == "ADDON_LOADED" and name == ADDON then
    loadSave()
    if ns.Sync then ns.Sync.Init() end
    events:UnregisterEvent("ADDON_LOADED")
  end
end)

local function help()
  Core.Print("/fpr opens the board. /fpr selftest checks the combat engine. /fpr apicheck lists the game features the addon uses. /fpr scale 70-120 sets the size. /fpr theme light|dark|auto. /fpr reset puts the board back in the middle. /fpr name sets the name your runs post under.")
end

SLASH_FLIGHTPATHRAIDERS1 = "/fpr"
SLASH_FLIGHTPATHRAIDERS2 = "/flightpathraiders"
SlashCmdList.FLIGHTPATHRAIDERS = function(msg)
  local cmd, arg = strsplit(" ", strlower(strtrim(msg or "")), 2)
  if cmd == "" or cmd == nil then
    ns.Board.Toggle()
  elseif cmd == "selftest" then
    ns.SelfTestRun()
  elseif cmd == "apicheck" then
    ns.ApiCheck()
  elseif cmd == "scale" then
    local n = tonumber(arg)
    if not n or n < 70 or n > 120 then return Core.Print("Scale is 70 to 120 (percent).") end
    ns.db.settings.scale = n / 100
    ns.Board.ApplyScale()
  elseif cmd == "theme" then
    if arg ~= "light" and arg ~= "dark" and arg ~= "auto" then return Core.Print("Theme is light, dark or auto.") end
    ns.db.settings.theme = arg
    ns.Board.ApplyTheme()
  elseif cmd == "endweek" then
    -- Practice only (same as Settings, Guild data): Normal lockouts reset, nothing pays until the server's reset.
    Core.Print(ns.Game.PracticeReset(Core.Guild())); if ns.Board.Render then ns.Board.Render() end
  elseif cmd == "name" then
    local raw = strtrim(string.sub(strtrim(msg or ""), 5))
    if raw == "" then return Core.Print("Board name: " .. ns.Sync.Who().guild .. ". /fpr name <text> changes it (24 letters).") end
    ns.db.boardName = string.sub(raw, 1, 24)
    Core.Print("Your runs post as " .. ns.db.boardName .. ".")
  elseif cmd == "reset" then
    ns.db.settings.point = nil
    ns.Board.ApplyPosition()
  else
    help()
  end
end
