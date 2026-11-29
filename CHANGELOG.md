# Changelog

Each build the Director installs gets a version here, newest first.

## 0.9.7-alpha (2026-11-29), gold sinks

- Late-game gold has uses now (the season bot used to finish week 10 with about 30,000 gold and nothing to buy):
  - **Enchants** (Roster, next to each piece of gear): +1 gear level on that piece for 5 gold per item level. A new piece in that slot comes without it, and loot suggestions now compare against the enchanted level.
  - **Sweeten the deal** (Tavern): a recruit on offer rolls new traits, once each, for a third of their hiring price (at least 100 gold).
  - **Guild party** (Guild tab): once a week, 400 gold, everyone +10 morale.
  - **Trophy Hall plaques** (Guild tab, after building the Trophy Hall): a plaque for each boss and mode you've killed, 400, 900 or 2,000 gold. Only for show; six earn the title "the Decorated".
- With them, a steady player ends the season with about 1,100 gold instead of 30,000, and the kill rates, DKP and hall timing stay on target.
- The Tavern shows the real roster limit (Barracks raise it).
- The addon folder now includes the licence (GPL-3.0).

## 0.9.6-alpha (2026-11-29)

- Broodmother Onyxiety is painted now (the Director's new art), cut into parts like the others: her head twitches, she squeezes her stress ball, fidgets with the other claw, and flaps her wing (hard, when she's in the air). Her whelps are tiny copies of her.

## 0.9.5-alpha (2026-11-29), painted bosses that move

- Magmadad, Baron Get-Down, Lucifrown and Majordomo Exhaustus are now cut into parts from their painted pictures and move on the stage like Ragnaroast: Magmadad sips his coffee and waves his spatula when the pups get back up, Baron grooves and points to the beat, Lucifrown's storm cloud drifts and his head shakes when he curses, Majordomo droops, flutters his clipboard and sips from his Best Boss mug.

## 0.9.4-alpha (2026-11-29), beta polish 2

- The bosses come alive in playback: they breathe, lunge on their big hits and glow red before one lands. Magmadad's pups bound in, Majordomo's interns charge the raid while he waits at the back, Baron's bomb hangs over whoever is marked and then goes off, Lucifrown's staff flares when he curses or frowns, and Onyxiety lifts into the air with her shadow under her, whelps at her feet.
- Onyxiety's Lair has its own backdrop: the cave at dusk.
- Keystone results: each boss portrait shakes while the party fights it, then the result stamps down.
- A building that goes up in the Guild tab glows with a "Built!" stamp. Leaderboard rows slide in when the page opens.
- /fpr apicheck: lists the game features the addon relies on (reset timers, server clock, addon messages, sounds) as OK or MISSING, for the beta install checklist.
- Officer's notes: a new guild gets one suggested next step on the hub (send a party out, hire, the attunement, the first pull, a keystone, the hall, Heroic). Click it to go there. Turn them off in Settings, Accessibility.

## 0.9.3-alpha (2026-11-29), beta polish 1

- Dungeon runs feel better: every batch of 10 ends with a guaranteed rare drop, made for whoever in the party has the weakest piece (5 runs: a 50% chance, 1 run: 10%). It replaces the small chance of a drop on each run. Runs pay a little more gold (6% of a dungeon, was 5%).
- While the party is away, the hub counts the runs ("Run 4/10") and flashes each dungeon's last boss going down. Hover for the runs cleared so far.

## 0.9.2-alpha (2026-11-29)

- "End the week" is now "Practice reset" (Settings, Guild data): the Normal lockouts reset, but kills pay nothing and Heroic and Mythic wait until the server's weekly reset. /fpr endweek does the same.
- Leaderboards are harder to cheat: keystone fights are tied to the week, a run posted to the guild must be your own, and a run posted under someone else's name marks that name "disputed" instead of replacing their run.
- Timers (expeditions, daily quests, the weekly reset) follow the server's clock, not your PC's.
- The Training Dummy button moved to the top of the bench, so it no longer sits on the frame.
- Small text fixes on the Send them out and DKP store windows.
- A practice reset no longer lets raiders learn more than a normal week. Guildies from connected realms post under the right name. A run's last fight before the weekly reset still gets posted. The Boards page shows when a name is disputed.

## 0.9.1-alpha (2026-11-28)

- Words and sounds for the new activities: every dungeon boss has a line when it goes down (or the party does) on the keystone result; the expedition report opens with a line about the trip; each hall building says something when it goes up; daily quests show who asked (hover). New sounds for building, the party coming home, the weekly chest, achievements and keystone results.

## 0.9.0-alpha (2026-11-28)

- Economy pass from a season bot that plays 10 weeks from level 10: dungeon runs paid far too much for 30 seconds. A run now brings a twentieth of a dungeon's gold, experience and drops (10 runs still take 5 minutes). An hour in the air earns about 600 gold.
- Guild hall prices: Barracks 90 and 220, Tavern 70 and 180, Training Dummy 130, War Room 180 DKP.
- More DKP before Heroic: Normal first kills give 8 DKP (was 5), and keystones give up to 70 DKP a week (was 50).

## 0.8.0-alpha (2026-11-28)

- Leaderboards: a Boards tab with this week's Heroic and Mythic boards (each raid), the season's keystone ladder, the hall of fame and the hall of shame. Your ranked runs and your best key post to the guild by themselves; every guildie's addon replays each record against that week's seed and keeps it only if it checks out.
- The week now follows the server's weekly reset, so the whole guild shares affixes and ranked seeds. "End the week" moved to Settings, Guild data (practice: ranked runs still count by the server's week). The hub button is now Leaderboards.
- Practice guildies: four made-up guilds play each week with the real engine so the boards have company until beta. Turn them off in Settings, Guild data.
- Ranked score: +50 for a kill with nobody dead. /fpr name sets the name your runs post under.

## 0.7.0-alpha (2026-11-28)

- The Guild tab: once the guild averages level 60 and has a Normal kill, spend DKP on a guild hall. Barracks (+5 roster slots, twice), Tavern (one more recruit on offer, twice), Guild Bank, Training Dummy, War Room and Trophy Hall.
- Guild Bank: 16 slots (a second tab for 3,500 gold). Bind on Equip drops (about one dungeon run in eight) and extra tomes go there; give, sell or keep them. When the bank is full, new items wait in a 5-item mailbox and expire after a few days.
- Achievements and titles: 12 achievements, from First Blood to Won Loot Council Five Times. The codex counts the classes and traits you have recruited.
- Training Dummy: simulate a pull once a day with no gold, morale or lockout cost.
- War Room: a second tactic card on Normal pulls (the "2" buttons on prep); both work at 60%. Engine 13.
- Raid night events: about one Normal pull in three starts with something going wrong (a disconnect, missing flasks, a late tank, drama, a mage who wants to talk). Pick how to handle it on the prep screen.

## 0.6.0-alpha (2026-11-28)

- Attunements: a new guild earns Heroic through the Molten Bore chain (a Scarlet keystone, a +3 keystone for the Core Shard, a word with a nervous dwarf, Normal Magmadad) and Onyxiety's Lair through its own six steps. Journal, Attunements shows both, with a Talk button for the talking steps. Every raider also needs one catch-up dungeon run before ranked raids. Guilds from older builds count as attuned.
- Heroic now needs average gear level 58 as well.
- Mythic: opens after a Heroic Ragnaroast kill; gear level 66, the 68-80 band, gear level 72-78 loot, and a full wipe ends the run for the week. The hub has N, H and M buttons per boss.
- Onyxiety's Lair: Broodmother Onyxiety, her own lockout, drawn in-house. Cleave on the ground, Deep Breath from round 7 to 12 (Spread: one zone; Stack: everyone), fear after she lands unless a priest or shaman is along, then whelps. Engine 12.
- Keystone fights are now part of replay records (key level and affixes).

## 0.5.3-alpha (2026-11-28)

- Two Hours of Trash: the first pull of each lockout (per mode) runs the trash gauntlet first: 10 gold, -2 morale for everyone except AFK on Trash, one piece of trash loot, and sometimes a Fire Whelp piece. Results say what happened.
- The weekly chest: at each reset, last week's best keystone and your Normal and Heroic kills each put a choice in the chest (about one week in ten, also a Tome of Respec). A "Weekly chest!" button appears on the hub; pick one.

## 0.5.2-alpha (2026-11-28)

- Art, drawn in-house: 19 trait icons replace the letter badges on every card; the nine dungeon bosses have portraits on the keystone screen and its result cards. Both sets are SVG files in art/kit/traits and art/kit/dungeon_bosses, editable in Illustrator.

## 0.5.1-alpha (2026-11-28)

- Keystones: the hub's second button is "Keystone +N" (it shows "Loot waiting" instead when there's loot). Pick one of three dungeons, see this week's two affixes explained and the party of five, and start the key. The result fills in boss by boss against the 60-round timer; clear and the key goes up, fail and it drops.

## 0.5.0-alpha (2026-11-28)

- Dungeons: "Send them out" sends up to five on 1, 5 or 10 runs (30 seconds each). They're away until they're back; then one report and one "Hand out all". Junk is sold on the way home.
- Traits: two-letter badges on every roster row and prep card; hover for the full text. Main-Spec Loot Only only minds gear it could have used, once per batch.
- Loot: each item previews what the handout does to morale; items drop in with a rarity glow.
- Playback: floating damage and heal numbers, the boss flashes when hit hard, the stage shakes on throws and bombs, next round's target glows during the wind-up, deaths fade, raiders say things in speech bubbles.
- Ragnaroast is an animated puppet: he breathes, pumps his fist before a throw and sinks into his pot at round 10.
- Settings, Accessibility: "Effects: Reduced" turns off shaking, floating numbers and bobbing.
- Roster fixes from the Director's screenshot; Away status for the party that's out.
- Engine 11: keystones exist in the rules (no screen yet).

## 0.4.0-slice (2026-11-28)

- First install: levelling from 10, daily quests, the DKP store, all five boss drawings.
