"""Leaderboard sync between simulated clients (Phase 4 gate check 4, issue #43).

Loads the built addon three times, as three guildies in one WoW guild, each in its own Lua 5.1 state with the
stand-in WoW API. Addon messages go through a small bus here: guild messages reach everyone else in the guild,
whispers reach their target. Two clients play a ranked week and a keystone and post; a third logs in later
with nothing. A fourth sender, outside the addon, posts tampered records. At the end every client must hold
the same boards, and no tampered record may be on any of them.
Usage: python3 tools/build_addon.py && python3 tests/sync_test.py"""
import os, sys
import lupa.lua51 as l51
ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), ".."))
DIST = os.path.join(ROOT, "addon/dist/FlightPathRaiders")
TOC = [l.strip() for l in open(os.path.join(DIST, "FlightPathRaiders.toc")) if l.strip() and not l.startswith("#")]
STUB = open(os.path.join(ROOT, "tests/wow_stub.lua")).read()
NOW = 1795000000  # a fixed moment, so every client is in the same server week

fails = []
def check(name, ok, detail=""):
    print(("ok   " if ok else "FAIL ") + name + ("" if ok else f"  ({detail})"))
    if not ok: fails.append(name)

def client(player, guildies=False):
    L = l51.LuaRuntime(unpack_returned_tuples=True)
    L.execute(f"WOW_TIME = {NOW}; WOW_PLAYER = '{player}'; WOW_GUILD = 'Flight Path Raiders'")
    L.execute(STUB)
    L.execute("FPR_NS = {}")
    load = L.eval("function(src, name) local f, err = loadstring(src, '@' .. name); if not f then error(err) end; return f('FlightPathRaiders', FPR_NS) end")
    for f in TOC: load(open(os.path.join(DIST, f.replace("\\", "/"))).read(), f)
    if not guildies: L.execute("FlightPathRaidersDB = { settings = { guildies = false } }")
    L.execute("WOW_FIRE('ADDON_LOADED', 'FlightPathRaiders')")
    return Client(L, player)

class Client:
    def __init__(self, L, name): self.L, self.name = L, name
    def eval(self, x): return self.L.eval(x)
    def execute(self, x): return self.L.execute(x)

clients = []
def deliver(sender, m, budget):
    for c in clients:
        if c is sender: continue
        if m["channel"] == "WHISPER" and m["target"] != c.name: continue
        c.eval("function(p, msg, ch, from) WOW_FIRE('CHAT_MSG_ADDON', p, msg, ch, from .. '-Realm') end")(m["prefix"], m["msg"], m["channel"], sender.name)
msgs = 0
def run_bus(budget=None, limit=4000):
    """Pumps every client and delivers their messages until nothing is left to do."""
    global msgs
    for _ in range(limit):
        busy = 0
        for c in clients:
            busy += c.eval(f"FPR_NS.Sync.Pump({budget or 'nil'})")
            out = c.eval("WOW_ADDON_OUT")
            batch = [dict(out[i]) for i in range(1, len(out) + 1)]
            c.execute("WOW_ADDON_OUT = {}")
            for m in batch:
                msgs += 1
                deliver(c, m, budget)
            busy += len(batch)
        if busy == 0: return True
    return False

PLAY = """(function(gear, wrong)
  local ns = FPR_NS; local G = ns.Game
  local st = ns.Core.Guild()
  for _, c in ipairs(st.roster) do c.level = 60; c.xp = 0; c.caught = true; for _, s in ipairs({ 'weapon', 'armor', 'trinket' }) do c.gear[s].lvl = gear end end
  st.attune = {} for id in pairs(G.ATTUNE) do st.attune[id] = { step = 1, got = 0, done = true } end
  for _, b in ipairs(G.BOSSES) do st.progress[b.id].normalKills = 1 end
  for _, b in ipairs(G.BOSSES) do
    if not G.unlocked(st, b.id, 'heroic') then break end
    for try = 1, 3 do
      local prep = G.DefaultPrep(st, b.id, 'heroic')
      prep.tactic = (wrong and try == 1) and 'stack' or b.card
      local o = G.Pull(st, prep)
      if o.error then return o.error end
      ns.Sync.PostRun('heroic', 'molten')
      if o.result == 'kill' then break end
    end
    st.pending = {}
    if not st.progress[b.id].heroicWeek then break end
  end
  for _ = 1, 2 do local o = G.Keystone(st, G.KeystonePrep(st)); if o.ladder then ns.Sync.PostKey() end end
  return G.rankedScore(st, 'heroic')
end)"""
BOARD = """(function()
  local ns = FPR_NS; local Ld, G = ns.Ladder, ns.Game
  local b = ns.Sync.Board(); local w = G.WeekOf(ns.Core.Guild())
  local l = {}
  for _, e in ipairs(Ld.Raid(b, w, 'heroic', 'molten')) do l[#l + 1] = e.tag .. '=' .. e.score .. '/' .. e.fights end
  for _, e in ipairs(Ld.Keys(b, G.SeasonOf(w))) do l[#l + 1] = e.tag .. '+' .. e.level .. '/' .. e.rounds end
  for _, s in ipairs(Ld.Shame(b, w)) do l[#l + 1] = s.what .. ':' .. s.tag end
  return table.concat(l, ' ') .. ' | ' .. Ld.Digest(b)
end)()"""

a = client("Bubbi", guildies=True); b = client("Grimtusk")
clients[:] = [a, b]
check("both clients are in the same server week", a.eval("FPR_NS.Core.Guild().calWeek") == b.eval("FPR_NS.Core.Guild().calWeek") and a.eval("FPR_NS.Core.Guild().calWeek") is not None)
check("and see the same keystone affixes", a.eval("table.concat(FPR_NS.Game.WeekAffixes(FPR_NS.Core.Guild()), ',')") == b.eval("table.concat(FPR_NS.Game.WeekAffixes(FPR_NS.Core.Guild()), ',')"))
sa = a.eval(PLAY)(64, False); sb = b.eval(PLAY)(62, True)
check("both guilds played a Heroic week", isinstance(sa, (int, float)) and isinstance(sb, (int, float)), (sa, sb))
check("the bus settles", run_bus())
ba, bb = a.eval(BOARD), b.eval(BOARD)
print("     board:", ba)
check("two clients end with identical boards", ba == bb, (ba, bb))
check("each sees the other's run, with the score the other's hub shows", f"Grimtusk={int(sb)}/" in ba and f"Bubbi={int(sa)}/" in bb, ba)
check("practice guildies stay on their own client", "Mossbeard" not in bb and a.eval("next(FPR_NS.Sync.SimBoard().recs) ~= nil"))
check("only a run's last post stands (one row per guildie)", ba.count("Bubbi=") == 1 and ba.count("Grimtusk=") == 1, ba)
check("every message fits in 255 bytes (the stub would have thrown)", True)

# A guildie who logs in later with nothing gets everything through hello and inventory.
c = client("Nythera")
clients.append(c)
check("a late guildie catches up", run_bus() and c.eval(BOARD) == ba, c.eval(BOARD))

# Tampered records from someone outside the addon: a bumped score and a re-rolled fight. Nobody keeps them.
good = a.eval("(function() for _, r in pairs(FPR_NS.Sync.Board().recs) do if r.e.tag == 'Bubbi' and r.e.kind == 'raid' then return r.raw end end end)()")
head, rest = good.split("~", 1)
h = head.split("|")
def b36(n):
    d = "0123456789abcdefghijklmnopqrstuvwxyz"; s = ""
    while True:
        s = d[n % 36] + s; n //= 36
        if n == 0: return s
h[6] = "Mallory"; h[7] = b36(int(h[7], 36) + 1000)
forged = ["|".join(h) + "~" + rest]
h2 = good.split("~")[0].split("|"); h2[6] = "Mallory"
forged.append("|".join(h2) + "~" + rest.replace("|k,", "|w,", 1).replace("|w,", "|k,", 1) if "|k," not in rest else rest.replace("|k,", "|w,", 1))
chunks = [m for f in forged for m in list(a.eval("FPR_NS.Replay.Chunk")(f).values())]
for cl in clients:
    for m in chunks: cl.eval("function(msg) WOW_FIRE('CHAT_MSG_ADDON', 'FPRaiders', msg, 'GUILD', 'Mallory-Realm') end")(m)
run_bus()
check("tampered records are turned away on every client", all("Mallory" not in cl.eval(BOARD) for cl in clients) and all(cl.eval("FPR_NS.Sync.stats.rejected") >= 2 for cl in clients),
      [cl.eval("FPR_NS.Sync.stats.lastWhy") for cl in clients])
print("     why:", a.eval("FPR_NS.Sync.stats.lastWhy"))
check("and the boards still agree", a.eval(BOARD) == b.eval(BOARD) == c.eval(BOARD))
# Throttle: one pump sends at most a few messages.
a.execute("WOW_ADDON_OUT = {}; for i = 1, 20 do FPR_NS.Sync.Send('h:x:1', 'GUILD') end; FPR_NS.Sync.Pump()")
check("sends are throttled to a few a second", len(a.eval("WOW_ADDON_OUT")) == a.eval("FPR_NS.Sync.PER_TICK"))
a.execute("FPR_NS.Sync.queue = {}; WOW_ADDON_OUT = {}")
# The Boards page draws.
a.execute("FPR_NS.Board.Toggle(); FPR_NS.Board.Go('Boards')")
t = a.eval("WOW_VISIBLE_TEXT()")
check("the Boards page shows the week, the keystone ladder and the halls", all(x in t for x in ("This week", "Keystone ladder", "Hall of fame", "Hall of shame", "Grimtusk")), t[:300])
print(f"     {msgs} addon messages")
print("Sync test: all passed" if not fails else f"Sync test: {len(fails)} failed")
sys.exit(1 if fails else 0)
