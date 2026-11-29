"""Season bot report (Phase 4 gate checks 1-3): 200 guilds play a 10-week season from level 10 in LuaJIT
(tests/season_bot.lua), 200 by default because 40 swings kill rates by 10 points; writes tools/results-season.txt and fails if a target is missed.
Usage: python3 tools/season_report.py [guilds]"""
import os, sys, time
import lupa.luajit21 as lj
ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), ".."))
ENGINE = ["engine/rng.lua", "engine/data.lua", "engine/sim.lua", "engine/bosses.lua", "engine/validate.lua", "engine/progress.lua", "engine/replay.lua", "engine/game.lua", "engine/ladder.lua"]
n = int(sys.argv[1]) if len(sys.argv) > 1 else 200
L = lj.LuaRuntime()
for f in ENGINE: L.execute(open(os.path.join(ROOT, f)).read())
L.execute(f"SEASON_SEEDS = {{}} for i = 1, {n} do SEASON_SEEDS[i] = 1000 + i * 7919 end SEASON_VERBOSE = true SEASON_TARGETS = true")
t = time.time()
out = L.execute(open(os.path.join(ROOT, "tests/season_bot.lua")).read())
head = f"Season bot: {n} guilds, 10 weeks each from a new level-10 guild ({time.strftime('%Y-%m-%d')}, {time.time() - t:.0f} s)\nFirst guild week by week:\n"
open(os.path.join(ROOT, "tools/results-season.txt"), "w").write(head + out + "\n")
print(head + out)
sys.exit(0 if "targets: all on target" in out and "season: ok" in out else 1)
