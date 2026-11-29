# Status

Last updated: 2026-11-19. Read this first at the start of every session.

## Where we are

**Phase 3, vertical slice: closed (2026-11-19).** Phase 4 (production) starts. The addon plays the Molten Bore end to end (hub, prep, playback, results, loot window, roster, tavern, journal, settings), tested headless on every push. The Director installs it when the game is in production; everything that needs the real client is marked **verify at install** (`qa/test-plan-addon.md`).

| Deliverable | Status |
| --- | --- |
| Game rules | One source in Lua (`engine/game.lua`), used by the addon, the playtest page and the bots |
| Engine | Engine 10; boss mechanics as hooks (`engine/bosses.lua`); replay records (`engine/replay.lua`) |
| Addon | Every slice screen as real frames (`addon/src`), art exported at build (`tools/addon_media.py`), keyboard reach, sound cues. Build: `python3 tools/build_addon.py` into `addon/dist/FlightPathRaiders` |
| Hi-fi | Every slice screen, both themes (`ux/hifi/`, sign-off list in its README); board preview https://claude.ai/artifact/9QSA6W3cuxP2tgejH3FU6P |
| Playtest build | https://claude.ai/artifact/NfN3hjmbfZ7Hvhf7pncJxM (runs the Lua rules) |
| Audio, Legal, Marketing, QA | `audio/cues.md`, `legal/checklist.md`, `marketing/positioning.md` and `marketing/clip-pull.mp4`, `qa/test-plan-addon.md` |
| Phase 3 gate | See below |

## Phase 3 gate (milestone plan)

First gate review (separate agent, 2026-11-19): **fail**, six must-fix items, all fixed. Second review (separate agent, 2026-11-19): all six confirmed fixed; **fail on 6a only**. Its CI item is fixed (the learning gate runs in its own job and can't turn the checks red); its can-wait items are fixed except armour icons by slot (#36, Phase 4).

| Check | Result |
| --- | --- |
| 1. Fun, scored | Survey written (`qa/survey-phase3.md`); the Director fills it in after a full in-game week at install (#34) |
| 2. Same fights everywhere | Pass in Lua 5.1, LuaJIT and Fengari; `/fpr selftest` passes inside the built addon headless and now runs a few dozen fights per frame. In the client: verify at install (#27) |
| 3. Stable and fast | Pass headless: 10 weeks through the addon with no Lua errors; slowest pull under 6 ms; hub redraw under 1 ms. Taint and first open: verify at install |
| 4. Looks like the hi-fi | Pass headless: 204 of 204 fixed labels within 2 units of the hi-fi (`tools/layout_compare.py`); every screen, both themes, at 70% and 120% of a 2560 x 1440 screen, passes contrast (`tools/addon_shot.py`; smallest text 14.4 px at 70%). In-client screenshots: verify at install |
| 5. Keyboard reach | Pass: a whole pull and every tab with the keyboard alone; combat hands every key back; can be turned off |
| 6. Learning path | 6b pass: no recap answer before two wipes on that lesson (QA checks every pull). **6a accepted by the Director** at 61-69% of 100 guilds against 70% (`tools/results-gate6.txt`, decisions.md) |
| 7. Separate-agent gate review | Done twice; second review passes everything except 6a |

## Phase 4 gate (fixed 2026-11-28, issue #37)

The milestone plan's Phase 4 gate, made measurable. Fixed now that the phase has started: new ideas go to beta.

| Check | Measured by | Status |
| --- | --- | --- |
| 1. A 10-week season plays start to finish with every system in use | Season bot (#44) from a level-10 guild: dungeons, quests, DKP store, trash, keystones with affixes, weekly chest, attunements, Normal, Heroic, Mythic, Onyxiety, hall, bank, events, collection. No Lua errors in Lua 5.1, LuaJIT or Fengari; also played through the addon in tests/addon_test.py | Pass (2026-11-28): `tests/season_bot.lua` plays 10 weeks from level 10 with all of these plus respecs, the tavern and verified ranked records; one guild runs in all three runtimes inside tests/check.sh with identical output; 40 guilds in `tools/results-season.txt` |
| 2. The economy earns and spends on Tuning's hour targets | Economy bot (#44): gold an hour in the air within 20% of 625; DKP for a Heroic raider within 20% of 150 a week; the hall (1,030 DKP) in 6-8 weeks | Pass (2026-11-29, re-checked after review): 610 gold an hour in the air, 163 DKP a week once Heroic is open, hall done in week 7.7 (`tools/season_report.py`, 200 guilds). Practice resets (Settings) no longer pay anything until the server's reset, so the week can't be farmed. Economy pass of 2026-11-28: a 30-second expedition run pays 5% of a dungeon; hall 920 DKP without the bank; Normal first kills 8 DKP; keystones up to 70 DKP a week |
| 3. Kill rates stay on target | Bots: Normal first pull about 70%, Heroic with the right card 40-60%, Mythic 15-30% (design doc 4.6) | Pass (2026-11-29, 200 guilds; 40 swung rates by 10 points): Normal first pull with no preparation 65%, Heroic first pull with the right card 56%, Mythic a few weeks in (gear 74) 24%. Mythic at the gear gate (66) is 6%, and the steady bot doesn't reach Mythic Ragnaroast inside 10 weeks |
| 4. Leaderboard sync between two simulated clients | Two addon instances on one simulated guild channel end with identical boards; replay verification accepts honest records and rejects tampered ones (#43) | Pass (2026-11-29): `tests/sync_test.py`, three addon clients, identical boards, tampered records turned away. After review: keystone fights are tied to the week's seed, a run posted to the guild must carry the poster's name, a run passed along under someone else's name disputes that slot instead of replacing it, malformed chunks are dropped (`tests/ladder_test.lua`, 15 tamper cases in 3 runtimes) |
| 5. Every new screen meets the slice's bar | Keyboard reach, contrast at 70% and 120% in both themes, no errors in the addon test | Pass (2026-11-29): the addon test tabs through every button on every tab page, Keystone and Settings; `tools/addon_shot.py` covers 23 screens including every Phase 4 dialog (send out, report, DKP store, chest, bank item, raid night event, dummy) with 0 contrast failures in both themes at 70%, 100% and 120% |
| 6. Design doc has no open questions | Design doc section 13 | Pass (2026-11-19) |
| 7. Separate-agent gate review passes | A reviewer who hasn't seen the work | Pass (2026-11-29) after two rounds. Review 1 failed on one must-fix (practice weeks farmed DKP and chests) and five should-fixes; all fixed. Review 2 confirmed them and found one more must-fix (practice resets let raiders train without limit) plus three should-fixes; the must-fix and two should-fixes are fixed and tested. Left as a known limit: a run record passed along by a guildie can't prove who made it, so a guildie can forge onto someone's run or key; posts to the guild channel are checked by name |

## Where things live

| What | Where |
| --- | --- |
| Task board | [GitHub Issues](https://github.com/europalle/flight-path-raiders/issues), by milestone. Status is a label: `status:next`, `status:in-progress`, `status:review`, `status:blocked`. Closed means done |
| Every decision the Director made | `design/decisions.md` |
| Design document | https://claude.ai/artifact/SALKe92QNhpz1sRA7YA2Dk |
| Browser prototype | https://claude.ai/artifact/YHGsBUgA2y1DGDVTaisGpy (built from `prototype/build.py`) |
| Combat engine and tests | `engine/` (sim, validate, progress), `tests/check.sh` (standard Lua 5.1, LuaJIT and Fengari; CI in `.github/workflows`), `tools/qa.py`, `tools/tune*.py`, results in `tools/results-pass*.txt`, `tools/results-bosses.txt` |
| Technical design | Claude Doc: https://claude.ai/artifact/8fVgrn6YoRb2ATCBdEQSfm |
| Wireframe review page | https://claude.ai/artifact/8b9wnYtUHvZ5BFR1tbkuNa |
| Mid-fi wireframes and Art handoff | `ux/wireframes/mid-fi/`, `ux/art-handoff/` |
| Gemini prompts and to-do sheet | `art/gemini-prompt-pack.md`, `art/gemini-todo.xlsx` |
| Raw Gemini images | `art/source/gemini/` (named by prompt code) |
| Cut-out kit pieces | `art/kit/` (characters, bosses, textures) |

## Recent

- 2026-11-28: Director installed the alpha; /fpr selftest passed in the real client (#27 closed). Keystones (engine 11). "Send them out" dungeon runs with one report and one handout; trait badges on cards and a loot preview of each handout's morale effects; roster fixes from the Director's screenshot.
- 2026-11-19: Phase 4 #40 (part): the day cycle (the addon starts a new day at the daily quest reset), three daily quests a day that complete in normal play, and the DKP store. The weekly 300-gold lump is gone. The Guild Bank and mailbox move to the guild hall (#42), where the design doc puts them.
- 2026-11-19: Phase 4 #39 levelling: new guilds start at level 10; XP, Bench Training, level and gear gates for raids, unlimited dungeons with three party drops, per-character respec prices and the Tome of Respec. Slice tests run a level-60 guild.
- 2026-11-19: Phase 3 closed (gate 6a accepted by the Director); Phase 4 board set up.
- 2026-11-19: Director: no install until production, so finish the slice without it.
- 2026-11-19: Rules in Lua; boss hooks; replay records; every slice screen in hi-fi and in the addon; keyboard reach; sound cues; art in the addon (3-slice buttons, stage, rim light); Legal, Marketing and QA deliverables; Phase 3 gate checks measured.
- 2026-11-18: Phase 3 started: addon skeleton, every trait and morale (engine 10).
- 2026-11-18: Phase 2 gate passed with conditions; art direction, hi-fi hub, milestone plan.
- 2026-11-18: Learning path approved; playtest build published.

## Next

1. Director, at install: follow `qa/test-plan-addon.md` (self-test, taint, screenshots, a week of play, the survey).
2. Director, when convenient: the six Gemini prompts on https://claude.ai/artifact/8uH9F6h2DJ4XQG8jhHWtpx (F3-F6 bosses, F1b Ragnaroast in parts, C3b armour by slot); Legal's two open decisions.
3. Phase 4 (production), milestone "Phase 4: Production (alpha)". Build order: plan and fixed gate (#37), design-doc open questions (#38), levelling and bench training (#39), economy (#40), activities (#41), guild layer (#42), ranked and sync (#43), season and economy bots (#44), with narrative, audio and art alongside (#45, #36, #9).

## Working rules

- Solo development: all guild interaction is simulated in tests.
- Commits end with the attribution lines; decisions go in `design/decisions.md`.
- No em dashes in anything drafted.

## Beta polish (2026-11-29)

The Phase 4 gate passed; the team asked for a polish round before calling it beta (Director: "Beta should be close to a finished product").

| Step | Status |
| --- | --- |
| Expedition feel: batch chest, live run ticker | Done, 0.9.3-alpha (season bot still on target: 591 gold an hour) |
| Living bosses and props on the stage, Onyxiety's Lair backdrop | Done, 0.9.4-alpha |
| Keystone, hall and leaderboard animations | Done, 0.9.4-alpha |
| Officer's notes for new guilds | Done, 0.9.4-alpha |
| Gold sinks: enchants, sweeten the deal, guild party, Trophy Hall plaques | Done, 0.9.7-alpha (season-end gold median about 1,100, was about 30,000; every other target held) |
| Legal: what has to be cleared before a public listing | Done, `legal/checklist.md` section 6 (nothing blocks a private beta) |
| In-client check: install checklist and `/fpr apicheck` | Waiting on the Director: [beta install checklist](https://claude.ai/artifact/BKYasTc746n6uLhYt2jqbo) |
| Beta gate: a real in-game week and the survey (questions 1-3 at 4 or 5) | Waiting on the Director |

Art: every raid boss is painted and moves in parts (Ragnaroast from puppet art, the other five cut from their paintings by `art/tools/cutout_rigs.py`).
