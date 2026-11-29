# Rules checklist (Legal and Compliance)

Issue #14, 2026-11-19. A checklist for us to work through, **not legal advice**. Before a public release, someone qualified should read the current versions of Blizzard's terms, since they change.

Status key: **Done** (checked in the repo), **Before beta**, **Before launch**, **Verify at install** (needs the real client).

## 1. Blizzard's addon rules (UI Add-On Development Policy)

| Rule | Where we stand | Status |
|---|---|---|
| Addons must be free; no charging for the addon or for features | Free, no paid features, no donations gate | Done |
| No obfuscated code | All Lua is plain and readable; the build only copies files | Done |
| No advertising, no requests for donations inside the game | None in the addon | Done |
| No harm to the game or other players' experience (performance) | No work while the board is closed; a pull takes about 6 ms in standard Lua 5.1 | Done, verify at install |
| No automation of gameplay | The game lives entirely inside our board; nothing touches combat, movement or the real UI's protected functions; keyboard handling is left alone in combat | Done, verify at install (taint check) |
| Addon messages within limits | Leaderboard sync (Phase 4): our own prefix (FPRaiders), messages of 250 bytes or less, a few a second at most, only to the guild channel or a whisper to a guildie who asked; nothing is sent outside a guild | Done, verify at install (`/fpr apicheck`) |
| No in-game purchases for real money | None | Done |
| Don't use Blizzard's trademarks to suggest we're official | Name and page avoid "World of Warcraft" in the title; "for WoW: Forever" only as a compatibility note | Before launch: page text review |

## 2. Our parody names and the IP line

| Check | Where we stand | Status |
|---|---|---|
| Boss names are our own puns, not real boss names | Magmadad, Baron Get-Down, Lucifrown, Majordomo Exhaustus, Ragnaroast, Onyxiety | Done |
| No real character, logo or crest in the art | Art's look-alike rule (prompt pack v4): anything two of us read as a real character gets redrawn | Done for current art |
| Item names are our own | All loot names and flavour text are ours (engine/game.lua) | Done |
| Dungeon item names that echoed real dungeons | Renamed to our own dungeons: "Deadlines Pickaxe", "Gnomeregret Hand-me-downs" (Director, 2026-11-19) | Done |
| Class and race names (warrior, night elf...) | Generic fantasy words, needed to describe the player's own game | Done |
| Use of the game's sound kit | We play the client's own sounds through its API; we ship no audio files | Done |
| Use of the client's fonts | We use the fonts already in the client; we ship none | Done |

## 3. Licences

| Item | Licence | Duty | Status |
|---|---|---|---|
| Our code | GPL-3.0 (LICENSE in the repo, decision 2026-11-18) | Ship the licence with the addon; source stays public | Done: the build copies LICENSE into the addon folder (2026-11-29) |
| Our art | CC BY-NC-SA 4.0 (decision 2026-11-18) | Credit line and licence note on the addon page; purely AI-made images may not be copyrightable in some countries, human edits strengthen it | Before launch |
| Fengari (browser Lua, playtest page only) | MIT, compatible with GPL-3.0 | Credit in the playtest page | Done: credit line in the page footer (2026-11-29) |
| Kalam, IBM Plex Sans (hi-fi mockups only; not in the addon) | SIL Open Font License 1.1 | If we ever ship them in the addon: include the OFL text | Done for now |
| lupa, Pillow, numpy, Playwright (tools only, never shipped) | BSD/MIT/Apache-type | None for users | Done |
| Any library added later (LibStub, Ace3, LibDBIcon) | Varies | Add to this table before adding the code | Ongoing. None embedded so far: sync uses the game's own addon-message API |

## 4. AI-made art

| Check | Where we stand | Status |
|---|---|---|
| Art is generated with Gemini from our own prompts and our own character study, then cleaned by Art | Prompt pack v4 in art/ | Done |
| Disclose AI-assisted art on the addon page | CurseForge and Wago both have content rules; we say it plainly on the page | Before launch |
| Check the image tool's current terms allow use in a free public project | A secondary summary of Google's terms (March 2026) says Google claims no ownership of generated images and allows commercial use; a free public addon is a lighter use than that. Someone still has to read the primary terms for the exact Gemini product the Director used (the consumer app, not the API) | Before launch: read the primary terms |
| New art since the checklist: painted Onyxiety (Gemini, 2026-11-29) and the cut-out bosses | The prompt and source are in the repo (prompt pack F7, art/source/gemini/F7.jpeg). Cutting the paintings into moving parts and filling the gaps is human editing, which helps the art licence | Done |
| Keep prompts and source images in the repo so we can show how each piece was made | art/gemini-prompt-pack.md and art/source | Done |

## 5. Players' data

| Check | Where we stand | Status |
|---|---|---|
| Saved data stays on the player's PC (SavedVariables) | Only game state and settings | Done |
| Guild sync and leaderboards share names of their fictional raiders, scores and replay records | Reviewed 2026-11-29: a record carries the board name (the player's WoW guild name, or one they set with /fpr name), the poster's character name, the fictional raiders' names, stats and the fights. It goes only to the player's own guild. Nothing else about the player | Done. Before launch: say this on the addon page |
| Crash reporting respects privacy (beta) | None built, none planned for beta: testers use BugSack or the default error frame, and nothing leaves their PC on its own | Done |
| Practice guildies on the boards | Made-up guilds, marked "practice" on every row and switchable off; they never leave the player's PC, so nobody is shown fake rivals as real | Done |

## Open decisions for the Director

None. Both decided by the Director on 2026-11-19: the two items are renamed, and the AI disclosure reads: "The art in Flight Path Raiders was made with AI image tools (Google Gemini) from our own sketches and prompts, then cut, recoloured and edited by hand." It goes on the CurseForge and Wago pages and in the README.

## 6. Before a public listing (2026-11-29)

Nothing here blocks a private beta with the Director and his guild. All of it has to be done before the addon goes on CurseForge or Wago:

1. **Gemini terms.** Read Google's current primary terms for the Gemini app the art came from and confirm a free public addon may use it. A secondary summary says yes (Google claims no ownership; commercial use allowed), but that isn't the terms themselves.
2. **AI disclosure.** Put the agreed line (above) on the addon pages and in the README.
3. **Parody names.** The boss and place names are puns on real ones: Molten Bore, Onyxiety's Lair, The Deadlines, Gnomeregret, Scarlet Monotony. Parody is common in addons and these are clearly jokes, but someone qualified should look at the list once, and the page must not suggest we're official.
4. **Page text.** No "World of Warcraft" in the title; "for WoW: Forever" only as a compatibility note; credit line and licences (GPL-3.0 code, CC BY-NC-SA 4.0 art); a short note on what guild sync shares.
5. **Install checks.** Taint, performance and addon messages in the real client (the beta install checklist covers these).

**Not legal advice.** This is the team's checklist. A qualified person should read the current terms before launch, since they change.
