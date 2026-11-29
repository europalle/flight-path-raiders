-- Flight Path Raiders: the game rules around the combat engine. The guild, the Tavern, prep, pulls,
-- loot, weeks, the learning path, the journal, traits and morale. One source of truth: the addon runs
-- this file in WoW, the playtest page runs it in the browser (Fengari), and Tuning and QA run it headless.
-- Portability: runs on Lua 5.1 (WoW, LuaJIT) and 5.3 (Fengari). Every number that ends up in text or a
-- table key goes through math.floor, so Fengari never prints "37.0". Numbers come from the design doc
-- (4.4, 4.5, 8, 10) unless marked PLAYTEST, which are Tuning's choices for the slice.
local _, ns = ...
if not ns then ns = FPR_ENGINE or {}; FPR_ENGINE = ns end
local G = {}
ns.Game = G
local floor = math.floor
local function round(x) return floor(x + 0.5) end
local function K(id) return tostring(id) end  -- map keys for raider ids are strings (saves and JSON agree)

-- ---------------------------------------------------------------- data
G.SPECS = {
  warrior = { { "arms", "Arms", "damage" }, { "fury", "Fury", "damage" }, { "protection", "Protection", "tank" } },
  paladin = { { "holy", "Holy", "healer" }, { "protection", "Protection", "tank" }, { "retribution", "Retribution", "damage" } },
  hunter = { { "beastmastery", "Beast Mastery", "damage" }, { "marksmanship", "Marksmanship", "damage" }, { "survival", "Survival", "damage" } },
  rogue = { { "assassination", "Assassination", "damage" }, { "combat", "Combat", "damage" }, { "subtlety", "Subtlety", "damage" } },
  priest = { { "holy", "Holy", "healer" }, { "discipline", "Discipline", "healer" }, { "shadow", "Shadow", "damage" } },
  shaman = { { "elemental", "Elemental", "damage" }, { "enhancement", "Enhancement", "damage" }, { "restoration", "Restoration", "healer" } },
  mage = { { "arcane", "Arcane", "damage" }, { "fire", "Fire", "damage" }, { "frost", "Frost", "damage" } },
  warlock = { { "affliction", "Affliction", "damage" }, { "demonology", "Demonology", "damage" }, { "destruction", "Destruction", "damage" } },
  druid = { { "balance", "Balance", "damage" }, { "feral", "Feral (bear)", "tank" }, { "feralcat", "Feral (cat)", "damage" }, { "restoration", "Restoration", "healer" } },
}
G.CLASS_ORDER = { "warrior", "paladin", "hunter", "rogue", "priest", "shaman", "mage", "warlock", "druid" }
G.CLASS_NAMES = { warrior = "Warrior", paladin = "Paladin", hunter = "Hunter", rogue = "Rogue", priest = "Priest", shaman = "Shaman", mage = "Mage", warlock = "Warlock", druid = "Druid" }
G.ARMOR = { warrior = "plate", paladin = "plate", hunter = "mail", shaman = "mail", rogue = "leather", druid = "leather", priest = "cloth", mage = "cloth", warlock = "cloth" }
local MELEE = { ["warrior:arms"] = true, ["warrior:fury"] = true, ["paladin:retribution"] = true, ["rogue:assassination"] = true,
  ["rogue:combat"] = true, ["rogue:subtlety"] = true, ["shaman:enhancement"] = true, ["druid:feralcat"] = true }
-- Races per class look (portrait 0 and 1), Alliance only with Classic rules (dwarf shamans per WoW: Forever).
G.RACES = { warrior = { "Human", "Dwarf" }, paladin = { "Human", "Dwarf" }, hunter = { "Night Elf", "Dwarf" }, rogue = { "Human", "Gnome" },
  priest = { "Human", "Night Elf" }, shaman = { "Dwarf", "Dwarf" }, mage = { "Human", "Gnome" }, warlock = { "Human", "Gnome" }, druid = { "Night Elf", "Night Elf" } }
local NAMES = { "Brannoc", "Mira", "Kess", "Tor", "Ash", "Lumi", "Orrin", "Mortis", "Sela", "Bram", "Ilo", "Fen", "Vey", "Rook", "Dax", "Wynn",
  "Thessa", "Grumli", "Pip", "Valen", "Odda", "Fizzwick", "Rhosyn", "Hask", "Nell", "Dorrin", "Quill", "Saffi", "Bolt", "Merrow", "Tamsin",
  "Hob", "Kaelen", "Briska", "Ulf", "Yara", "Gimble", "Ostra", "Penn", "Wix", "Corra", "Edda", "Larkin", "Moss", "Rurik", "Sprocket", "Tilly", "Vosk" }

G.RARITY = { common = { cost = 50, label = "Common" }, rare = { cost = 300, label = "Rare" }, epic = { cost = 1500, label = "Epic" }, legendary = { cost = 8000, label = "Legendary" } }
G.ECON = {
  startGold = 300,
  quest = { gold = 30, dkp = 2, perDay = 3 },              -- daily quests (design doc 2, Phase 4 decision 2026-11-19)
  tokens = { trinket = 40, armor = 80, weapon = 120 },     -- DKP store: a boss's item for the highest mode cleared
  normalFirst = { gold = 40, dkp = 8 }, normalReclear = 5, heroicKill = { gold = 60, dkp = 15 },
  dungeon = { gold = { 35, 45 }, itemLvl = { 50, 56 } },  -- unlimited runs (design doc 2)
  cauldron = { food = 10, elixirs = 30, flasks = 75 }, potion = 15, worldBuff = 250, fireGear = 120,
  reroll = 25, rosterMax = 15, dismissBack = 25,
  -- Respec price per character, rising each time (design doc 4.3.1): about 10 and 30 minutes, then 1, 2 and 4 hours
  -- of play at level 60. One step back for each week without a respec. A Tome of Respec makes one free.
  respecSteps = { 100, 300, 600, 1200, 2400 }, tomeChance = 2,
  normalLoot = { 56, 62 }, heroicLoot = { 64, 70 }, heroicBand = { 60, 70 }, mythicLoot = { 72, 78 }, mythicBand = { 68, 80 },
  mythicKill = { gold = 90, dkp = 25 }, heroicGear = 58, mythicGear = 66, startGear = { 52, 56 },
}
-- Levels (design doc 10.1, Phase 4 decision 2026-11-19): a new guild starts at level 10. A character who is always
-- active reaches 60 in about 25 activities; whoever sits out an activity gets half (Bench Training). Raids need an
-- average level of 58 among the raiders pulled. Power still comes from gear: levelling gates content, and the
-- gear a character can find rises with level.
G.LEVEL = { start = 10, cap = 60, raidGate = 58, gearGate = 50, bench = 50, xp = { dungeon = 190, kill = 190, wipe = 60 } }
function G.xpNeed(L) return 20 + 2 * L end
function G.level(c) return c.level or G.LEVEL.cap end           -- saves from before levelling are all level 60
local function gearFor(L, lo, hi) return math.max(1, round(lo * L / 60)), math.max(1, round(hi * L / 60)) end
G.MODES = { normal = { label = "Normal" }, heroic = { label = "Heroic" }, mythic = { label = "Mythic" } }
-- Heroic and Mythic are the ranked modes: deaths are benched for the lockout and the gear band applies.
local function ranked(mode) return mode == "heroic" or mode == "mythic" end
G.ranked = ranked
G.CARD_ORDER = { "spread", "stack", "burn", "playsafe" }
G.CARDS = { spread = "Spread", stack = "Stack", burn = "Burn", playsafe = "Play Safe" }
G.CARD_TEXT = { spread = "Splash hits one character; healing -10%", stack = "Healing +15%; area hits land on everyone nearby",
  burn = "Damage +10%, threat +25%; heals cost 20% more mana", playsafe = "Damage -5%; everyone takes 15% less" }
G.WB_ORDER = { "dragonslayer", "songbloom", "warchief" }
G.WB = { dragonslayer = "Dragonslayer's Roar", songbloom = "Songbloom Blessing", warchief = "Spirit of the Warchief's Rival" }

-- Traits (design doc 4.4): names and player-facing text. Fight effects and numbers live in data.lua.
G.TRAIT_ORDER = { "pulls_on_cooldown", "needs_on_everything", "stands_in_fire", "never_stands_in_fire", "afk_on_trash", "main_spec_loot_only",
  "raid_leaders_favourite", "parse_goblin", "alt_tabbed", "partner_aggro", "discord_lawyer", "rage_quitter", "hardcore_andy",
  "backseat_raid_leader", "keyboard_turner", "main_character", "gear_score_elitist", "pug_hero", "pet_on_aggressive" }
G.TRAITS = {
  pulls_on_cooldown = { name = "Pulls on Cooldown", text = "+20% damage and threat, but starts the pull before the healers finish drinking (healers at 60% mana)." },
  needs_on_everything = { name = "Needs on Everything", text = "15% chance to grab loot you gave someone else." },
  stands_in_fire = { name = "Stands in Fire", text = "Takes 25% more damage from boss mechanics." },
  never_stands_in_fire = { name = "Never Stands in Fire", text = "Immune to ground effects: Magma Splash, the Frown, someone else's bomb. Rare." },
  afk_on_trash = { name = "AFK on Trash", text = "Skips the trash gauntlet. (Trash arrives in production; no effect yet.)" },
  main_spec_loot_only = { name = "Main-Spec Loot Only", text = "Loses 3 morale whenever someone else gets gear." },
  raid_leaders_favourite = { name = "Raid Leader's Favourite", text = "+10 morale for everyone in the raid while present." },
  parse_goblin = { name = "Parse Goblin", text = "+15% damage, but ignores mechanics: 20% more mechanic damage." },
  alt_tabbed = { name = "Alt-Tabbed", text = "10% chance each round to do nothing at all." },
  partner_aggro = { name = "Partner Aggro", text = "20% chance per pull to log off after round 10. \"Sorry guys, gotta go.\"" },
  discord_lawyer = { name = "Discord Lawyer", text = "Loot drama happens twice as often." },
  rage_quitter = { name = "Rage Quitter", text = "On a wipe, 10% chance to quit the guild on the spot." },
  hardcore_andy = { name = "Hardcore Andy", text = "+10% health and power. Refuses Battle Res on principle." },
  backseat_raid_leader = { name = "Backseat Raid Leader", text = "Makes the tactic card 5% stronger; costs the raid 2 morale per pull." },
  keyboard_turner = { name = "Keyboard Turner", text = "-2 speed, but never pulls aggro." },
  main_character = { name = "Main Character Syndrome", text = "+10% power for the week after getting loot; others who wanted it lose 2 morale." },
  gear_score_elitist = { name = "Gear Score Elitist", text = "Loses 1 morale per pull for each raider below their gear level." },
  pug_hero = { name = "Pug Hero", text = "+10% power with at least two new recruits (joined in the last 2 weeks) in the raid." },
  pet_on_aggressive = { name = "Pet on Aggressive", text = "15% chance per pull to bring an extra pack for the first 3 rounds." },
}
-- Tuning pass 5: smaller steps so a winning raid hovers near 80 instead of living above it.
G.MORALE = { start = 70, kill = 3, loot = 6, wipe = 3, wipesCounted = 3, benched = 15, drift = 10, vibe = 80, low = 20 }

-- Bosses: journal entries (found by seeing them), lines and loot.
G.BOSSES = {
  { id = "magmadad", name = "Magmadad", card = "burn",
    pull = "\"Hi raid, I'm Magmadad.\"", kill = "\"I'm not mad. I'm disappointed. And dead.\"",
    jokes = { "\"Why did the raid wipe? It couldn't handle the pressure. Like magma.\"", "\"I'd tell you a joke about pups, but you never finish them.\"", "\"Did you get my good side? Both of them are molten.\"" },
    abilities = {
      { id = "pups", codes = { 60 }, name = "Magma pups", text = "Three pups join the fight and pulse fire on everyone while they live." },
      { id = "revive", codes = { 65 }, b = 0, name = "Walk it off, champ", text = "Dead pups get back up unless all three go down within a round of each other." },
      { id = "timeout", codes = { 65 }, b = 1, name = "Timeout", text = "Kill all three pups together and they stay down. Only then does the raid turn on Magmadad." },
    },
    loot = { weapon = { "Dad's Grill Spatula", "Molten Tongs of Supervision" }, armor = { "Sensible Magma Sandals", "Cardigan of Mild Disappointment" }, trinket = { "World's Okayest Dad Mug", "Pup Treat Pouch" } } },
  { id = "baron", name = "Baron Get-Down", card = "spread",
    pull = "\"Somebody's going to explode. Might as well be you.\"", kill = "\"I... got... down...\"",
    jokes = { "Raid leader: \"If you're the bomb, GET DOWN. Out of the group. Not into the healers.\"" },
    abilities = {
      { id = "mark", codes = { 61 }, name = "Living Bomb", text = "Every round from round 2, a non-tank becomes the bomb." },
      { id = "boom", codes = { 62 }, name = "Get Down", text = "Next round the bomb goes off on everyone standing near the carrier." },
    },
    loot = { weapon = { "Fuse-Lit Shortsword", "Baron's Detonator Baton" }, armor = { "Blast-Proof Pantaloons", "Singed Dancing Shoes" }, trinket = { "Ticking Pocketwatch", "Earplugs of the Baron" } } },
  { id = "lucifrown", name = "Lucifrown", card = "playsafe",
    pull = "\"Who brought decurse? Anyone at all?\"", kill = "\"Fine. Smile, then. See if I care.\"",
    jokes = { "Lucifrown frowns harder. Somebody forgot something." },
    abilities = {
      { id = "volley", codes = { 1 }, name = "Shadow Volley", text = "Shadow damage on everyone, every round. Armor does nothing against it." },
      { id = "curse", codes = { 66 }, name = "Curse of Frowning", text = "Every 3rd round a curse doubles mana costs for 3 rounds. A mage or druid decurses it in 1." },
      { id = "frown", codes = { 68 }, name = "The Frown", text = "Every 3rd round he frowns at one zone of the raid. Hard." },
    },
    loot = { weapon = { "Scepter of Mild Contempt", "Grumpy Rod" }, armor = { "Robes of Resting Frown", "Furrowed Brow Helm" }, trinket = { "Decurse Reminder Note", "Smiley Badge (Defaced)" } } },
  { id = "majordomo", name = "Majordomo Exhaustus", card = "stack",
    pull = "\"Fine. FINE. Interns! Deal with it.\"", kill = "Majordomo Exhaustus gives up, files a complaint and leaves a bonus chest.",
    jokes = { "\"I'll go and wake the boss. Again.\"" },
    abilities = {
      { id = "interns", codes = { 63 }, name = "Eight interns", text = "Eight interns fight first. They hit whoever is closest, which is everyone." },
      { id = "joins", codes = { 64 }, name = "Fine. FINE.", text = "He joins only when every intern is down." },
    },
    loot = { weapon = { "Clipboard of Authority", "Stapler of Smiting" }, armor = { "Overtime Vestments", "Lanyard Mail" }, trinket = { "Complaint Form 27-B", "Executive Stress Ball" } } },
  { id = "ragnaroast", name = "Ragnaroast", card = "burn",
    pull = "\"The trash is still out there. I can hear it.\"", kill = "\"Too soon... you have roasted me... too soon!\"",
    jokes = { "\"Your tank's gear is from a dungeon. A bad one.\"", "\"Is that your healer or a decorative candle?\"", "\"I've seen better positioning in a lava lamp.\"" },
    abilities = {
      { id = "throw", codes = { 23 }, name = "Into the lava", text = "Every 4 rounds he throws the lowest-health melee character into the lava. Fire Protection Potions cancel one throw each." },
      { id = "splash", codes = { 25 }, name = "Magma Splash", text = "Fire on one zone every 2nd round." },
      { id = "submerge", codes = { 20 }, name = "Sinks and sends adds", text = "From round 10 he sinks for 3 rounds and sends fire adds. Everything he does is fire." },
    },
    loot = { weapon = { "Sulfurous Rolling Pin", "Roasting Spit of the Firelord" }, armor = { "Oven Mitts of Might", "Crispy Chainmail" }, trinket = { "Eye of Ragnaroast (Medium Rare)", "Marinade of Fury" } } },
}
-- Item flavour text (Narrative): one line each, shown in tooltips on the loot window and the roster.
G.FLAVOUR = {
  ["Dad's Grill Spatula"] = "Flips burgers and raid leaders with equal confidence.",
  ["Molten Tongs of Supervision"] = "\"I'll just hold these while you do it wrong.\"",
  ["Sensible Magma Sandals"] = "Worn with socks. Molten socks.",
  ["Cardigan of Mild Disappointment"] = "Warm, cosy, and quietly judging your parse.",
  ["World's Okayest Dad Mug"] = "Still warm. It is always still warm.",
  ["Pup Treat Pouch"] = "Empty. The pups found it.",
  ["Fuse-Lit Shortsword"] = "Do not hold the pointy end. Do not hold the fizzy end either.",
  ["Baron's Detonator Baton"] = "Conducts orchestras and controlled demolitions.",
  ["Blast-Proof Pantaloons"] = "Blast-proof. Not dignity-proof.",
  ["Singed Dancing Shoes"] = "They still remember every step of the Get-Down.",
  ["Ticking Pocketwatch"] = "Nobody knows what it counts down to. Nobody asks.",
  ["Earplugs of the Baron"] = "Packaged with a note: \"You'll want these.\"",
  ["Scepter of Mild Contempt"] = "Points at things disapprovingly, on its own.",
  ["Grumpy Rod"] = "It's a rod. It's grumpy. Moving on.",
  ["Robes of Resting Frown"] = "Comes with matching eyebrows.",
  ["Furrowed Brow Helm"] = "Adds +5 to looking worried about the next pull.",
  ["Decurse Reminder Note"] = "\"BRING A MAGE.\" Underlined three times.",
  ["Smiley Badge (Defaced)"] = "Someone drew a frown on it. You can guess who.",
  ["Clipboard of Authority"] = "Everything on it is already overdue.",
  ["Stapler of Smiting"] = "Red, heavy, and nobody else is allowed to touch it.",
  ["Overtime Vestments"] = "Unpaid. Very, very unpaid.",
  ["Lanyard Mail"] = "Chain mail made entirely of visitor badges.",
  ["Complaint Form 27-B"] = "Filed in triplicate. Lost in quadruplicate.",
  ["Executive Stress Ball"] = "Squeezed until it achieved enlightenment.",
  ["Sulfurous Rolling Pin"] = "For pastry, and for raid leaders who pull early.",
  ["Roasting Spit of the Firelord"] = "Recently cleaned. Mostly.",
  ["Oven Mitts of Might"] = "Rated for lava. Not rated for hot coffee.",
  ["Crispy Chainmail"] = "Golden brown on the outside. Still you on the inside.",
  ["Eye of Ragnaroast (Medium Rare)"] = "It's watching you. It thinks you need more salt.",
  ["Marinade of Fury"] = "Apply to weapon. Let rest overnight. Hit things.",
  ["Scarlet Monotony Mace"] = "You have run this dungeon so many times.",
  ["Deadlines Pickaxe"] = "Still has a bit of the mine on it.",
  ["Ratchet's Wrench"] = "Fixes boats. Breaks goblins.",
  ["Robes of the Monotonous"] = "Smells faintly of the same boss, again.",
  ["Gnomeregret Hand-me-downs"] = "Slightly radioactive. Very fashionable.",
  ["Smoky Jerkin"] = "Everyone knows where you've been.",
  ["Lucky Coin"] = "Lands on its edge when it matters.",
  ["Murloc Fin Charm"] = "Mrglglgl. That's all it says.",
  ["Bent Spoon of Insight"] = "There is no spoon. There is, however, this one.",
  ["Lucky Rabbit's Foot"] = "Not so lucky for the rabbit.",
}

G.BOSS = {}
for i = 1, #G.BOSSES do G.BOSS[G.BOSSES[i].id] = G.BOSSES[i]; G.BOSSES[i].index = i end
-- Onyxiety's Lair (design doc 6.2): one boss, her own lockout and attunement, outside the Molten Bore's order.
G.ONYX = { id = "onyxiety", name = "Broodmother Onyxiety", card = "spread", index = 6, raid = "Onyxiety's Lair",
  pull = "\"Okay. Okay. Everyone just take a deep breath.\"", kill = "\"I'm... going to go lie down. Forever.\"",
  jokes = { "Raid leader: \"Spread out. Further. FURTHER.\"", "\"Many whelps! Handle it! Please! I'm asking nicely!\"" },
  abilities = {
    { id = "cleave", codes = { 83 }, name = "Cleave", text = "On the ground she cleaves the Front zone every round. Tanks need armour." },
    { id = "breath", codes = { 84 }, name = "Deep Breath", text = "From round 7 to 12 she flies and breathes on one zone a round. Stacked, it hits everyone." },
    { id = "fear", codes = { 82 }, name = "Bellowing Roar", text = "Back on the ground she fears a zone every 4 rounds. A priest's Fear Ward or a shaman's totem stops it." },
    { id = "whelps", codes = { 81 }, name = "Many whelps", text = "When she lands, four whelps pour out of the cave." },
  },
  loot = { weapon = { "Nervous Wingblade", "Deep-Breath Staff" }, armor = { "Scale-Shed Shoulders", "Calming Robe" }, trinket = { "Onyxiety's Stress Ball", "Whelp Whistle" } } }
G.BOSS.onyxiety = G.ONYX
G.RAID_BOSSES = {}
for i = 1, #G.BOSSES do G.RAID_BOSSES[i] = G.BOSSES[i] end
G.RAID_BOSSES[#G.RAID_BOSSES + 1] = G.ONYX

-- Lessons: the recap picks the first lesson whose test matches, then shows the tier the raid has reached:
-- what happened, a raid leader clue, then the answer (design doc 3.1).
G.LESSONS = {
  onyxiety = {
    { id = "fear", test = function(f) return f.feared > 0 and not f.fearWard end, t = {
      "She feared a zone {feared|time} and nobody could stop it.",
      "Raid leader: \"Can someone please bring something for the fear? Anyone with a ward? A totem?\"",
      "Bring a priest or a shaman: Fear Ward or a tremor totem stops the fear." } },
    { id = "card", test = function(f) return f.breathed > 0 and f.tactic ~= "spread" end, t = {
      "Deep Breath hit {breathed|person} while she was up in the air.",
      "Raid leader: \"Spread out. Further. FURTHER.\"",
      "Use Spread: the breath only catches one zone at a time." } },
  },
  magmadad = {
    { id = "card", test = function(f) return f.revives > 0 and f.tactic ~= "burn" end, t = {
      "The pups got back up {revives|time}. Magmadad himself barely took damage.",
      "Raid leader: \"We keep killing pups one at a time and they just stand back up. We need to hit way harder, all at once.\"",
      "Use Burn: +10% damage gets all three pups down inside the window, and then they stay down." } },
    { id = "dps", test = function(f) return f.revives > 0 end, t = {
      "The pups got back up {revives|time} even on Burn.",
      "Raid leader: \"Burn is right, we just don't have the damage. Food, elixirs, flasks?\"",
      "You're on the right card. More damage: elixirs and flasks, better gear from Normal kills, or more damage dealers." } },
  },
  baron = {
    { id = "card", test = function(f) return f.bombZone > 0 and f.tactic ~= "spread" end, t = {
      "The bomb went off in a crowd {bombZone|time} and took {bombDeaths|person} with it.",
      "Raid leader: \"If you're the bomb, GET DOWN. Out of the group. Not into the healers.\"",
      "Use Spread: the bomb carrier runs out and only they get hit." } },
  },
  lucifrown = {
    { id = "decurse", test = function(f) return not f.decurser end, t = {
      "Every curse lasted 3 rounds and doubled your mana costs. Your healers ran dry.",
      "Lucifrown: \"Who brought decurse? Anyone at all?\"",
      "Bring a mage or a druid: they decurse, and the curse lasts 1 round instead of 3." } },
    { id = "card", test = function(f) return f.tactic ~= "playsafe" end, t = {
      "The Shadow Volley never stops. {volleyDeaths} died to it before the boss did.",
      "Raid leader: \"This is a marathon. We can't heal through all of this, can we take less of it?\"",
      "Use Play Safe: everyone takes 15% less, and the volley is the whole fight." } },
  },
  majordomo = {
    { id = "card", test = function(f) return f.tactic ~= "stack" end, t = {
      "The interns took {internRounds} rounds to clear before Majordomo even showed up.",
      "Raid leader: \"The interns are everywhere. Pull them together so every hit counts twice.\"",
      "Use Stack: the interns bunch up and every hit splashes onto another one. Healing is better too." } },
  },
  ragnaroast = {
    { id = "fire", test = function(f) return f.fireDeaths >= 2 and f.fireGear < 6 end, t = {
      "{fireDeaths} died to fire: the lava, Magma Splash and the fire adds.",
      "Ragnaroast: \"Is that your healer or a decorative candle?\" Raid leader: \"We're melting. Literally.\"",
      "Fire resistance: Fire Whelp gear from the Tavern and Fire Protection Potions for the melee and tanks. Only here, though." } },
    { id = "card", test = function(f) return f.tactic ~= "burn" end, t = {
      "The fire wasn't the problem. Ragnaroast was at {bossPct}% when the time was up, or close to it.",
      "Raid leader: \"He sinks at round 10. We need him low before he does.\"",
      "Use Burn: it's a race against the submerge and the enrage." } },
  },
}
local GENERIC = {
  { id = "tanks", test = function(f) return f.result == "wipe" and f.tankDeaths >= 1 and f.healers < 2 end, t = {
    "Your tanks died and there weren't enough healers to keep up.",
    "Raid leader: \"Two healers minimum. Three if it hurts.\"",
    "Bring 2-3 healers. The game lets you try anything, but tanks without healers fold." } },
  { id = "prep", test = function(f) return f.mode == "heroic" and not (f.cons.elixirs and f.cons.flasks) end, t = {
    "Heroic is tuned for a raid that brings consumables. You didn't.",
    "Raid leader: \"Flasks. Elixirs. It's Heroic. Come on.\"",
    "Buy the cauldrons in prep: elixirs and flasks are worth 15-20 points on Heroic." } },
  { id = "dps", test = function(f) return f.result == "enrage" end, t = {
    "The boss was at {bossPct}% when the clock ran out.",
    "Raid leader: \"We're close. A little more damage and it's dead.\"",
    "More damage: consumables, gear from earlier bosses, or swap a healer for a damage dealer if you're surviving easily." } },
  { id = "deaths", test = function(f) return true end, t = {
    "Too many people died: {deaths} in total.",
    "Raid leader: \"Check who's dying to what in the log. That's the fight telling you something.\"",
    "Check the journal for this boss: each one has one main answer, and the recap points at it as you learn." } },
}
G.CAUSE = { [23] = "lava throw", [24] = "boss melee", [25] = "Magma Splash", [26] = "adds", [62] = "bomb", [67] = "Shadow Volley", [68] = "the Frown" }

-- ---------------------------------------------------------------- small helpers
local function contains(list, v) for i = 1, #list do if list[i] == v then return true end end return false end
local function filter(list, fn) local out = {} for i = 1, #list do if fn(list[i]) then out[#out + 1] = list[i] end end return out end
local function copy(t) if type(t) ~= "table" then return t end local o = {} for k, v in pairs(t) do o[k] = copy(v) end return o end
G.copy = copy

-- Game-side seeded RNG (loot, Tavern, names), saved with the game. Floats keep Fengari's 32-bit integers safe.
local function rngNext(st) st.rng = floor((st.rng * 16807.0) % 2147483647); return st.rng end
local function rint(st, n) return 1 + (rngNext(st) % n) end             -- 1..n
local function rrange(st, a, b) return a + (rngNext(st) % (b - a + 1)) end
-- A small hash for rolls that must not move the game's RNG (so older saved results stay the same).
local function sideRoll(st, salt, n)
  local h = ((st.seed % 1000003) + salt * 7919.0) % 2147483647
  h = (h * 16807.0) % 2147483647; h = (h * 16807.0) % 2147483647   -- floats: Fengari integers are 32-bit
  return floor(h) % n
end
local function pick(st, list) return list[1 + (rngNext(st) % #list)] end

-- ---------------------------------------------------------------- weekly seeds (design doc 2 and 11, Phase 4)
-- The addon sets st.calWeek to the server's week number at each weekly reset; without it (tests, the web
-- playtest) the guild's own week counts. Every guild in the same week gets the same affixes and the same
-- ranked fight seeds, so a guildie can replay anyone's ranked run against that week's seed.
function G.WeekOf(st) return st.calWeek or st.week end
local function mix(h) h = (h * 16807.0) % 2147483647; h = (h * 48271.0) % 2147483647; return floor(h) end  -- floats: Fengari
function G.WeekSeed(w) return mix((w * 7919.0 + 104729.0) % 2147483647 + 1) end
-- The seed of a ranked fight: the week, the boss, the mode and how many ranked fights this run has had.
function G.RankedSeed(w, bossIndex, mode, n)
  local h = (G.WeekSeed(w) + bossIndex * 7919.0 + ((mode == "mythic") and 104729.0 or 0) + n * 977.0) % 2147483647
  return (mix(h + 1) % 2147483646) + 1
end
G.SEASON_WEEKS = 10
-- Server weeks (the addon's st.calWeek) count from 1970, numbered by the week's closing reset; season 1 is
-- the week that starts at the 1 December 2026 reset (it closes on 8 December: week 2970).
G.SEASON_EPOCH = 2970
function G.SeasonOf(w)
  if w >= 1000 then w = w - G.SEASON_EPOCH + 1 end  -- a server week; the ones before season 1 count as season 1
  return math.max(1, floor((w - 1) / G.SEASON_WEEKS) + 1)
end
-- A keystone fight's seed: the week, the dungeon, the key level, the boss and how many keys the guild has
-- started this week. A ladder record can be checked against it, so a fight can't be re-rolled for a better time.
function G.KeySeed(w, dungeonIndex, level, bossIndex, n)
  local h = (G.WeekSeed(w) + dungeonIndex * 104729.0 + level * 7919.0 + bossIndex * 977.0 + n * 15485863.0) % 2147483647
  return (mix(h + 3) % 2147483646) + 1
end
function G.raidOf(boss) return (boss == "onyxiety") and "onyx" or "molten" end
G.RAIDS = { molten = "The Molten Bore", onyx = "Onyxiety's Lair" }
-- This week's ranked runs: one list of fights per mode and raid, reset when the week changes.
function G.RankedLog(st)
  local w = G.WeekOf(st)
  if not st.ranked or st.ranked.week ~= w then st.ranked = { week = w, heroic = {}, mythic = {} } end
  return st.ranked
end
-- Ranked score (design doc 11), from a run's fights: +1,000 a kill (Mythic +2,000), -150 a wipe, -50 for each
-- raider who died (benched), +5 for every round under 20 at a kill, +50 for a kill with nobody dead.
-- Each fight is { result, rounds, dead = { names } }. The verifier calls this with the fights it rebuilt.
function G.RunScore(mode, fights)
  local kills, wipes, rounds, flawless, benched, seen = 0, 0, 0, 0, 0, {}
  for _, f in ipairs(fights or {}) do
    if f.result == "kill" then
      kills = kills + 1; rounds = rounds + math.max(0, 20 - f.rounds)
      if #f.dead == 0 then flawless = flawless + 1 end
    else wipes = wipes + 1 end
    for _, n in ipairs(f.dead) do if not seen[n] then seen[n] = true; benched = benched + 1 end end
  end
  local per = (mode == "mythic") and 2000 or 1000
  return kills * per - wipes * 150 - benched * 50 + rounds * 5 + flawless * 50, { kills = kills, wipes = wipes, benched = benched, flawless = flawless }
end

function G.role(cls, spec) local s = G.SPECS[cls] for i = 1, #s do if s[i][1] == spec then return s[i][3] end end end
function G.specName(cls, spec) local s = G.SPECS[cls] for i = 1, #s do if s[i][1] == spec then return s[i][2] end end end
function G.defaultZone(c)
  local r = G.role(c.cls, c.spec)
  if r == "tank" then return "front" elseif r == "healer" then return "back" end
  return MELEE[c.cls .. ":" .. c.spec] and "melee" or "ranged"
end
function G.isMeleeSpec(c) return MELEE[c.cls .. ":" .. c.spec] and true or false end
-- An enchanted piece counts 3 levels higher (gold sink, Beta polish): a raider with all three enchanted is a gear level up.
local function effLvl(it) return it.lvl + (it.ench and G.ENCHANT.levels or 0) end
function G.gearLevel(c) return round((effLvl(c.gear.weapon) + effLvl(c.gear.armor) + effLvl(c.gear.trinket)) / 3) end
-- What a slot is worth when comparing loot: a new piece has to beat the enchanted one.
function G.slotLvl(c, slot) return effLvl(c.gear[slot]) end
function G.canWear(c, item) return item.slot ~= "armor" or item.type == G.ARMOR[c.cls] end
function G.byId(st, id) for i = 1, #st.roster do if st.roster[i].id == id then return st.roster[i] end end end
local byId = G.byId
function G.sellValue(item) local v = round(item.lvl / 4) if v < 1 then v = 1 end return v end

local function rollTraits(st, cls, rarity, r0)
  -- Weighted by class and rarity (design doc 4.4): tanks pull, rogues need, hunters' pets wander; rage quitters are never epic.
  local isTank = r0 == "tank"
  local pool = {}
  for i = 1, #G.TRAIT_ORDER do
    local id, w = G.TRAIT_ORDER[i], 10
    if id == "pulls_on_cooldown" then w = isTank and 40 or 0 end
    if id == "needs_on_everything" then w = (cls == "rogue") and 40 or 8 end
    if id == "pet_on_aggressive" then w = (cls == "hunter") and 40 or 0 end
    if id == "never_stands_in_fire" then w = (rarity == "common") and 0 or ((rarity == "rare") and 4 or 12) end
    if id == "rage_quitter" then w = (rarity == "epic" or rarity == "legendary") and 0 or 8 end
    if id == "keyboard_turner" and isTank then w = 0 end
    pool[#pool + 1] = { id, w }
  end
  local out = {}
  local n = (rint(st, 100) <= 35) and 2 or 1
  for _ = 1, n do
    local total = 0
    for i = 1, #pool do if not contains(out, pool[i][1]) then total = total + pool[i][2] end end
    local x = rint(st, total)
    for i = 1, #pool do
      local id, w = pool[i][1], pool[i][2]
      if not contains(out, id) then
        if x <= w then out[#out + 1] = id; break end
        x = x - w
      end
    end
  end
  return out
end
local function moraleAdd(c, d, why, log)
  local before = c.morale
  c.morale = c.morale + d
  if c.morale < 0 then c.morale = 0 elseif c.morale > 100 then c.morale = 100 end
  if log and c.morale ~= before then log[#log + 1] = { id = c.id, name = c.name, d = c.morale - before, why = why } end
end

local function freshName(st)
  local used = {}
  for i = 1, #st.roster do used[st.roster[i].name] = true end
  for i = 1, #(st.tavern or {}) do used[st.tavern[i].name] = true end
  for _ = 1, 60 do local n = pick(st, NAMES) if not used[n] then return n end end
  return "Raider " .. st.nextId
end
local function makeChar(st, cls, spec, rarity, lo, hi, level)
  local look = rngNext(st) % 2
  local name = freshName(st)                               -- order matters: the same rolls as the JS build
  local traits = rollTraits(st, cls, rarity, G.role(cls, spec))
  local c = { id = st.nextId, name = name, cls = cls, spec = spec, look = look, race = G.RACES[cls][look + 1], rarity = rarity,
    gear = {}, fire = 0, benched = false, joined = st.week,
    skill10 = ({ common = 20, rare = 40, epic = 55, legendary = 70 })[rarity] * 10, fam10 = {}, pulls = {},
    traits = traits, morale = G.MORALE.start, looted = false, level = level or G.LEVEL.cap, xp = 0, respecs = 0, caught = (level or G.LEVEL.cap) >= G.LEVEL.cap }
  st.nextId = st.nextId + 1
  lo, hi = lo or G.ECON.startGear[1], hi or G.ECON.startGear[2]
  local armor = G.ARMOR[cls]
  c.gear.weapon = { name = "Starter " .. ((G.role(cls, spec) == "healer") and "Staff" or "Weapon"), slot = "weapon", lvl = rrange(st, lo, hi), q = "common" }
  c.gear.armor = { name = "Hand-me-down " .. string.upper(string.sub(armor, 1, 1)) .. string.sub(armor, 2), slot = "armor", type = armor, lvl = rrange(st, lo, hi), q = "common" }
  c.gear.trinket = { name = "Lucky Rabbit's Foot", slot = "trinket", lvl = rrange(st, lo, hi), q = "common" }
  return c
end

local function avgLevel(st, ids)
  local list = ids or {}
  if not ids then for i = 1, #st.roster do list[i] = st.roster[i].id end end
  if #list == 0 then return G.LEVEL.start end
  local s = 0
  for i = 1, #list do local c = byId(st, list[i]) s = s + (c and G.level(c) or 0) end
  return floor(s / #list)
end
G.avgLevel = avgLevel
function G.avgGear(st, ids)
  if #ids == 0 then return 0 end
  local s = 0
  for i = 1, #ids do local c = byId(st, ids[i]) s = s + (c and G.gearLevel(c) or 0) end
  return floor(s / #ids)
end
-- XP for one character; returns the levels gained. Level 60 is the cap.
local function giveXP(c, amount, ups)
  local L = G.level(c)
  if L >= G.LEVEL.cap then return end
  c.xp = (c.xp or 0) + amount
  local from = L
  while L < G.LEVEL.cap and c.xp >= G.xpNeed(L) do c.xp = c.xp - G.xpNeed(L); L = L + 1 end
  if L >= G.LEVEL.cap then c.xp = 0 end
  c.level = L
  if L > from and ups then ups[#ups + 1] = { id = c.id, name = c.name, from = from, to = L } end
end
-- Everyone in the activity gets full XP, the rest of the roster half.
local function awardXP(st, ids, amount)
  local ups = {}
  for _, c in ipairs(st.roster) do giveXP(c, contains(ids, c.id) and amount or floor(amount * G.LEVEL.bench / 100), ups) end
  return ups
end
local function rollTavern(st)
  st.tavern = {}
  local L = avgLevel(st)
  local lo, hi = gearFor(L, G.ECON.startGear[1] - 2, G.ECON.startGear[2] - 2)
  for _ = 1, 5 + ((st.hall and st.hall.tavern) or 0) do
    local cls = pick(st, G.CLASS_ORDER)
    if cls == "warlock" and rint(st, 100) > 25 then  -- warlocks are rare (design doc 4.5)
      cls = pick(st, filter(G.CLASS_ORDER, function(x) return x ~= "warlock" end))
    end
    local spec = pick(st, G.SPECS[cls])[1]
    local r = rint(st, 100)
    local rarity = (r <= 70) and "common" or ((r <= 95) and "rare" or "epic")
    -- Recruits arrive up to 5 levels below the roster's average (design doc 10.1), never at level 1.
    local c = makeChar(st, cls, spec, rarity, lo, hi, math.max(1, L - (st.nextId % 6)))
    c.price = G.RARITY[rarity].cost
    c.caught = false  -- a new recruit needs a catch-up dungeon run before ranked raids (design doc 10.7)
    st.tavern[#st.tavern + 1] = c
  end
end

-- Brings an older save up to the current rules (called by the addon whenever it loads the guild).
function G.Upgrade(st)
  for _, b in ipairs(G.RAID_BOSSES) do
    if not st.progress[b.id] then st.progress[b.id] = { normalKills = 0, heroicKills = 0, mythicKills = 0, normalWeek = false, heroicWeek = false, mythicWeek = false, heroicWipes = 0, mythicWipes = 0, pulls = 0, wipes = 0 } end
  end
  if not st.attune then st.attune = {} for id in pairs(G.ATTUNE) do st.attune[id] = { step = 1, got = 0, done = true } end end
  for _, c in ipairs(st.roster) do if c.caught == nil then c.caught = true end end
  return st
end
function G.NewGame(seed, opts)
  local L = (opts and opts.level) or G.LEVEL.start
  local st = { v = 3, seed = seed, rng = (seed % 2147483646) + 1, week = 1, gold = G.ECON.startGold, dkp = 0, nextId = 1,
    roster = {}, bonds = {}, buffs = {}, journal = {}, lessons = {}, lessonWipes = {}, lessonTier = {}, progress = {}, history = {}, pending = {}, tomes = 0, dungeonRuns = 0, days = 0, quests = {},
    rerolls = 0, replays = {}, pulls = 0, news = {}, score = { kills = 0, wipes = 0, rounds = 0 }, bestScore = 0, freeWipe = {}, lastPrep = {} }
  -- A sensible but uneven starting guild: 2 tanks, 3 healers, 7 damage dealers, mostly common.
  local start = { { "warrior", "protection", "rare" }, { "paladin", "protection", "common" }, { "priest", "holy", "rare" }, { "shaman", "restoration", "common" },
    { "druid", "restoration", "common" }, { "rogue", "combat", "common" }, { "warrior", "fury", "common" }, { "hunter", "marksmanship", "rare" },
    { "warlock", "affliction", "common" }, { "priest", "shadow", "common" }, { "hunter", "beastmastery", "common" }, { "paladin", "retribution", "common" } }
  -- A guild started at level 60 (tests, bots, the raid playtest) counts as attuned; a new guild earns it.
  local attuned = L >= G.LEVEL.cap
  if opts and opts.attuned ~= nil then attuned = opts.attuned end
  st.attune = {}
  for id in pairs(G.ATTUNE) do st.attune[id] = { step = 1, got = 0, done = attuned } end
  local lo, hi = gearFor(L, G.ECON.startGear[1], G.ECON.startGear[2])
  for i = 1, #start do st.roster[#st.roster + 1] = makeChar(st, start[i][1], start[i][2], start[i][3], lo, hi, L) end
  for _, c in ipairs(st.roster) do G.Codex(st, c) end
  for i = 1, #G.RAID_BOSSES do st.progress[G.RAID_BOSSES[i].id] = { normalKills = 0, heroicKills = 0, mythicKills = 0, normalWeek = false, heroicWeek = false, mythicWeek = false, heroicWipes = 0, mythicWipes = 0, pulls = 0, wipes = 0 } end
  rollTavern(st); G.RollQuests(st)
  if L < G.LEVEL.raidGate then
    st.news[#st.news + 1] = "Week 1. Your guild has 12 raiders at level " .. L .. " and 300 gold. Dungeons first: raids need an average level of " .. G.LEVEL.raidGate .. "."
  else
    st.news[#st.news + 1] = "Week 1. Your guild has 12 raiders, 300 gold and a raid to clear. Start with Magmadad on Normal."
  end
  return st
end

-- ---------------------------------------------------------------- progression (engine/progress.lua's rules)
local function R() return ns.Progress.RULES end
local questEvent  -- daily quests, defined with the day cycle below
local function bondKey(a, b) if a < b then return a .. "|" .. b end return b .. "|" .. a end
function G.bond(st, a, b) local e = st.bonds[bondKey(a, b)] return e and e.v10 or 0 end
local function afterPull(st, ids, boss, killed)
  local RU = R()
  for i = 1, #ids do
    local m = byId(st, ids[i])
    local n = (m.pulls[boss] or 0) + 1
    m.pulls[boss] = n
    if n <= RU.counted_pulls then
      local gain = killed and RU.skill_kill or RU.skill_wipe
      if m.skill10 >= RU.skill_soft then gain = floor(gain / 2) end
      m.skill10 = math.min(1000, m.skill10 + gain)
      m.fam10[boss] = math.min(RU.fam_cap, (m.fam10[boss] or 0) + (killed and RU.fam_kill or RU.fam_wipe))
    end
  end
  for i = 1, #ids do
    for j = i + 1, #ids do
      local k = bondKey(ids[i], ids[j])
      local e = st.bonds[k]
      if not e then e = { v10 = 0, week = 0 }; st.bonds[k] = e end
      local add = math.max(0, math.min(RU.chem_pull, RU.chem_week - e.week, RU.chem_cap - e.v10))
      e.v10 = e.v10 + add; e.week = e.week + add
    end
  end
end
function G.famAvg(st, ids, boss)
  if #ids == 0 then return 0 end
  local s = 0
  for i = 1, #ids do local c = byId(st, ids[i]) s = s + ((c and c.fam10[boss]) or 0) end
  return s / #ids / 10
end
function G.cohesion(st, ids)
  local s, n = 0, 0
  for i = 1, #ids do for j = i + 1, #ids do s = s + G.bond(st, ids[i], ids[j]); n = n + 1 end end
  return (n > 0) and (s / n / 10) or 0
end
-- Heroic score this week (design doc 11): +1,000 a kill, -150 a wipe, -50 per benched raider, +5 per round under 20.
function G.heroicScore(st) return G.rankedScore(st, "heroic") end
function G.rankedScore(st, mode)
  local log = G.RankedLog(st)
  local runs, total = log[mode] or {}, 0
  for _, fights in pairs(runs) do total = total + G.RunScore(mode, fights) end
  if next(runs) or mode ~= "heroic" then return total end
  local sc = st.score  -- a save from before engine 14, in the middle of a week
  local benched = 0
  for i = 1, #st.roster do if st.roster[i].benched then benched = benched + 1 end end
  return sc.kills * 1000 - sc.wipes * 150 - benched * 50 + sc.rounds * 5
end

-- ---------------------------------------------------------------- attunements (design doc 10.7, Phase 4)
-- Classic-style chains attune the guild once; every character then needs one catch-up dungeon run (being in a
-- dungeon party or a keystone) before their first ranked pull. Steps complete in order from normal play, except
-- the talking steps, which are a button in the Journal. Permanent.
G.ATTUNE = {
  molten = { name = "The Molten Bore", steps = {
    { id = "scarlet", text = "Clear a Scarlet Monotony keystone", ev = "key", dungeon = "scarlet" },
    { id = "shard", text = "Recover a Core Shard from a keystone of +3 or higher", ev = "key", min = 3 },
    { id = "dwarf", text = "Hand the Core Shard to the nervous dwarf at the dig site", ev = "talk", say = "\"Is it warm? It's warm. Oh no. Thank you. Go. GO.\"" },
    { id = "magmadad", text = "Defeat Magmadad on Normal", ev = "kill", boss = "magmadad", mode = "normal" },
  } },
  onyxiety = { name = "Onyxiety's Lair", steps = {
    { id = "letter", text = "Get a forged letter of introduction: clear any keystone", ev = "key" },
    { id = "disguise", text = "Put together a disguise: 3 dungeon runs", ev = "dungeon", need = 3 },
    { id = "amulet", text = "Earn The Calming Amulet: defeat Ragnaroast on Normal", ev = "kill", boss = "ragnaroast", mode = "normal" },
    { id = "talk", text = "Talk your way past the dragon's receptionist", ev = "talk", say = "\"She's in a meeting. With herself. About you. Fine, go in. Quietly.\"" },
    { id = "key5", text = "Prove yourself in a keystone of +5 or higher", ev = "key", min = 5 },
    { id = "fight", text = "Win the fight in Scarlet Monotony: a Scarlet keystone", ev = "key", dungeon = "scarlet" },
  } },
}
G.ATTUNE_ORDER = { "molten", "onyxiety" }
function G.attuned(st, chain)
  local a = st.attune and st.attune[chain]
  if not a then return true end   -- saves from before attunements: treat as attuned
  return a.done
end
-- Moves the chains on: ev = "key" (info.dungeon, info.level), "dungeon", "kill" (info.boss, info.mode) or "talk" (info.chain).
local function attuneEvent(st, ev, info)
  local done = {}
  for _, id in ipairs(G.ATTUNE_ORDER) do
    local a = st.attune and st.attune[id]
    if a and not a.done then
      local step = G.ATTUNE[id].steps[a.step]
      local ok = step.ev == ev
      if ok and step.dungeon and info.dungeon ~= step.dungeon then ok = false end
      if ok and step.min and (info.level or 0) < step.min then ok = false end
      if ok and step.boss and (info.boss ~= step.boss or info.mode ~= step.mode) then ok = false end
      if ok and ev == "talk" and info.chain ~= id then ok = false end
      if ok then
        a.got = a.got + 1
        if a.got >= (step.need or 1) then
          a.step = a.step + 1; a.got = 0
          done[#done + 1] = { chain = id, text = step.text, say = step.say }
          if a.step > #G.ATTUNE[id].steps then a.done = true; done[#done].finished = G.ATTUNE[id].name end
        end
      end
    end
  end
  return done
end
G.attuneEvent = attuneEvent
function G.AttuneTalk(st, chain) return attuneEvent(st, "talk", { chain = chain }) end
local function catchUp(st, ids) for _, id in ipairs(ids) do local c = byId(st, id) if c then c.caught = true end end end

-- ---------------------------------------------------------------- availability and prep
function G.unlocked(st, boss, mode)
  if boss == "onyxiety" then
    -- Her own attunement; Normal any week, Heroic and Mythic once she's died on the mode below.
    if not G.attuned(st, "onyxiety") or not st.progress.onyxiety then return false end
    local p = st.progress.onyxiety
    if mode == "normal" then return true end
    if mode == "heroic" then return p.normalKills > 0 end
    return (p.heroicKills or 0) > 0 and st.mythicEnded ~= st.week
  end
  local i = G.BOSS[boss].index
  local function pr(id) local p = st.progress[id] return p end
  if mode == "normal" then return i == 1 or pr(G.BOSSES[i - 1].id).normalKills > 0 end
  -- Heroic: the Molten Bore attunement and a Normal clear (Ragnaroast down), then in order each week.
  if not G.attuned(st, "molten") or pr("ragnaroast").normalKills == 0 then return false end
  if mode == "heroic" then return i == 1 or pr(G.BOSSES[i - 1].id).heroicWeek end
  -- Mythic: Heroic Ragnaroast down at least once, the run not ended this week, then in order.
  if (pr("ragnaroast").heroicKills or 0) == 0 or st.mythicEnded == st.week then return false end
  return i == 1 or pr(G.BOSSES[i - 1].id).mythicWeek
end
function G.heroicOpen(st) return st.progress.ragnaroast.normalKills > 0 and G.attuned(st, "molten") end
function G.mythicOpen(st) return G.heroicOpen(st) and (st.progress.ragnaroast.heroicKills or 0) > 0 end

local function sortedBy(list, key)  -- stable and runtime-independent: ties broken by id
  local t = {}
  for i = 1, #list do t[i] = list[i] end
  table.sort(t, function(a, b) local ka, kb = key(a), key(b) if ka ~= kb then return ka > kb end return a.id < b.id end)
  return t
end
function G.DefaultPrep(st, boss, mode)
  local avail = filter(st.roster, function(c) return not (ranked(mode) and c.benched) and not G.isAway(st, c.id) end)
  local function pickRole(r, n)
    local l = sortedBy(filter(avail, function(c) return G.role(c.cls, c.spec) == r end), G.gearLevel)
    local out = {} for i = 1, math.min(n, #l) do out[i] = l[i] end return out
  end
  local chosen = {}
  local function add(c) if #chosen < 10 and not contains(chosen, c) then chosen[#chosen + 1] = c end end
  local t, h = pickRole("tank", 2), pickRole("healer", 3)
  for i = 1, #t do add(t[i]) end
  for i = 1, #h do add(h[i]) end
  local dps = sortedBy(filter(avail, function(c) return G.role(c.cls, c.spec) == "damage" end), G.gearLevel)
  for i = 1, #dps do add(dps[i]) end
  for i = 1, #avail do add(avail[i]) end
  local prep = { boss = boss, mode = mode, ids = {}, zones = {}, tactic = "spread", cons = { food = false, elixirs = false, flasks = false },
    potions = {}, fireOn = {}, buffs = {} }
  for i = 1, #chosen do
    local c = chosen[i]
    prep.ids[i] = c.id; prep.zones[K(c.id)] = G.defaultZone(c); prep.fireOn[K(c.id)] = 0
  end
  local last = st.lastPrep[boss .. ":" .. mode]
  if last then prep.tactic = last.tactic; prep.cons = copy(last.cons) end
  return prep
end
function G.PrepCost(st, prep)
  local hasMage = false
  for i = 1, #prep.ids do local c = byId(st, prep.ids[i]) if c and c.cls == "mage" then hasMage = true end end
  local g, items = 0, {}
  local E = G.ECON
  if prep.cons.food then local p = hasMage and 0 or E.cauldron.food; g = g + p; items[#items + 1] = { "Food cauldron" .. (hasMage and " (the mage made the table)" or ""), p } end
  if prep.cons.elixirs then g = g + E.cauldron.elixirs; items[#items + 1] = { "Elixir cauldron", E.cauldron.elixirs } end
  local ev = G.PrepEvent(st, prep)
  local flaskCost = (ev and ev.id == "flasks") and E.cauldron.flasks * 2 or E.cauldron.flasks
  if prep.cons.flasks then g = g + flaskCost; items[#items + 1] = { "Flask cauldron" .. (flaskCost > E.cauldron.flasks and " (forgot them: double)" or ""), flaskCost } end
  if ev and ev.choice == "pay" and ev.payGold then g = g + ev.payGold; items[#items + 1] = { ev.payLabel, ev.payGold } end
  local pots = 0
  for i = 1, #prep.ids do if prep.potions[K(prep.ids[i])] then pots = pots + 1 end end
  if pots > 0 then g = g + pots * E.potion; items[#items + 1] = { pots .. " Fire Protection Potion" .. ((pots > 1) and "s" or ""), pots * E.potion } end
  for i = 1, #G.WB_ORDER do
    local b = G.WB_ORDER[i]
    if prep.buffs[b] and not st.buffs[b] then g = g + E.worldBuff; items[#items + 1] = { G.WB[b], E.worldBuff } end
  end
  return { gold = g, items = items }
end
-- Someone may have quit since the plan was made; on Heroic, whoever died is benched and the raid pulls again
-- with whoever is left (design doc 4.5), so benched raiders leave the plan.
function G.CleanPrep(st, prep)
  prep.ids = filter(prep.ids, function(id) local c = byId(st, id) return c ~= nil and not (ranked(prep.mode) and c.benched) end)
  return prep
end
function G.Problems(st, prep)
  G.CleanPrep(st, prep)
  local out = {}
  local p = st.progress[prep.boss]
  if ranked(prep.mode) and G.inPractice(st) then
    out[#out + 1] = "Practice week: Heroic and Mythic wait for the server's weekly reset."
  end
  if not G.unlocked(st, prep.boss, prep.mode) then
    local why = "Locked: kill the boss before it first."
    if prep.boss == "onyxiety" and not G.attuned(st, "onyxiety") then why = "Locked: finish the Onyxiety's Lair attunement first (Journal)."
    elseif prep.boss == "onyxiety" then why = "Locked: kill her on the mode below first."
    elseif ranked(prep.mode) and not G.attuned(st, "molten") then why = "Locked: finish the Molten Bore attunement first (Journal)."
    elseif prep.mode == "heroic" and p and st.progress.ragnaroast.normalKills == 0 then why = "Locked: clear Normal (Ragnaroast) first."
    elseif prep.mode == "mythic" and st.mythicEnded == st.week then why = "The Mythic run ended this week: everyone died. Next week."
    elseif prep.mode == "mythic" and (st.progress.ragnaroast.heroicKills or 0) == 0 then why = "Locked: kill Ragnaroast on Heroic first." end
    out[#out + 1] = why
  end
  if ranked(prep.mode) and p[prep.mode .. "Week"] then out[#out + 1] = G.BOSS[prep.boss].name .. " is already dead on " .. G.MODES[prep.mode].label .. " this week. The lockout resets next week." end
  if ranked(prep.mode) and #prep.ids > 0 then
    local need = prep.mode == "mythic" and G.ECON.mythicGear or G.ECON.heroicGear
    if G.avgGear(st, prep.ids) < need then out[#out + 1] = "Average gear level " .. G.avgGear(st, prep.ids) .. ": " .. G.MODES[prep.mode].label .. " needs " .. need .. "." end
    for i = 1, #prep.ids do
      local c = byId(st, prep.ids[i])
      if c and not c.caught then out[#out + 1] = c.name .. " needs a catch-up dungeon run before ranked raids."; break end
    end
  end
  if #prep.ids < 1 then out[#out + 1] = "Pick at least one raider." end
  if #prep.ids > 10 then out[#out + 1] = "Raids take 10." end
  for i = 1, #prep.ids do
    if G.isAway(st, prep.ids[i]) then out[#out + 1] = byId(st, prep.ids[i]).name .. " is out on dungeon runs." end
  end
  if #prep.ids > 0 and avgLevel(st, prep.ids) < G.LEVEL.raidGate then
    out[#out + 1] = "Average level " .. avgLevel(st, prep.ids) .. ": raids need " .. G.LEVEL.raidGate .. ". Level up in dungeons first."
  end
  if #prep.ids > 0 and G.avgGear(st, prep.ids) < G.LEVEL.gearGate then
    out[#out + 1] = "Average gear level " .. G.avgGear(st, prep.ids) .. ": raids need " .. G.LEVEL.gearGate .. ". Dungeons at level 60 drop gear level 46-56."
  end
  if ranked(prep.mode) then
    for i = 1, #prep.ids do local c = byId(st, prep.ids[i]) if c and c.benched then out[#out + 1] = "A benched raider can't come to " .. G.MODES[prep.mode].label .. " this week."; break end end
  end
  local cost = G.PrepCost(st, prep).gold
  if cost > st.gold then out[#out + 1] = "Not enough gold for this prep (" .. cost .. " needed)." end
  return out
end
function G.Warnings(st, prep)
  local w = {}
  local t, h = 0, 0
  for i = 1, #prep.ids do
    local c = byId(st, prep.ids[i])
    local r = G.role(c.cls, c.spec)
    if r == "tank" then t = t + 1 elseif r == "healer" then h = h + 1 end
  end
  if #prep.ids < 10 then w[#w + 1] = "Only " .. #prep.ids .. " raiders. You can pull, but it's hard." end
  if t < 2 then w[#w + 1] = (t == 0) and "No tank. Bold." or "Only one tank." end
  if h < 2 then w[#w + 1] = (h == 0) and "No healers." or "Only one healer." end
  for i = 1, #prep.ids do
    local c = byId(st, prep.ids[i])
    local z = prep.zones[K(c.id)]
    if G.isMeleeSpec(c) and z ~= "melee" then w[#w + 1] = c.name .. " fights in melee but stands in " .. z .. ": half damage." end
    if G.role(c.cls, c.spec) == "tank" and z ~= "front" then w[#w + 1] = c.name .. " is a tank outside Front: half damage, and the boss may not stay on them." end
  end
  return w
end

local function seedFor(st, prep)
  if ranked(prep.mode) then
    local run = G.RankedLog(st)[prep.mode][G.raidOf(prep.boss)] or {}
    return G.RankedSeed(G.WeekOf(st), G.BOSS[prep.boss].index, prep.mode, #run)
  end
  local h = (st.seed % 100000) * 7 + st.week * 131 + (G.BOSS[prep.boss].index - 1) * 17 + ((prep.mode == "heroic") and 5 or ((prep.mode == "mythic") and 11 or 0)) + st.pulls * 977
  return (h % 2147483646) + 1
end
local function buildInput(st, prep, seed)
  local raid = {}
  for i = 1, #prep.ids do
    local c = byId(st, prep.ids[i])
    local gl = G.gearLevel(c)
    if prep.mode == "heroic" then gl = math.min(G.ECON.heroicBand[2], math.max(G.ECON.heroicBand[1], gl)) end  -- the ranked band
    if prep.mode == "mythic" then gl = math.min(G.ECON.mythicBand[2], math.max(G.ECON.mythicBand[1], gl)) end
    local tr = {}
    for k = 1, math.min(2, #c.traits) do tr[k] = c.traits[k] end
    raid[i] = { name = c.name, class = c.cls, spec = c.spec, zone = prep.zones[K(c.id)], potion = prep.potions[K(c.id)] and true or false,
      firegear = math.min(c.fire, prep.fireOn[K(c.id)] or 0), skill = floor(c.skill10 / 10), fam = floor((c.fam10[prep.boss] or 0) / 10), gl = gl,
      traits = tr, morale = c.morale, new = (st.week - c.joined) < 2, looted = c.looted and true or false }
  end
  local pairs_ = {}
  for i = 1, #prep.ids do
    for j = i + 1, #prep.ids do
      local v = floor(G.bond(st, prep.ids[i], prep.ids[j]) / 10)
      if v > 0 then pairs_[#pairs_ + 1] = { a = i, b = j, v = v } end
    end
  end
  local buffs = {}
  for i = 1, #G.WB_ORDER do local b = G.WB_ORDER[i] buffs[b] = (st.buffs[b] or prep.buffs[b]) and true or false end
  local tactic2 = nil
  if prep.tactic2 and prep.mode == "normal" and st.hall and (st.hall.warroom or 0) > 0 and prep.tactic2 ~= prep.tactic then tactic2 = prep.tactic2 end
  return { boss = prep.boss, mode = prep.mode, seed = seed, tactic = prep.tactic, tactic2 = tactic2, gl = 60, consumables = copy(prep.cons), buffs = buffs, raid = raid, pairs = pairs_ }
end

-- A compact, JSON-friendly copy of an engine result (the shape prototype/api.lua uses).
function G.Summary(r, frames)
  local ev, raid, fr = {}, {}, {}
  for i = 1, #r.events do local e = r.events[i] ev[i] = { r = e.round, c = e.code, a = e.a, b = e.b, t = e.text } end
  for i = 1, #r.raid do local p = r.raid[i] raid[i] = { name = p.name, hp = p.hp, maxhp = p.maxhp, alive = p.alive, role = p.role, mana = p.mana, dealt = p.dealt, healed = p.healed } end
  for i = 1, #(frames or {}) do local f = frames[i] local h = {} for j = 1, #f.hp do h[j] = f.hp[j] end fr[i] = { b = f.boss, w = f.away, a = f.adds, h = h } end
  return { result = r.result, rounds = r.rounds, checksum = r.checksum, engine = r.engine, bossHp = r.boss_hp, bossMax = r.boss_maxhp,
    survivors = r.survivors, events = ev, raid = raid, frames = fr }
end

local function facts(prep, input, s)
  local deathsBy, deaths, tankDeaths = {}, 0, 0
  local revives, bombZone, firstIntern, joined = 0, 0, nil, nil
  local feared, breathed = 0, 0
  for i = 1, #s.events do
    local e = s.events[i]
    if e.c == 31 then
      deaths = deaths + 1; deathsBy[e.b] = (deathsBy[e.b] or 0) + 1
      if s.raid[e.a] and s.raid[e.a].role == "tank" then tankDeaths = tankDeaths + 1 end
    end
    if e.c == 65 and e.b == 0 then revives = revives + 1 end
    if e.c == 62 and e.b > 1 then bombZone = bombZone + 1 end
    if e.c == 63 and not firstIntern then firstIntern = e end
    if e.c == 64 and not joined then joined = e end
    if e.c == 82 and e.b == 0 then feared = feared + 1 end
    if e.c == 84 then breathed = breathed + e.a end
  end
  local healers, decurser, fireGear, fearWard = 0, false, 0, false
  for i = 1, #input.raid do
    local c = input.raid[i]
    if G.role(c.class, c.spec) == "healer" then healers = healers + 1 end
    if c.class == "mage" or c.class == "druid" then decurser = true end
    if c.class == "priest" or c.class == "shaman" then fearWard = true end
    fireGear = fireGear + (c.firegear or 0)
  end
  return { result = s.result, tactic = prep.tactic, mode = prep.mode, cons = prep.cons, deaths = deaths, tankDeaths = tankDeaths, healers = healers,
    revives = revives, bombZone = bombZone, feared = feared, breathed = breathed, fearWard = fearWard, bombDeaths = deathsBy[62] or 0, decurser = decurser, volleyDeaths = deathsBy[67] or 0,
    internRounds = joined and (joined.r - 1) or (firstIntern and s.rounds or 0),
    fireDeaths = (deathsBy[23] or 0) + (deathsBy[25] or 0) + (deathsBy[26] or 0), fireGear = fireGear,
    bossPct = round(100 * s.bossHp / s.bossMax) }
end
-- "{revives}" is the number; "{revives|time}" is the number with its noun, "1 time" or "2 times"
-- ("person" becomes "people").
local PLURAL = { person = "people" }
local function fill(t, f)
  return (string.gsub(t, "{(%w+)|?(%a*)}", function(k, noun)
    local v = f[k]
    if noun == "" then return tostring(v) end
    return tostring(v) .. " " .. ((v == 1) and noun or (PLURAL[noun] or (noun .. "s")))
  end))
end
local function lessonFor(st, prep, f, onKill)
  -- On a kill only the boss's own lessons count ("you won, but..."), so Normal teaches even when it goes well.
  local list = {}
  for _, l in ipairs(G.LESSONS[prep.boss] or {}) do if not (onKill and l.id == "dps") then list[#list + 1] = l end end
  if not onKill then for _, l in ipairs(GENERIC) do list[#list + 1] = l end end
  local L
  for i = 1, #list do if list[i].test(f) then L = list[i]; break end end
  if not L then return nil end
  local key = prep.boss .. ":" .. L.id
  local seen = (st.lessons[key] or 0) + 1
  st.lessons[key] = seen
  -- Wipes on this lesson are counted on their own: kill notes ("you won, but...") never count toward the answer.
  st.lessonWipes = st.lessonWipes or {}
  st.lessonTier = st.lessonTier or {}
  if not onKill then st.lessonWipes[key] = (st.lessonWipes[key] or 0) + 1 end
  local wipes = st.lessonWipes[key] or 0
  local fam = G.famAvg(st, prep.ids, prep.boss)
  -- Tier: whichever is further along, how often this lesson came up or how well the raid knows the boss.
  local bySeen = (seen >= 4) and 2 or ((seen >= 2) and 1 or 0)
  local byFam = (fam >= 6) and 2 or ((fam >= 3) and 1 or 0)
  local tier = math.min(2, math.max(bySeen, byFam))
  -- The answer itself waits until the raid has wiped on this lesson twice, however well it knows the boss
  -- and however many kill notes it has seen (gate check 6). The journal and prep keep the furthest step shown.
  if tier == 2 and wipes < 2 then tier = 1 end
  if tier > (st.lessonTier[key] or -1) then st.lessonTier[key] = tier end
  return { id = L.id, tier = tier, text = fill(L.t[tier + 1], f), seen = seen, wipes = wipes,
    next = (tier == 0) and "More will make sense as your raid learns this fight." or ((tier == 1) and "Your raid is close to working it out." or "") }
end

local function makeItem(st, boss, mode)
  local slot = pick(st, { "weapon", "armor", "trinket" })
  local band = (mode == "mythic") and G.ECON.mythicLoot or ((mode == "heroic") and G.ECON.heroicLoot or G.ECON.normalLoot)
  local it = { name = pick(st, G.BOSS[boss].loot[slot]), slot = slot, lvl = rrange(st, band[1], band[2]), q = "epic", from = G.BOSS[boss].name .. " (" .. G.MODES[mode].label .. ")" }
  if slot == "armor" then it.type = pick(st, { "plate", "mail", "leather", "cloth" }) end
  return it
end
local function suggest(st, item, ids)
  local best, gain = nil, 0
  for i = 1, #ids do
    local c = byId(st, ids[i])
    if c and G.canWear(c, item) then
      local g = item.lvl - G.slotLvl(c, item.slot)
      if g > gain then gain = g; best = c.id end
    end
  end
  if best then return best, gain end
  return "sell", 0
end
function G.SuggestFor(st, item) return (suggest(st, item, item.eligible or {})) end

local function journalFind(st, boss, s)
  local j = st.journal[boss]
  if not j then j = {}; st.journal[boss] = j end
  local found = {}
  for _, a in ipairs(G.BOSS[boss].abilities) do
    if not j[a.id] then
      for i = 1, #s.events do
        local e = s.events[i]
        if contains(a.codes, e.c) and (a.b == nil or e.b == a.b) then j[a.id] = st.week; found[#found + 1] = a.name; break end
      end
    end
  end
  return found
end

local function dismissFree(st, id)  -- quitting: no gold back, bonds gone
  st.roster = filter(st.roster, function(x) return x.id ~= id end)
  local drop = {}
  for k in pairs(st.bonds) do
    local a, b = string.match(k, "^(%d+)|(%d+)$")
    if tonumber(a) == id or tonumber(b) == id then drop[#drop + 1] = k end
  end
  for i = 1, #drop do st.bonds[drop[i]] = nil end
end

-- ---------------------------------------------------------------- the pull
-- Runs the pull through the engine and applies everything that follows. Returns `out` (or { error = ... }).
-- Two Hours of Trash (design doc 6.1, decided 2026-11-19): one quick gauntlet before the first boss of each
-- lockout, in every mode. It costs a cauldron round (the food cauldron's price) and 2 morale, except for
-- anyone with AFK on Trash, and drops a piece of trash loot; sometimes a Fire Whelp piece for someone who has room.
G.TRASH = { cost = 10, morale = 2, fireChance = 30, item = { 48, 56 } }
function G.Trash(st, prep)
  st.trash = st.trash or {}
  if prep.boss ~= G.BOSSES[1].id or st.trash[prep.mode] == st.week then return nil end
  st.trash[prep.mode] = st.week
  local T = G.TRASH
  local out = { cost = math.min(st.gold, T.cost), skipped = {}, tired = 0 }
  st.gold = st.gold - out.cost
  for _, id in ipairs(prep.ids) do
    local c = byId(st, id)
    if contains(c.traits, "afk_on_trash") then out.skipped[#out.skipped + 1] = c.name
    else moraleAdd(c, -T.morale, "trash"); out.tired = out.tired + 1 end
  end
  local slot = pick(st, { "weapon", "armor", "trinket" })
  local names = { weapon = { "Trash-Mob Cleaver" }, armor = { "Gauntlet-Worn Pauldrons" }, trinket = { "Two-Hour Hourglass" } }
  local it = { name = names[slot][1], slot = slot, lvl = rrange(st, T.item[1], T.item[2]), q = "uncommon", from = "Two Hours of Trash" }
  if slot == "armor" then it.type = pick(st, { "plate", "mail", "leather", "cloth" }) end
  it.eligible = copy(prep.ids); it.assign = suggest(st, it, it.eligible)
  st.pending[#st.pending + 1] = it; out.item = it
  if rint(st, 100) <= T.fireChance then
    for _, id in ipairs(prep.ids) do
      local c = byId(st, id)
      if c.fire < 2 then c.fire = c.fire + 1; out.fire = c.name; break end
    end
  end
  return out
end
-- ---------------------------------------------------------------- events (design doc 9, decided 2026-11-19)
-- About one Normal pull in three gets an event, picked by the seed, so the same guild sees the same events.
-- Each offers a choice; if nobody chooses, the free option happens. Ranked pulls have none (fair boards).
G.EVENTS = {
  disconnect = { name = "Raid Leader Disconnected", text = "No tactic card this pull.", pay = 60, payLabel = "Someone else calls it",
    options = { { "pay", "Someone else calls it (60 g)" }, { "ride", "Pull without a card" } } },
  flasks = { name = "Forgot the Flasks", text = "Flasks cost double this pull.", options = { { "ride", "Fine, buy or skip them" } } },
  tank = { name = "The Tank Pulled Already", text = "{n} pulls on cooldown: healers start at 60% mana.", options = { { "bench", "Bench {n} for this pull" }, { "ride", "Let it ride" } } },
  drama = { name = "Discord Drama", text = "Morale is low and Discord is loud.", pay = 100, payLabel = "Team bonding night",
    options = { { "pay", "Team bonding night (100 g, +10 morale)" }, { "ride", "Ignore it (-5 morale for the raid)" } } },
  mage = { name = "The Mage Table", text = "{n} put out food for everyone. Free food this pull.", options = { { "ride", "Thanks, mage" } } },
}
function G.PrepEvent(st, prep)
  if prep.mode ~= "normal" then return nil end
  local ev = st.event
  if ev and ev.pull == st.pulls and ev.boss == prep.boss then return ev end
  if sideRoll(st, st.pulls * 41 + st.week * 7, 100) >= 33 then st.event = { pull = st.pulls, boss = prep.boss, none = true } return nil end
  local cands = { "disconnect", "flasks" }
  local tank, mage, low = nil, nil, false
  for _, id in ipairs(prep.ids) do
    local c = byId(st, id)
    if c then
      if G.role(c.cls, c.spec) == "tank" and contains(c.traits, "pulls_on_cooldown") then tank = tank or c end
      if c.cls == "mage" then mage = mage or c end
      if c.morale < 40 then low = true end
    end
  end
  if tank then cands[#cands + 1] = "tank" end
  if mage then cands[#cands + 1] = "mage" end
  if low then cands[#cands + 1] = "drama" end
  local id = cands[1 + sideRoll(st, st.pulls * 17 + 3, #cands)]
  local E = G.EVENTS[id]
  local who = (id == "tank" and tank) or (id == "mage" and mage) or nil
  st.event = { pull = st.pulls, boss = prep.boss, id = id, name = E.name, text = (string.gsub(E.text, "{n}", who and who.name or "")),
    who = who and who.id, payGold = E.pay, payLabel = E.payLabel, options = {}, choice = nil }
  for i, o in ipairs(E.options) do st.event.options[i] = { o[1], (string.gsub(o[2], "{n}", who and who.name or "")) } end
  return st.event
end
function G.ChooseEvent(st, choice) if st.event and st.event.id then st.event.choice = choice end return st.event end
-- Applies this pull's event to the prep before the fight; returns it for the results.
local function applyEvent(st, prep)
  local ev = st.event
  if not ev or ev.pull ~= st.pulls or ev.boss ~= prep.boss or not ev.id then return nil end
  local ch = ev.choice or "ride"
  if ev.id == "disconnect" and ch == "ride" then prep.tactic = "none"; prep.tactic2 = nil end
  if ev.id == "tank" and ch == "bench" then prep.ids = filter(prep.ids, function(x) return x ~= ev.who end) end
  if ev.id == "drama" then
    for _, id in ipairs(prep.ids) do local c = byId(st, id) if c then moraleAdd(c, ch == "pay" and 10 or -5, "discord drama") end end
  end
  return { name = ev.name, choice = ch }
end

function G.Pull(st, prep)
  G.CleanPrep(st, prep)
  local bad = G.Problems(st, prep)
  if #bad > 0 then return { error = bad[1] } end
  local cost = G.PrepCost(st, prep)
  st.gold = st.gold - cost.gold
  for _, b in ipairs(G.WB_ORDER) do if prep.buffs[b] then st.buffs[b] = true end end
  local trash = G.Trash(st, prep)
  -- An event changes this pull only (no card, a benched tank): work on a copy so the plan on screen keeps its card.
  local plan = prep
  prep = copy(prep)
  local event = applyEvent(st, prep)
  local seed = seedFor(st, prep)
  st.pulls = st.pulls + 1
  local input = buildInput(st, prep, seed)
  local frames = {}
  local run = copy(input); run.frames = frames
  local s = G.Summary(ns.Simulate(run), frames)
  local killed = s.result == "kill"
  local p = st.progress[prep.boss]
  local E = G.ECON
  local out = { boss = prep.boss, mode = prep.mode, result = s.result, run = s, input = input, seed = seed, spent = cost.gold,
    gold = 0, dkp = 0, loot = {}, benched = {}, repair = 0, quit = {}, morale = {}, trash = trash, event = event }
  p.pulls = p.pulls + 1
  if killed and G.inPractice(st) then
    p.normalKills = p.normalKills + 1; out.practice = true
  elseif killed then
    if prep.mode == "normal" then
      if not p.normalWeek then
        p.normalWeek = true; out.gold = out.gold + E.normalFirst.gold; out.dkp = out.dkp + E.normalFirst.dkp
        out.loot = { makeItem(st, prep.boss, "normal"), makeItem(st, prep.boss, "normal") }; out.lockout = true
      else
        out.gold = out.gold + E.normalReclear; out.reclear = true
      end
      p.normalKills = p.normalKills + 1
    elseif prep.mode == "heroic" then
      out.gold = out.gold + E.heroicKill.gold; out.dkp = out.dkp + E.heroicKill.dkp
      out.loot = { makeItem(st, prep.boss, "heroic"), makeItem(st, prep.boss, "heroic") }
      p.heroicKills = p.heroicKills + 1; p.heroicWeek = true
      st.score.kills = st.score.kills + 1; st.score.rounds = st.score.rounds + math.max(0, 20 - s.rounds)
    else
      out.gold = out.gold + E.mythicKill.gold; out.dkp = out.dkp + E.mythicKill.dkp
      out.loot = { makeItem(st, prep.boss, "mythic"), makeItem(st, prep.boss, "mythic") }
      p.mythicKills = (p.mythicKills or 0) + 1; p.mythicWeek = true
      st.mscore = st.mscore or { kills = 0, wipes = 0, rounds = 0 }
      st.mscore.kills = st.mscore.kills + 1; st.mscore.rounds = st.mscore.rounds + math.max(0, 20 - s.rounds)
    end
  else
    p.wipes = p.wipes + 1
    if prep.mode == "heroic" then p.heroicWipes = p.heroicWipes + 1; st.score.wipes = st.score.wipes + 1 end
    if prep.mode == "mythic" then
      p.mythicWipes = (p.mythicWipes or 0) + 1
      st.mscore = st.mscore or { kills = 0, wipes = 0, rounds = 0 }; st.mscore.wipes = st.mscore.wipes + 1
      -- A full wipe ends the Mythic run for the week (design doc 5).
      local alive = 0
      for i = 1, #s.raid do if s.raid[i].alive then alive = alive + 1 end end
      if alive == 0 then st.mythicEnded = st.week; out.runEnded = true end
    end
  end
  -- Repairs: 1 gold per 5 gear levels per death, x1.5 on a wipe. The first wipe per boss each week is free (learning path).
  local dead = {}
  for i = 1, #s.raid do if not s.raid[i].alive then dead[#dead + 1] = prep.ids[i] end end
  local rep = 0
  for i = 1, #dead do rep = rep + round(G.gearLevel(byId(st, dead[i])) / 5) end
  if not killed then rep = round(rep * 1.5) end
  local freeKey = prep.boss .. ":" .. prep.mode
  if not killed and not st.freeWipe[freeKey] then st.freeWipe[freeKey] = true; out.repairWaived = rep; rep = 0 end
  out.repair = rep
  st.gold = math.max(0, st.gold - rep)
  if not killed then
    for _, b in ipairs(G.WB_ORDER) do if st.buffs[b] then out.buffsLost = true end end
    st.buffs = {}
  end
  -- Heroic and Mythic: whoever died is benched for the rest of the lockout (design doc 4.5).
  if ranked(prep.mode) then
    for i = 1, #dead do local c = byId(st, dead[i]) c.benched = true; out.benched[#out.benched + 1] = c.name end
  end
  st.gold = st.gold + out.gold; st.dkp = st.dkp + out.dkp
  -- Getting better.
  local beforeSkill, beforeFam = 0, 0
  for i = 1, #prep.ids do local c = byId(st, prep.ids[i]) beforeSkill = beforeSkill + c.skill10; beforeFam = beforeFam + (c.fam10[prep.boss] or 0) end
  local cohBefore = G.cohesion(st, prep.ids)
  afterPull(st, prep.ids, prep.boss, killed)
  local afterSkill, afterFam, counted = 0, 0, false
  for i = 1, #prep.ids do
    local c = byId(st, prep.ids[i])
    afterSkill = afterSkill + c.skill10; afterFam = afterFam + (c.fam10[prep.boss] or 0)
    if (c.pulls[prep.boss] or 0) <= R().counted_pulls then counted = true end
  end
  local n = #prep.ids
  out.growth = { skill = (afterSkill - beforeSkill) / n / 10, fam = (afterFam - beforeFam) / n / 10, chem = G.cohesion(st, prep.ids) - cohBefore, counted = counted }
  -- Morale and guild traits (design doc 4.4).
  local ml = out.morale
  local inRaid = {}
  for i = 1, #prep.ids do inRaid[i] = byId(st, prep.ids[i]) end
  for _, c in ipairs(inRaid) do  -- only the first few wipes on a boss each week sting
    if killed then moraleAdd(c, G.MORALE.kill, "kill", ml)
    elseif (c.pulls[prep.boss] or 0) <= G.MORALE.wipesCounted then moraleAdd(c, -G.MORALE.wipe, "wipe", ml) end
  end
  if ranked(prep.mode) then for i = 1, #dead do moraleAdd(byId(st, dead[i]), -G.MORALE.benched, "benched", ml) end end
  local backseat = false
  for _, c in ipairs(inRaid) do if contains(c.traits, "backseat_raid_leader") then backseat = true end end
  if backseat then for _, c in ipairs(inRaid) do if not contains(c.traits, "backseat_raid_leader") then moraleAdd(c, -2, "backseat raid leading", ml) end end end
  for _, c in ipairs(inRaid) do
    if contains(c.traits, "gear_score_elitist") then
      local below = 0
      for _, x in ipairs(inRaid) do if x ~= c and G.gearLevel(x) < G.gearLevel(c) then below = below + 1 end end
      if below > 0 then moraleAdd(c, -below, "carrying " .. below .. " undergeared raiders", ml) end
    end
  end
  if not killed then
    for _, c in ipairs(inRaid) do
      if contains(c.traits, "rage_quitter") and rint(st, 100) <= 10 then out.quit[#out.quit + 1] = c.name; dismissFree(st, c.id) end
    end
  end
  out.levels = awardXP(st, prep.ids, killed and G.LEVEL.xp.kill or G.LEVEL.xp.wipe)
  local deaths = 0
  for i = 1, #s.raid do if not s.raid[i].alive then deaths = deaths + 1 end end
  out.quests = questEvent(st, "pull", { ids = prep.ids, flasks = prep.cons.flasks })
  if killed then for _, q in ipairs(questEvent(st, "kill", { ids = prep.ids, tactic = prep.tactic, deaths = deaths })) do out.quests[#out.quests + 1] = q end end
  out.attune = killed and attuneEvent(st, "kill", { boss = prep.boss, mode = prep.mode }) or {}
  for _, a in ipairs(out.attune) do if a.finished then G.Achieve(st, "attuned") end end
  out.achievements = G.pullAchievements(st, prep, out, s)
  out.found = journalFind(st, prep.boss, s)
  out.facts = facts(prep, input, s)
  if not killed then out.lesson = lessonFor(st, prep, out.facts, false); out.joke = pick(st, G.BOSS[prep.boss].jokes)
  elseif out.facts.deaths >= 2 or prep.tactic ~= G.BOSS[prep.boss].card then out.note = lessonFor(st, prep, out.facts, true) end
  for _, it in ipairs(out.loot) do
    it.eligible = {}
    for i = 1, #prep.ids do it.eligible[i] = prep.ids[i] end
    it.assign = suggest(st, it, prep.ids)
    st.pending[#st.pending + 1] = it
  end
  st.lastPrep[prep.boss .. ":" .. prep.mode] = { tactic = plan.tactic, cons = copy(plan.cons) }
  st.lastPull = { input = input, prep = copy(prep), result = s.result, bossPct = round(100 * s.bossHp / s.bossMax) }
  -- History keeps the replay record (inputs plus result), never the log: playback rebuilds it (engine/replay.lua).
  local rec = ns.Replay and ns.Replay.Encode(input, { result = s.result, rounds = s.rounds, checksum = s.checksum, engine = s.engine }) or nil
  out.record = rec
  if ranked(prep.mode) and rec then
    local log = G.RankedLog(st)
    local raidId = G.raidOf(prep.boss)
    log[prep.mode][raidId] = log[prep.mode][raidId] or {}
    local dead = {}
    for i = 1, #s.raid do if not s.raid[i].alive then dead[#dead + 1] = input.raid[i].name end end
    local run = log[prep.mode][raidId]
    run[#run + 1] = { boss = prep.boss, result = s.result, rounds = s.rounds, dead = dead, rec = rec }
  end
  table.insert(st.history, 1, { week = st.week, boss = prep.boss, mode = prep.mode, result = s.result, rounds = s.rounds, tactic = prep.tactic, record = rec })
  while #st.history > 40 do table.remove(st.history) end
  return out
end

-- Replay: the exact same pull with one change, no rewards (learning path). Once per boss per week, from the first wipe.
function G.ReplayInfo(st)
  local lp = st.lastPull
  if not lp or lp.result == "kill" then return { ok = false } end
  local used = st.replays[lp.prep.boss .. ":" .. st.week]
  return { ok = not used, used = used and true or false, fam = G.famAvg(st, lp.prep.ids, lp.prep.boss) }
end
function G.Replay(st, card)
  if not G.ReplayInfo(st).ok then return { error = "Replay isn't available." } end
  st.replays[st.lastPull.prep.boss .. ":" .. st.week] = true
  local input = copy(st.lastPull.input)
  input.tactic = card
  local frames = {}
  input.frames = frames
  local s = G.Summary(ns.Simulate(input), frames)
  input.frames = nil
  return { run = s, input = input, card = card }
end

-- Watch an old pull again from its record: the fight is run again and checked against its checksum.
function G.Rebuild(rec)
  local r, input = ns.Replay.Verify(rec, true)
  if not r then return { error = input } end
  local frames = input.frames
  return { run = G.Summary(r, frames), input = input }
end

-- ---------------------------------------------------------------- loot, dungeons, roster
function G.Assign(st, item, to)
  if to == "bank" then
    local where = G.Stash(st, item)
    return item.name .. (where == "bank" and " goes into the Guild Bank." or where == "mail" and " goes to the mailbox (the bank is full)." or " sold: the bank and mailbox are full.")
  end
  if to == "sell" then st.gold = st.gold + G.sellValue(item); return item.name .. " sold for " .. G.sellValue(item) .. " gold." end
  local c = byId(st, tonumber(to))
  if not c or not G.canWear(c, item) then return "Can't equip that." end
  local note = ""
  local group = {}
  for _, id in ipairs(item.eligible or {}) do local x = byId(st, id) if x then group[#group + 1] = x end end
  -- Needs on Everything: someone else in the pull grabs it first.
  for _, x in ipairs(group) do
    if x ~= c and contains(x.traits, "needs_on_everything") and G.canWear(x, item) and rint(st, 1000) <= 150 then
      note = " " .. x.name .. " rolled Need on it first. Of course they did."; c = x; break
    end
  end
  -- Loot drama: 10% per item, twice as often with a Discord Lawyer around.
  local lawyer = false
  for _, x in ipairs(group) do if contains(x.traits, "discord_lawyer") then lawyer = true end end
  if rint(st, 100) <= (lawyer and 20 or 10) then
    local others = filter(group, function(x) return x ~= c and G.canWear(x, item) end)
    if #others > 0 then
      local o = others[rint(st, #others)]
      moraleAdd(o, -5, "loot drama")
      st.dramas = (st.dramas or 0) + 1
      st.dramaWeek = (st.dramaWeek or 0) + 1
      if st.dramas >= 5 then G.Achieve(st, "drama5") end
      note = note .. " Loot drama in Discord: " .. o.name .. " is upset (-5 morale)."
    end
  end
  moraleAdd(c, G.MORALE.loot, "loot")
  -- Main-Spec Loot Only: upset when someone else gets gear they could have used. A batch (an expedition's
  -- loot) counts once per character, not once per item (Director, 2026-11-28).
  for _, x in ipairs(group) do
    if x ~= c and contains(x.traits, "main_spec_loot_only") and G.canWear(x, item) and item.lvl > G.slotLvl(x, item.slot) then
      local once = item.batch and st.batchHits and st.batchHits[item.batch]
      if not (once and once[K(x.id)]) then
        moraleAdd(x, -3, "someone else got gear")
        if item.batch then st.batchHits = st.batchHits or {}; st.batchHits[item.batch] = st.batchHits[item.batch] or {}; st.batchHits[item.batch][K(x.id)] = true end
      end
    end
  end
  if contains(c.traits, "main_character") then
    c.looted = true
    for _, x in ipairs(group) do if x ~= c and G.canWear(x, item) and item.lvl > G.slotLvl(x, item.slot) then moraleAdd(x, -2, "wanted it") end end
  end
  local old = c.gear[item.slot]
  c.gear[item.slot] = { name = item.name, slot = item.slot, type = item.type, lvl = item.lvl, q = item.q }
  return c.name .. " equips " .. item.name .. " (" .. old.lvl .. " to " .. item.lvl .. ")." .. note
end
-- Loot waiting for a decision. Boss loot goes to someone who was in the pull (Bind on Pickup).
function G.AssignPending(st, i, to)
  local it = st.pending[i]
  if not it then return "" end
  local msg = G.Assign(st, it, to)
  if msg ~= "Can't equip that." then table.remove(st.pending, i) end
  return msg
end
-- The party for a quick dungeon: the five lowest-level raiders (then the lowest geared), so the whole roster levels and gears.
function G.DungeonParty(st)
  local l = {}
  for i = 1, #st.roster do if not G.isAway(st, st.roster[i].id) then l[#l + 1] = st.roster[i] end end
  table.sort(l, function(a, b)
    if G.level(a) ~= G.level(b) then return G.level(a) < G.level(b) end
    if G.gearLevel(a) ~= G.gearLevel(b) then return G.gearLevel(a) < G.gearLevel(b) end
    return a.id < b.id
  end)
  local ids = {}
  for i = 1, math.min(5, #l) do ids[i] = l[i].id end
  return ids
end
-- Dungeons are unlimited (design doc 2). Gold and gear scale with the party's level: about 5 gold at level 15.
-- scale (per mille, default 1000) is how much of a full dungeon this run is worth: an expedition run takes 30
-- seconds where a dungeon was priced at 5 minutes, so it brings a share of the gold, the experience and the drops.
function G.Dungeon(st, ids, scale, noItems)
  scale = scale or 1000
  ids = ids or G.DungeonParty(st)
  if #ids < 1 then return { error = "Pick a party." } end
  local D = G.ECON.dungeon
  local L = avgLevel(st, ids)
  local gold = rrange(st, D.gold[1], D.gold[2])
  if L < G.LEVEL.cap then gold = math.max(1, round(gold * math.max(10, (L - 10) * 2) / 100)) end
  if scale < 1000 then gold = math.max(1, round(gold * scale / 1000)) end
  st.gold = st.gold + gold
  st.dungeonRuns = (st.dungeonRuns or 0) + 1
  local out = { gold = gold, party = ids }
  out.levels = awardXP(st, ids, round(G.LEVEL.xp.dungeon * scale / 1000))
  if sideRoll(st, st.dungeonRuns, floor(100000 / scale)) < G.ECON.tomeChance then st.tomes = (st.tomes or 0) + 1; out.tome = true end
  -- Three bosses, one item each (design doc 8): two green, the last boss blue. Party only, sized to its level.
  local names = { weapon = { "Scarlet Monotony Mace", "Deadlines Pickaxe", "Ratchet's Wrench" }, armor = { "Robes of the Monotonous", "Gnomeregret Hand-me-downs", "Smoky Jerkin" },
    trinket = { "Lucky Coin", "Murloc Fin Charm", "Bent Spoon of Insight" } }
  local lo, hi = gearFor(L, D.itemLvl[1], D.itemLvl[2])
  out.items = {}
  for boss = 1, 3 do
   if not noItems and (scale >= 1000 or rint(st, 1000) <= scale) then
    local slot = pick(st, { "weapon", "armor", "trinket" })
    local rare = boss == 3
    local it = { name = pick(st, names[slot]), slot = slot, lvl = rrange(st, rare and lo or math.max(1, lo - 3), rare and hi or math.max(1, hi - 3)),
      q = rare and "rare" or "uncommon", from = "Dungeon" }
    if slot == "armor" then it.type = pick(st, { "plate", "mail", "leather", "cloth" }) end
    it.eligible = {}
    for i = 1, #ids do it.eligible[i] = ids[i] end
    it.assign = suggest(st, it, it.eligible)
    -- About 1 in 8 dungeon drops is Bind on Equip: it can wait in the Guild Bank (design doc 4.3).
    if sideRoll(st, (st.dungeonRuns or 0) * 3 + boss, G.BANK.boeChance) == 0 then it.boe = true end
    out.items[#out.items + 1] = it
    st.pending[#st.pending + 1] = it
   end
  end
  out.item = out.items[#out.items]
  out.quests = questEvent(st, "dungeon", { ids = ids })
  for _, id in ipairs(ids) do local c = byId(st, id) if c and G.level(c) >= G.LEVEL.cap then c.caught = true end end
  out.attune = attuneEvent(st, "dungeon", {})
  return out
end
-- ---------------------------------------------------------------- days and daily quests
-- Daily quests (design doc 2, decided 2026-11-19): three small goals a day that complete on their own during
-- normal play, picked from the pool by the day, each 30 gold (less at low level) and 2 DKP. They're a nudge to
-- try something different, never extra steps. Raid goals only show up once the roster can raid.
G.QUESTS = {
  { id = "dungeon", text = "Clear a dungeon", ev = "dungeon", giver = "Gryphon master: \"Fly them somewhere useful for once.\"" },
  { id = "dungeon3", text = "Clear 3 dungeons", ev = "dungeon", need = 3, giver = "Innkeeper: \"Three runs and the first round is on me.\"" },
  { id = "party", text = "Clear a dungeon with a %s in the party", ev = "dungeon", cls = true, giver = "Class trainer: \"Take one of mine along. They need the practice.\"" },
  { id = "kill", text = "Kill a raid boss", ev = "kill", raid = true, giver = "Raid leader: \"Just one boss. One. I believe in you. Mostly.\"" },
  { id = "card", text = "Kill a raid boss on %s", ev = "kill", card = true, raid = true, giver = "Strategist: \"Use the card I said. No, the other one.\"" },
  { id = "clean", text = "Kill a raid boss with nobody dead", ev = "kill", raid = true, giver = "Spirit healer: \"I would like one evening off.\"" },
  { id = "flasks", text = "Pull with the flask cauldron", ev = "pull", raid = true, giver = "Alchemist: \"My flasks do not drink themselves.\"" },
}
local function canRaid(st) return avgLevel(st) >= G.LEVEL.raidGate end
function G.RollQuests(st)
  st.quests = {}
  local pool = {}
  for _, q in ipairs(G.QUESTS) do if not q.raid or canRaid(st) then pool[#pool + 1] = q end end
  local used = {}
  for k = 1, math.min(G.ECON.quest.perDay, #pool) do
    local i = 1 + sideRoll(st, (st.days or 0) * 13 + k * 101, #pool)
    while used[i] do i = (i % #pool) + 1 end
    used[i] = true
    local q = pool[i]
    local qq = { id = q.id, ev = q.ev, need = q.need or 1, got = 0, done = false, text = q.text, giver = q.giver }
    if q.cls then
      local present = {}
      for _, c in ipairs(st.roster) do if not contains(present, c.cls) then present[#present + 1] = c.cls end end
      table.sort(present)
      qq.cls = present[1 + sideRoll(st, (st.days or 0) * 7 + k, #present)]
      qq.text = string.format(q.text, G.CLASS_NAMES[qq.cls] or qq.cls)
    end
    if q.card then
      qq.card = G.CARD_ORDER[1 + sideRoll(st, (st.days or 0) * 5 + k, #G.CARD_ORDER)]
      qq.text = string.format(q.text, G.CARDS[qq.card])
    end
    st.quests[k] = qq
  end
end
-- Called by the activities: ev is "dungeon", "pull" or "kill"; info carries what a quest may check.
questEvent = function(st, ev, info)
  local done = {}
  local L = avgLevel(st)
  for _, q in ipairs(st.quests or {}) do
    if not q.done and q.ev == ev then
      local ok = true
      if q.cls then ok = false for _, id in ipairs(info.ids or {}) do local c = byId(st, id) if c and c.cls == q.cls then ok = true end end end
      if q.card and info.tactic ~= q.card then ok = false end
      if q.id == "clean" and (info.deaths or 1) > 0 then ok = false end
      if q.id == "flasks" and not info.flasks then ok = false end
      if ok then
        q.got = q.got + 1
        if q.got >= q.need then
          q.done = true
          local gold = G.ECON.quest.gold
          if L < G.LEVEL.cap then gold = math.max(1, round(gold * math.max(10, (L - 10) * 2) / 100)) end
          st.gold = st.gold + gold; st.dkp = st.dkp + G.ECON.quest.dkp
          done[#done + 1] = { text = q.text, gold = gold, dkp = G.ECON.quest.dkp }
        end
      end
    end
  end
  return done
end
-- A new day (the addon calls this at the daily reset): new quests, the tavern refreshes, rerolls go back to 25 gold.
function G.NewDay(st)
  st.days = (st.days or 0) + 1
  G.mailTick(st)
  st.rerolls = 0
  rollTavern(st); G.RollQuests(st)
end

-- ---------------------------------------------------------------- expeditions: "Send them out" (Director, 2026-11-28)
-- Instead of clicking dungeons one at a time, a party of up to 5 goes out for 1, 5 or 10 runs. Each run takes
-- real time (30 seconds); the party is away until they're back. On return everything resolves at once: gold, XP,
-- quests, and one handout of the loot. Junk is sold on the way home; only upgrades come back, each already
-- matched to the party member it helps most. `now` is passed in (the addon's clock, a bot's virtual clock),
-- so the rules stay deterministic.
-- A run is 30 seconds (Director, 2026-11-28) and worth scale/1000 of a dungeon, so an hour of runs earns what an
-- hour of dungeons was priced at (Tuning, season bot, 2026-11-28).
G.EXPEDITION = { secPerRun = 30, runs = { 1, 5, 10 }, scale = 60 }
function G.isAway(st, id)
  local e = st.expedition
  if not e then return false end
  return contains(e.ids, id)
end
function G.SendOut(st, ids, runs, now)
  if st.expedition then return { error = "A party is already out." } end
  if #ids < 1 or #ids > 5 then return { error = "Send 1 to 5 characters." } end
  runs = math.max(1, math.min(10, runs or 1))
  st.expedition = { ids = copy(ids), runs = runs, start = now, done = now + runs * G.EXPEDITION.secPerRun, batch = (st.dungeonRuns or 0) + 1 }
  return { done = st.expedition.done, runs = runs }
end
function G.ExpeditionLeft(st, now)
  local e = st.expedition
  if not e then return nil end
  return math.max(0, e.done - now)
end
-- Brings the party back if their time is up. Returns nil while they're still out.
function G.Return(st, now, force)
  local e = st.expedition
  if not e or (now < e.done and not force) then return nil end
  st.expedition = nil
  local first = #st.pending + 1
  local out = { runs = e.runs, gold = 0, levels = {}, quests = {}, tomes = 0, sold = 0, soldGold = 0, items = {},
    line = G.BACK_LINES[1 + ((e.batch or 1) - 1) % #G.BACK_LINES] }
  local ups = {}
  out.log = {}
  for r = 1, e.runs do
    local o = G.Dungeon(st, e.ids, G.EXPEDITION.scale, true)
    out.log[r] = o.gold or 0
    out.gold = out.gold + (o.gold or 0)
    for _, q in ipairs(o.quests or {}) do out.quests[#out.quests + 1] = q end
    for _, u in ipairs(o.levels or {}) do
      local seen = ups[K(u.id)]
      if seen then seen.to = u.to else ups[K(u.id)] = { id = u.id, name = u.name, from = u.from, to = u.to }; out.levels[#out.levels + 1] = ups[K(u.id)] end
    end
    if o.tome then out.tomes = out.tomes + 1 end
  end
  -- The batch chest (Beta polish, 2026-11-29): one guaranteed drop per 10 runs (fewer runs: that share of a
  -- chance), made for whoever in the party has the weakest piece, in that slot. It replaces each run's small
  -- chance of a drop, so a batch always brings something worth handing out.
  local chests = floor(e.runs / 10)
  if e.runs % 10 > 0 and rint(st, 10) <= e.runs % 10 then chests = chests + 1 end
  local L = avgLevel(st, e.ids)
  local lo, hi = gearFor(L, G.ECON.dungeon.itemLvl[1], G.ECON.dungeon.itemLvl[2])
  local NAMES = { weapon = { "Deadlines Pickaxe", "Ratchet's Wrench", "Scarlet Monotony Mace" }, armor = { "Gnomeregret Hand-me-downs", "Smoky Jerkin", "Robes of the Monotonous" },
    trinket = { "Lucky Coin", "Murloc Fin Charm", "Bent Spoon of Insight" } }
  local taken = {}
  for _ = 1, chests do
    local who, slot, low
    for _, id in ipairs(e.ids) do
      local c = byId(st, id)
      for _, sl in ipairs({ "weapon", "armor", "trinket" }) do
        if c and not taken[K(id) .. sl] and (not low or G.slotLvl(c, sl) < low) then who, slot, low = c, sl, G.slotLvl(c, sl) end
      end
    end
    if who then
      taken[K(who.id) .. slot] = true
      local it = { name = pick(st, NAMES[slot]), slot = slot, lvl = rrange(st, lo, hi), q = "rare", from = "Dungeon", chest = true, eligible = {} }
      if slot == "armor" then it.type = G.ARMOR[who.cls] end
      for i = 1, #e.ids do it.eligible[i] = e.ids[i] end
      if sideRoll(st, (st.dungeonRuns or 0) * 3 + 7, G.BANK.boeChance) == 0 then it.boe = true end
      st.pending[#st.pending + 1] = it
    end
  end
  -- The loot: best first, each to whoever it helps most, against the gear they'll have after the earlier picks.
  local items = {}
  for i = #st.pending, first, -1 do items[#items + 1] = table.remove(st.pending, i) end
  table.sort(items, function(a, b) if a.lvl ~= b.lvl then return a.lvl > b.lvl end return a.name < b.name end)
  local virt = {}
  local function vg(c, slot) local k = K(c.id) .. slot return virt[k] or G.slotLvl(c, slot) end
  for _, it in ipairs(items) do
    local best, gain = nil, 0
    for _, id in ipairs(e.ids) do
      local c = byId(st, id)
      if c and G.canWear(c, it) and it.lvl - vg(c, it.slot) > gain then best = c; gain = it.lvl - vg(c, it.slot) end
    end
    if best then
      virt[K(best.id) .. it.slot] = it.lvl
      it.assign = best.id; it.batch = e.batch
      st.pending[#st.pending + 1] = it; out.items[#out.items + 1] = it
    elseif it.boe and st.bank then
      local where = G.Stash(st, it)
      if where == "sold" then out.sold = out.sold + 1; out.soldGold = out.soldGold + G.sellValue(it)
      else out.banked = (out.banked or 0) + 1 end
    else
      out.sold = out.sold + 1; out.soldGold = out.soldGold + G.sellValue(it); st.gold = st.gold + G.sellValue(it)
    end
  end
  st.lastExpedition = { runs = out.runs, gold = out.gold, soldGold = out.soldGold, sold = out.sold, levels = #out.levels, items = #out.items }
  return out
end
-- Hands out every waiting item to its suggested owner (one click for a whole batch).
function G.AssignAll(st)
  local msgs = {}
  while #st.pending > 0 do
    local it = st.pending[1]
    local m = G.AssignPending(st, 1, it.assign or G.SuggestFor(st, it))
    if m == "Can't equip that." then m = G.AssignPending(st, 1, "sell") end  -- the owner has left: sell it
    msgs[#msgs + 1] = m
  end
  return msgs
end
-- What a handout would do, for the loot window (no randomness used): the recipient's morale, who else minds,
-- and the chances that a Need roller or loot drama gets involved.
function G.LootPreview(st, item, to)
  local out = { effects = {}, risks = {} }
  if to == "sell" then out.effects[1] = { text = "Sold for " .. G.sellValue(item) .. " gold", good = true } return out end
  local c = byId(st, tonumber(to))
  if not c then return out end
  out.effects[#out.effects + 1] = { text = c.name .. " +" .. G.MORALE.loot .. " morale (" .. c.gear[item.slot].lvl .. " to " .. item.lvl .. ")", good = true }
  local lawyer = false
  for _, id in ipairs(item.eligible or {}) do
    local x = byId(st, id)
    if x and x ~= c then
      local wants = G.canWear(x, item) and item.lvl > G.slotLvl(x, item.slot)
      if contains(x.traits, "discord_lawyer") then lawyer = true end
      if contains(x.traits, "main_spec_loot_only") and wants then
        local once = item.batch and st.batchHits and st.batchHits[item.batch] and st.batchHits[item.batch][K(x.id)]
        if not once then out.effects[#out.effects + 1] = { text = x.name .. " -3 morale (Main-Spec Loot Only)", good = false } end
      end
      if contains(c.traits, "main_character") and wants then out.effects[#out.effects + 1] = { text = x.name .. " -2 morale (wanted it; " .. c.name .. " is the Main Character)", good = false } end
      if contains(x.traits, "needs_on_everything") and G.canWear(x, item) then out.risks[#out.risks + 1] = x.name .. " may roll Need first (15%)" end
    end
  end
  if contains(c.traits, "discord_lawyer") then lawyer = true end
  out.risks[#out.risks + 1] = "Loot drama " .. (lawyer and "20%" or "10%") .. (lawyer and " (Discord Lawyer present)" or "")
  return out
end

-- ---------------------------------------------------------------- keystones (design doc 7, engine 11)
G.DUNGEONS = {
  { id = "deadlines", name = "The Deadlines", bosses = { "foreman_overtime", "captain_greenscreen", "van_grief" } },
  { id = "gnomeregret", name = "Gnomeregret", bosses = { "grubbish", "electro_executioner", "thermostatt" } },
  { id = "scarlet", name = "Scarlet Monotony", bosses = { "lockedin", "arcanist_donut", "moanraine" } },
}
-- What each dungeon boss says when it goes down, or when the party does (Narrative, #45).
G.DUNGEON_LINES = {
  foreman_overtime = { kill = "\"Clocking out. Finally.\"", wipe = "\"Back to work. That includes the dead ones.\"" },
  captain_greenscreen = { kill = "\"Cut! That's a wrap...\"", wipe = "\"We'll fix it in post.\"" },
  van_grief = { kill = "\"The treasure is... in the ship. Bye.\"", wipe = "\"Nobody challenges the Brotherhood. Except you, again.\"" },
  grubbish = { kill = "\"Grubbish... is garbage now.\"", wipe = "\"Finders keepers!\"" },
  electro_executioner = { kill = "\"Shutting down. Please do not unplug me.\"", wipe = "\"Have you tried turning your raid off and on again?\"" },
  thermostatt = { kill = "\"Who touched the thermostat?\"", wipe = "\"It's 18 degrees in here and it stays 18 degrees.\"" },
  lockedin = { kill = "\"Release the hounds! Hounds? Hello?\"", wipe = "\"Good boys. Very good boys.\"" },
  arcanist_donut = { kill = "\"I only wanted the sprinkles...\"", wipe = "\"Arcane power! And a glaze.\"" },
  moanraine = { kill = "\"Whitemayo! Raise me! ...Whitemayo?\"", wipe = "\"Arise, my champion. Again. Please.\"" },
}
-- The party coming home from an expedition (Narrative, #45): one line per batch, picked by the batch number.
G.BACK_LINES = {
  "A bit singed and very pleased with themselves.",
  "Someone is wearing a new hat and won't say where it came from.",
  "The tank wants to talk about the healer. Later.",
  "They brought stories nobody asked for.",
  "No regrets, one missing boot.",
  "The rogue swears the chest was empty when he found it.",
}
G.AFFIX_BASE = { "fortified", "tyrannical" }
G.AFFIX_WEEKLY = { "peer_pressure", "tilted", "floor_is_lava", "orbs", "bleeding_edge", "lag_spike", "summoning_stone" }
G.AFFIX_TEXT = {
  fortified = { "Fortified Trash", "Non-boss enemies have 30% more health." },
  tyrannical = { "Tyrannical Raid Leader", "Bosses have 30% more health; kills give +10 morale." },
  peer_pressure = { "Peer Pressure", "When an enemy dies, the rest of its pack hits 10% harder." },
  tilted = { "Tilted", "Enemies below 30% health deal 50% more damage." },
  floor_is_lava = { "Floor Is Lava", "The Ranged zone takes ground damage every round. Stands in Fire doubles it." },
  orbs = { "Orbs Nobody Kills", "Every 3 rounds an orb appears; if it isn't killed by the next round, everyone takes damage." },
  bleeding_edge = { "Bleeding Edge", "Anyone below 90% health bleeds until healed to full." },
  lag_spike = { "Lag Spike", "One random character skips the first round." },
  summoning_stone = { "Summoning Stone Broken", "Without a warlock, one character arrives two rounds late." },
}
G.KEY = { start = 2, maxRounds = 60, gold = 45, goldPer = 5, dkp = 5, dkpWeek = 70, item = { 50, 62 } }
-- This week's pair, the same for every guild with the same weekly seed (design doc 2).
function G.WeekAffixes(st)
  return G.AffixesFor(G.WeekOf(st))
end
function G.AffixesFor(w)
  return { G.AFFIX_BASE[1 + (w % 2)], G.AFFIX_WEEKLY[1 + mix(G.WeekSeed(w) + 977.0) % #G.AFFIX_WEEKLY] }
end
local function keyState(st)
  st.keystone = st.keystone or { level = G.KEY.start, best = 0, dkpWeek = 0, dungeon = 1 }
  return st.keystone
end
function G.KeystoneInfo(st) local k = keyState(st) return { level = k.level, best = k.best, dkpWeek = k.dkpWeek, dungeon = k.dungeon, affixes = G.WeekAffixes(st) } end
-- The default party: the best-geared tank and healer, then the three best-geared damage dealers, all level 60.
function G.KeystonePrep(st, dungeon)
  local k = keyState(st)
  dungeon = dungeon or k.dungeon
  local avail = filter(st.roster, function(c) return G.level(c) >= G.LEVEL.cap and not G.isAway(st, c.id) end)
  local function best(r, n)
    local l = sortedBy(filter(avail, function(c) return G.role(c.cls, c.spec) == r end), G.gearLevel)
    local out = {} for i = 1, math.min(n, #l) do out[i] = l[i] end return out
  end
  local chosen = {}
  for _, l in ipairs({ best("tank", 1), best("healer", 1), best("damage", 3) }) do for _, c in ipairs(l) do chosen[#chosen + 1] = c end end
  local prep = { dungeon = dungeon, boss = G.DUNGEONS[dungeon].bosses[1], mode = "keystone", ids = {}, zones = {}, tactic = "spread",
    cons = { food = false, elixirs = false, flasks = false }, potions = {}, fireOn = {}, buffs = {} }
  for i, c in ipairs(chosen) do prep.ids[i] = c.id; prep.zones[K(c.id)] = G.defaultZone(c); prep.fireOn[K(c.id)] = 0 end
  return prep
end
function G.KeystoneProblems(st, prep)
  local out = {}
  if #prep.ids ~= 5 then out[#out + 1] = "Keystones take 5." end
  for i = 1, #prep.ids do
    local c = byId(st, prep.ids[i])
    if not c then out[#out + 1] = "Someone in the party has left." elseif G.level(c) < G.LEVEL.cap then out[#out + 1] = c.name .. " is level " .. G.level(c) .. ": keystones need 60." end
  end
  return out
end
-- Runs the key: three boss fights in a row with this week's affixes. A wipe, or more than 60 rounds in all,
-- fails it (decided 2026-11-19). Clear: the key goes up one level; fail: down one (never below 2).
function G.Keystone(st, prep)
  local probs = G.KeystoneProblems(st, prep)
  if #probs > 0 then return { error = probs[1] } end
  local k = keyState(st)
  local D = G.DUNGEONS[prep.dungeon]
  local affixes = G.WeekAffixes(st)
  local out = { dungeon = D.name, level = k.level, affixes = affixes, fights = {}, rounds = 0 }
  local ok = true
  if k.runsWeek ~= G.WeekOf(st) then k.runsWeek = G.WeekOf(st); k.runs = 0 end
  local n = k.runs or 0
  k.runs = n + 1
  for i, boss in ipairs(D.bosses) do
    local p = copy(prep); p.boss = boss
    local input = buildInput(st, p, G.KeySeed(G.WeekOf(st), prep.dungeon, k.level, i, n))
    input.mode = "keystone"; input.key = k.level; input.affixes = affixes
    local s = G.Summary(ns.Simulate(input))
    out.rounds = out.rounds + s.rounds
    local rec = ns.Replay and ns.Replay.Encode(input, { result = s.result, rounds = s.rounds, checksum = s.checksum, engine = s.engine }) or nil
    local ln = G.DUNGEON_LINES[boss] or {}
    out.fights[i] = { id = boss, boss = ns.Data.BOSSES[boss].name, result = s.result, rounds = s.rounds, survivors = s.survivors, checksum = s.checksum, rec = rec,
      line = (s.result == "kill") and ln.kill or ln.wipe }
    if s.result ~= "kill" then ok = false; break end
  end
  if ok and out.rounds > G.KEY.maxRounds then ok = false; out.timeout = true end
  out.result = ok and "clear" or "fail"
  out.levels = awardXP(st, prep.ids, ok and G.LEVEL.xp.dungeon or G.LEVEL.xp.wipe)
  if ok then
    out.gold = G.KEY.gold + G.KEY.goldPer * k.level; st.gold = st.gold + out.gold
    out.dkp = math.max(0, math.min(G.KEY.dkp, G.KEY.dkpWeek - k.dkpWeek)); k.dkpWeek = k.dkpWeek + out.dkp; st.dkp = st.dkp + out.dkp
    if affixes[1] == "tyrannical" then for i = 1, #prep.ids do local c = byId(st, prep.ids[i]) c.morale = math.min(100, c.morale + 10) end end
    local slot = pick(st, { "weapon", "armor", "trinket" })
    local names = { weapon = { "Key Ring of Smiting" }, armor = { "Timer-Proof Tabard" }, trinket = { "Pocket Hourglass" } }
    local lvl = math.min(G.KEY.item[2], G.KEY.item[1] + k.level)
    local it = { name = names[slot][1], slot = slot, lvl = lvl, q = "rare", from = D.name .. " +" .. k.level }
    if slot == "armor" then it.type = pick(st, { "plate", "mail", "leather", "cloth" }) end
    it.eligible = copy(prep.ids); it.assign = suggest(st, it, it.eligible)
    st.pending[#st.pending + 1] = it; out.item = it
    if k.level >= 10 then G.Achieve(st, "key10") end
    -- The keystone ladder (design doc 11): highest key cleared this season, then fewest rounds.
    local season = G.SeasonOf(G.WeekOf(st))
    local br = k.bestRun
    if not br or br.season ~= season or k.level > br.level or (k.level == br.level and out.rounds < br.rounds) then
      local recs = {}
      for i2, f in ipairs(out.fights) do recs[i2] = f.rec end
      k.bestRun = { season = season, week = G.WeekOf(st), level = k.level, rounds = out.rounds, dungeon = D.id, recs = recs, n = n }
      out.ladder = true
    end
    k.best = math.max(k.best, k.level); k.weekBest = math.max(k.weekBest or 0, k.level); k.level = k.level + 1
    out.quests = questEvent(st, "dungeon", { ids = prep.ids })
    catchUp(st, prep.ids)
    out.attune = attuneEvent(st, "key", { dungeon = D.id, level = out.level })
  else
    k.level = math.max(G.KEY.start, k.level - 1)
    out.quests = {}
  end
  out.next = k.level
  return out
end

-- ---------------------------------------------------------------- DKP store (design doc 8, decided 2026-11-19)
-- Pick a boss you have killed and a slot; you get that boss's item for the highest mode you have cleared on it.
function G.TokenLevel(st, boss)
  local p = st.progress[boss]
  if not p then return nil end
  if p.heroicKills > 0 then return round((G.ECON.heroicLoot[1] + G.ECON.heroicLoot[2]) / 2), "heroic" end
  if p.normalKills > 0 then return round((G.ECON.normalLoot[1] + G.ECON.normalLoot[2]) / 2), "normal" end
  return nil
end
function G.BuyToken(st, boss, slot, armorType)
  local lvl, mode = G.TokenLevel(st, boss)
  if not lvl then return { error = "Kill " .. G.BOSS[boss].name .. " first." } end
  local cost = G.ECON.tokens[slot]
  if not cost then return { error = "No such slot." } end
  if st.dkp < cost then return { error = "Not enough DKP (" .. cost .. " needed)." } end
  st.dkp = st.dkp - cost
  local it = { name = G.BOSS[boss].loot[slot][1], slot = slot, lvl = lvl, q = "epic", from = "DKP store: " .. G.BOSS[boss].name .. " (" .. G.MODES[mode].label .. ")" }
  if slot == "armor" then it.type = armorType or "plate" end
  it.eligible = {}
  for i = 1, #st.roster do it.eligible[i] = st.roster[i].id end
  it.assign = suggest(st, it, it.eligible)
  st.pending[#st.pending + 1] = it
  return { item = it, cost = cost }
end

function G.Hire(st, i)
  local o = st.tavern[i]
  if not o then return "Gone." end
  if #st.roster >= G.rosterMax(st) then return "Roster full (" .. G.rosterMax(st) .. "). Dismiss someone first." end
  if st.gold < o.price then return "Not enough gold." end
  st.gold = st.gold - o.price; o.joined = st.week; o.price = nil
  st.roster[#st.roster + 1] = o
  G.Codex(st, o)
  table.remove(st.tavern, i)
  return o.name .. " joins the guild."
end
function G.Reroll(st)
  local cost = G.ECON.reroll * (2 ^ st.rerolls)
  cost = floor(cost)
  if st.gold < cost then return "Not enough gold." end
  st.gold = st.gold - cost; st.rerolls = st.rerolls + 1
  rollTavern(st)
  return "New faces at the Tavern."
end
function G.RerollCost(st) return floor(G.ECON.reroll * (2 ^ st.rerolls)) end
function G.Dismiss(st, id)
  local c = byId(st, id)
  if not c then return "" end
  st.gold = st.gold + round(G.RARITY[c.rarity].cost * G.ECON.dismissBack / 100)
  dismissFree(st, id)
  return c.name .. " leaves the guild, and takes every friendship with them."
end
function G.BuyFire(st, id)
  local c = byId(st, id)
  if c.fire >= 2 then return "Two pieces is the limit." end
  if st.gold < G.ECON.fireGear then return "Not enough gold." end
  st.gold = st.gold - G.ECON.fireGear; c.fire = c.fire + 1
  return c.name .. " gets a Fire Whelp piece (" .. c.fire .. " of 2)."
end
function G.RespecCost(st, id)
  local c = byId(st, id)
  local steps = G.ECON.respecSteps
  if not c then return steps[1] end
  return steps[math.min(#steps, (c.respecs or 0) + 1)]
end
-- useTome: spend a Tome of Respec instead of gold; the price doesn't rise.
function G.Respec(st, id, spec, useTome)
  local c = byId(st, id)
  if not c then return "" end
  if spec == c.spec then return c.name .. " is already " .. G.specName(c.cls, spec) .. "." end
  local name = G.specName(c.cls, spec)
  if useTome then
    if (st.tomes or 0) < 1 then return "No Tome of Respec." end
    st.tomes = st.tomes - 1; c.spec = spec; c.respecWeek = st.week
    return c.name .. " is now " .. name .. " (Tome of Respec)."
  end
  local cost = G.RespecCost(st, id)
  if st.gold < cost then return "Not enough gold." end
  st.gold = st.gold - cost; c.spec = spec; c.respecWeek = st.week
  c.respecs = math.min(#G.ECON.respecSteps - 1, (c.respecs or 0) + 1)  -- the 5th price is the cap
  return c.name .. " is now " .. name .. " (" .. cost .. " gold)."
end

-- The weekly chest (decided 2026-11-19): at each reset, last week fills it. Your best keystone and your raid
-- kills each add a choice; pick one. About one week in ten it also offers a Tome of Respec.
G.CHEST = { keyBase = 52, keyCap = 62, normal = 60, heroic = 68, tomeChance = 10 }
local function fillChest(st)
  local C, choices = G.CHEST, {}
  local function add(name, lvl, from)
    local slot = pick(st, { "weapon", "armor", "trinket" })
    local it = { name = name, slot = slot, lvl = lvl, q = "epic", from = "Weekly chest: " .. from }
    if slot == "armor" then it.type = pick(st, { "plate", "mail", "leather", "cloth" }) end
    choices[#choices + 1] = it
  end
  local wb = st.keystone and st.keystone.weekBest or 0
  if wb > 0 then add("Vault-Fresh Keepsake", math.min(C.keyCap, C.keyBase + wb), "keystone +" .. wb) end
  local nk, hk = false, false
  for _, b in ipairs(G.BOSSES) do local p = st.progress[b.id] if p.normalWeek then nk = true end if p.heroicWeek then hk = true end end
  if nk then add("Lockout Leftovers", C.normal, "Normal kills") end
  if hk then add("Ranked Reward Ribbon", C.heroic, "Heroic kills") end
  if #choices == 0 then st.chest = nil return end
  st.chest = { week = st.week, items = choices, tome = sideRoll(st, st.week * 313, 100) < C.tomeChance }
end
-- Takes choice i from the chest (or "tome"): the item waits for a handout like any other loot.
function G.OpenChest(st, i)
  local ch = st.chest
  if not ch then return { error = "No chest this week." } end
  st.chest = nil
  if i == "tome" and ch.tome then st.tomes = (st.tomes or 0) + 1; return { tome = true } end
  local it = ch.items[tonumber(i)]
  if not it then return { error = "No such choice." } end
  it.eligible = {}
  for k = 1, #st.roster do it.eligible[k] = st.roster[k].id end
  it.assign = suggest(st, it, it.eligible)
  st.pending[#st.pending + 1] = it
  return { item = it }
end

-- Practice (Settings, Guild data): the raid lockouts reset now, but the week doesn't. Until the server's weekly
-- reset, kills pay no gold, DKP or loot, and Heroic and Mythic wait (ranked runs count by the server's week).
-- Nothing else resets: quests, the weekly chest, keystone DKP and morale keep the real week.
function G.PracticeReset(st)
  for _, b in ipairs(G.RAID_BOSSES) do
    local p = st.progress[b.id]
    if p then p.normalWeek = false end
  end
  -- Raiders keep this week's pull counts (they only learn from the first few pulls a week) and the week's free
  -- repairs stay used: practice is for trying cards, not for training faster.
  st.practice = G.WeekOf(st)
  return "Practice: Normal lockouts reset. Kills pay nothing until the server's weekly reset, and Heroic and Mythic wait for it."
end
function G.inPractice(st) return st.practice ~= nil and st.practice == G.WeekOf(st) end
function G.EndWeek(st)
  st.practice = nil
  fillChest(st)
  if st.score.kills > 0 or st.score.wipes > 0 then st.bestScore = math.max(st.bestScore, G.heroicScore(st)) end
  st.week = st.week + 1
  for _, c in ipairs(st.roster) do
    if (c.respecs or 0) > 0 and c.respecWeek ~= st.week - 1 then c.respecs = c.respecs - 1 end  -- a week without a respec
  end
  st.buffs = {}; st.freeWipe = {}
  local quits = {}
  local snapshot = {}
  for i = 1, #st.roster do snapshot[i] = st.roster[i] end
  for _, c in ipairs(snapshot) do
    if c.morale < G.MORALE.low and rint(st, 100) <= 50 then
      quits[#quits + 1] = c.name; dismissFree(st, c.id)
    elseif c.morale > G.MORALE.start then c.morale = c.morale - math.min(G.MORALE.drift, c.morale - G.MORALE.start)
    else c.morale = c.morale + math.min(G.MORALE.drift, G.MORALE.start - c.morale) end
  end
  for _, c in ipairs(st.roster) do c.benched = false; c.pulls = {}; c.looted = false end
  for _, e in pairs(st.bonds) do e.week = 0 end
  for _, b in ipairs(G.RAID_BOSSES) do
    local p = st.progress[b.id]
    if p then p.normalWeek = false; p.heroicWeek = false; p.heroicWipes = 0; p.mythicWeek = false; p.mythicWipes = 0 end
  end
  st.mscore = { kills = 0, wipes = 0, rounds = 0 }
  st.score = { kills = 0, wipes = 0, rounds = 0 }
  st.dramaWeek = 0
  if st.keystone then st.keystone.dkpWeek = 0; st.keystone.weekBest = 0 end
  G.NewDay(st)
  local msg = "Week " .. st.week .. ". Lockouts reset and benched raiders are back."
  if #quits > 0 then msg = msg .. " Morale got too low: " .. table.concat(quits, " and ") .. " left the guild." end
  st.news[#st.news + 1] = msg
  while #st.news > 20 do table.remove(st.news, 1) end
  return msg
end

-- ---------------------------------------------------------------- the guild hall (design doc 10.3, Phase 4)
-- Bought with DKP, permanent. Every building waits until the roster averages level 60 and has killed its first
-- Normal raid boss. The Guild Bank is a building too (design doc 4.3).
G.HALL = {
  { id = "barracks", name = "Barracks", text = "+5 roster slots", costs = { 90, 220 }, say = "Bunk beds. Everyone wants the top one." },
  { id = "tavern", name = "Tavern", text = "One more recruit on offer", costs = { 70, 180 }, say = "The Tavern opens. The ale is warm and the recruits are hopeful." },
  { id = "bank", name = "Guild Bank", text = "16 slots for spare gear and tomes, plus a 5-item mailbox", costs = { 150 }, say = "The Guild Bank opens. Rule one: no withdrawals for alts." },
  { id = "dummy", name = "Training Dummy", text = "Simulate a pull with no consequences, once a day", costs = { 130 }, say = "The Training Dummy is up. It has already outlived three tanks." },
  { id = "warroom", name = "War Room", text = "A second tactic card on Normal pulls; both work at 60%", costs = { 180 }, say = "The War Room is ready. There is a whiteboard. Nobody can find the markers." },
  { id = "trophy", name = "Trophy Hall", text = "Shows your best kills and titles to visiting guildies", costs = { 50 }, say = "The Trophy Hall opens. Most of the plaques are about wipes." },
}
G.HALL_BY = {}
for _, b in ipairs(G.HALL) do G.HALL_BY[b.id] = b end
function G.rosterMax(st) return G.ECON.rosterMax + 5 * ((st.hall and st.hall.barracks) or 0) end
-- The officer's note (Beta polish, guided first weeks): the one next thing worth doing, worked out from the
-- guild as it is, so it never needs ticking off. Each step opens one more system; nil once the guild knows its way.
-- Returns { id, text, page, args }.
function G.NextGoal(st)
  local everRanked = false
  for _, b in ipairs(G.RAID_BOSSES) do local p = st.progress[b.id] if p and ((p.heroicKills or 0) > 0 or (p.heroicWipes or 0) > 0) then everRanked = true end end
  local anyKill = false
  for _, b in ipairs(G.RAID_BOSSES) do local p = st.progress[b.id] if p and p.normalKills > 0 then anyKill = true end end
  local built = false
  for _, v in pairs(st.hall or {}) do if v > 0 then built = true end end
  local L = avgLevel(st)
  if #st.pending > 0 then return { id = "loot", text = "Loot is waiting. Hand it out: the best fit is already picked.", page = "Loot" } end
  if L < G.LEVEL.raidGate then
    return { id = "level", text = "Send a party on dungeon runs. They level fast and bring gear home (raids open at level " .. G.LEVEL.raidGate .. ").", page = "SendOut" }
  end
  if #st.roster < 10 then return { id = "hire", text = "A raid takes 10. Hire from the Tavern.", page = "Tavern" } end
  if not G.attuned(st, "molten") and not anyKill then
    return { id = "attune", text = "Read the Molten Bore attunement in the Journal: it opens Heroic later.", page = "Journal", args = { view = "attune" } }
  end
  if not anyKill then return { id = "pull", text = "Pull Magmadad on Normal. Pick a tactic card; the recap after a wipe says what went wrong.", page = "Hub" } end
  if (st.keystone == nil or (st.keystone.best or 0) == 0) and L >= G.LEVEL.cap then
    return { id = "key", text = "Try a keystone: five raiders, three dungeon bosses, 60 rounds on the clock.", page = "Keystone" }
  end
  if G.hallOpen(st) and not built then return { id = "hall", text = "The guild hall is open: spend DKP on it in the Guild tab.", page = "Guild" } end
  if G.heroicOpen(st) and not everRanked then
    return { id = "heroic", text = "Heroic is open. Every Heroic run posts to the guild's leaderboards (Boards tab).", page = "Hub" }
  end
  return nil
end
function G.hallOpen(st)
  local killed = false
  for _, b in ipairs(G.RAID_BOSSES) do local p = st.progress[b.id] if p and p.normalKills > 0 then killed = true end end
  return avgLevel(st) >= G.LEVEL.cap and killed
end
function G.HallCost(st, id)
  local b = G.HALL_BY[id]
  local lvl = (st.hall and st.hall[id]) or 0
  return b and b.costs[lvl + 1]
end
function G.Build(st, id)
  st.hall = st.hall or {}
  if not G.hallOpen(st) then return { error = "The hall opens when the roster averages level 60 and has a Normal raid kill." } end
  local cost = G.HallCost(st, id)
  if not cost then return { error = "Already fully built." } end
  if st.dkp < cost then return { error = "Not enough DKP (" .. cost .. " needed)." } end
  st.dkp = st.dkp - cost; st.hall[id] = (st.hall[id] or 0) + 1
  if id == "bank" then st.bank = st.bank or { items = {}, tabs = 1, mail = {} } end
  G.Achieve(st, "builder")
  st.news[#st.news + 1] = G.HALL_BY[id].say
  while #st.news > 20 do table.remove(st.news, 1) end
  return { built = G.HALL_BY[id].name, level = st.hall[id], say = G.HALL_BY[id].say }
end

-- ---------------------------------------------------------------- the Guild Bank and mailbox (design doc 4.3)
G.BANK = { tab = 16, tabs = 2, tab2Gold = 3500, mailMax = 5, boeChance = 8, mailDays = { common = 3, uncommon = 5, rare = 7, epic = 10 } }
function G.bankSlots(st) return st.bank and (G.BANK.tab * st.bank.tabs) or 0 end
function G.BuyTab(st)
  if not st.bank then return { error = "Build the Guild Bank first." } end
  if st.bank.tabs >= G.BANK.tabs then return { error = "Both tabs bought." } end
  if st.gold < G.BANK.tab2Gold then return { error = "Not enough gold (" .. G.BANK.tab2Gold .. " needed)." } end
  st.gold = st.gold - G.BANK.tab2Gold; st.bank.tabs = st.bank.tabs + 1
  return { tabs = st.bank.tabs }
end
-- Stores a Bind on Equip item: the bank if there's room, else the mailbox, else it sells.
function G.Stash(st, it)
  if not st.bank then st.gold = st.gold + G.sellValue(it); return "sold" end
  it.eligible = nil; it.assign = nil
  if #st.bank.items < G.bankSlots(st) then st.bank.items[#st.bank.items + 1] = it; return "bank" end
  if #st.bank.mail < G.BANK.mailMax then it.mailUntil = (st.days or 0) + (G.BANK.mailDays[it.q] or 5); st.bank.mail[#st.bank.mail + 1] = it; return "mail" end
  st.gold = st.gold + G.sellValue(it); return "sold"
end
-- Equips item i from the bank ("bank") or the mailbox ("mail") on a character; it binds then.
function G.FromBank(st, where, i, id)
  local list = st.bank and (where == "mail" and st.bank.mail or st.bank.items)
  local it = list and list[i]
  local c = byId(st, id)
  if not it or not c then return "Gone." end
  if not G.canWear(c, it) then return "Can't equip that." end
  table.remove(list, i)
  local old = c.gear[it.slot]
  c.gear[it.slot] = { name = it.name, slot = it.slot, type = it.type, lvl = it.lvl, q = it.q }
  return c.name .. " equips " .. it.name .. " (" .. old.lvl .. " to " .. it.lvl .. ")."
end
function G.SellFromBank(st, where, i)
  local list = st.bank and (where == "mail" and st.bank.mail or st.bank.items)
  local it = list and list[i]
  if not it then return "Gone." end
  table.remove(list, i); st.gold = st.gold + G.sellValue(it)
  return it.name .. " sold for " .. G.sellValue(it) .. " gold."
end
local function mailTick(st)
  if not st.bank then return end
  local keep = {}
  for _, it in ipairs(st.bank.mail) do
    if (st.days or 0) >= (it.mailUntil or 0) then st.gold = st.gold + G.sellValue(it) else keep[#keep + 1] = it end
  end
  st.bank.mail = keep
  -- anything that fits moves from the mailbox into the bank
  while #st.bank.mail > 0 and #st.bank.items < G.bankSlots(st) do st.bank.items[#st.bank.items + 1] = table.remove(st.bank.mail, 1) end
end
G.mailTick = mailTick

-- ---------------------------------------------------------------- codex, achievements and titles (design doc 10.4)
function G.Codex(st, c)
  st.codex = st.codex or { classes = {}, traits = {}, rarities = {} }
  st.codex.classes[c.cls] = true; st.codex.rarities[c.rarity] = true
  for _, t in ipairs(c.traits) do st.codex.traits[t] = true end
end
-- ---------------------------------------------------------------- gold sinks (Beta polish, 2026-11-29)
-- The season bot ended week 10 with about 30,000 gold and little to spend it on. Two things to buy, both
-- optional and both coming back:
-- Enchants: +1 level on one piece (kept small so the kill rates hold), 5 gold per item level (300 on a level 60 piece). A new piece in that slot
-- comes without it, so loot keeps the sink going.
G.ENCHANT = { levels = 1, perLevel = 5 }
function G.EnchantCost(c, slot) local it = c.gear[slot] return (it and not it.ench) and it.lvl * G.ENCHANT.perLevel or nil end
function G.Enchant(st, id, slot)
  local c = byId(st, id)
  if not c or not c.gear[slot] then return { error = "No such piece." } end
  local cost = G.EnchantCost(c, slot)
  if not cost then return { error = "Already enchanted." } end
  if st.gold < cost then return { error = "Not enough gold (" .. cost .. ")." } end
  st.gold = st.gold - cost; c.gear[slot].ench = true
  return { cost = cost, msg = c.name .. "'s " .. c.gear[slot].name .. " is enchanted (+" .. G.ENCHANT.levels .. ")." }
end
-- Guild party: once a week, 400 gold, everyone on the roster +10 morale.
G.PARTY = { cost = 400, morale = 10 }
function G.GuildParty(st)
  if st.partyWeek == st.week then return { error = "One party a week. The tavern is still cleaning up." } end
  if st.gold < G.PARTY.cost then return { error = "Not enough gold (" .. G.PARTY.cost .. ")." } end
  st.gold = st.gold - G.PARTY.cost; st.partyWeek = st.week
  for _, c in ipairs(st.roster) do c.morale = math.min(100, c.morale + G.PARTY.morale) end
  return { cost = G.PARTY.cost, msg = "Guild party! Everyone +" .. G.PARTY.morale .. " morale. Somebody brought a lute." }
end
-- Sweeten the deal: a recruit on offer rolls new traits, once each. A third of what they cost to hire, at least 100.
function G.SweetenCost(o) return (o and not o.sweetened) and math.max(100, round((o.price or 0) / 3)) or nil end
function G.Sweeten(st, i)
  local o = st.tavern[i]
  local cost = G.SweetenCost(o)
  if not cost then return { error = o and "Already sweetened." or "Gone." } end
  if st.gold < cost then return { error = "Not enough gold (" .. cost .. ")." } end
  st.gold = st.gold - cost; o.sweetened = true
  o.traits = rollTraits(st, o.cls, o.rarity, G.role(o.cls, o.spec))
  return { cost = cost, msg = o.name .. " thinks it over and shows another side." }
end
-- Trophy plaques (cosmetic, with the Trophy Hall): one per boss and mode killed, shown in the Guild tab.
G.PLAQUE = { normal = 400, heroic = 900, mythic = 2000 }
function G.PlaqueCost(st, boss, mode)
  local p = st.progress[boss]
  if not (st.hall and (st.hall.trophy or 0) > 0) then return nil, "Build the Trophy Hall first." end
  if not p or (p[mode .. "Kills"] or 0) == 0 then return nil, "Kill it on " .. G.MODES[mode].label .. " first." end
  if st.plaques and st.plaques[boss .. ":" .. mode] then return nil, "Already on the wall." end
  return G.PLAQUE[mode]
end
function G.Plaque(st, boss, mode)
  local cost, why = G.PlaqueCost(st, boss, mode)
  if not cost then return { error = why } end
  if st.gold < cost then return { error = "Not enough gold (" .. cost .. ")." } end
  st.gold = st.gold - cost
  st.plaques = st.plaques or {}
  st.plaques[boss .. ":" .. mode] = st.week
  local n = 0
  for _ in pairs(st.plaques) do n = n + 1 end
  if n >= 6 then G.Achieve(st, "plaques") end
  return { cost = cost, msg = "A plaque for " .. G.BOSS[boss].name .. " (" .. G.MODES[mode].label .. ") goes up in the Trophy Hall." }
end
G.ACHIEVEMENTS = {
  { id = "first_blood", name = "First Blood", text = "Kill a raid boss.", title = nil },
  { id = "heroic", name = "Heroic Effort", text = "Kill a boss on Heroic.", title = "the Ranked" },
  { id = "mythic_clear", name = "Ten-Man Mythic Clear", text = "Kill all five Molten Bore bosses on Mythic in one week.", title = "Mythic" },
  { id = "no_melee", name = "Roasted Ragnaroast With No Melee", text = "Kill Ragnaroast with no melee in the raid.", title = "Lava Surfer" },
  { id = "never_fire", name = "Has Never Stood in Fire", text = "Kill Ragnaroast without anyone hit by Magma Splash.", title = "Has Never Stood in Fire" },
  { id = "dragon", name = "Many Whelps, Handled", text = "Kill Broodmother Onyxiety.", title = "Dragon Whisperer" },
  { id = "key10", name = "Key Master", text = "Clear a +10 keystone.", title = "Key Master" },
  { id = "attuned", name = "Attuned", text = "Finish the Molten Bore attunement.", title = nil },
  { id = "bench5", name = "Bench Warmer", text = "Have raiders benched 5 times.", title = "Bench Warmer" },
  { id = "builder", name = "Home Improvement", text = "Build something in the guild hall.", title = nil },
  { id = "drama5", name = "Won Loot Council Five Times", text = "Live through five rounds of loot drama.", title = "Loot Council Survivor" },
  { id = "full", name = "Full House", text = "Have 20 raiders on the roster.", title = nil },
  { id = "plaques", name = "Patron of the Arts", text = "Put six plaques up in the Trophy Hall.", title = "the Decorated" },
}
G.ACH_BY = {}
for _, a in ipairs(G.ACHIEVEMENTS) do G.ACH_BY[a.id] = a end
function G.Achieve(st, id)
  st.ach = st.ach or {}
  if st.ach[id] or not G.ACH_BY[id] then return nil end
  st.ach[id] = st.week
  st.news[#st.news + 1] = "Achievement: " .. G.ACH_BY[id].name .. "!"
  return G.ACH_BY[id]
end
function G.Titles(st)
  local t = {}
  for _, a in ipairs(G.ACHIEVEMENTS) do if st.ach and st.ach[a.id] and a.title then t[#t + 1] = a.title end end
  return t
end
-- Checks after a pull; returns the achievements earned.
local function pullAchievements(st, prep, out, s)
  local got = {}
  local function try(id) local a = G.Achieve(st, id) if a then got[#got + 1] = a end end
  if out.result == "kill" then
    try("first_blood")
    if prep.mode == "heroic" then try("heroic") end
    if prep.boss == "onyxiety" then try("dragon") end
    if prep.boss == "ragnaroast" then
      local melee = false
      for _, c in ipairs(out.input.raid) do if c.zone == "melee" then melee = true end end
      if not melee then try("no_melee") end
      local splashed = false
      for _, e in ipairs(s.events) do if e.c == 25 then splashed = true end end
      if not splashed then try("never_fire") end
    end
    if prep.mode == "mythic" then
      local all = true
      for _, b in ipairs(G.BOSSES) do if not st.progress[b.id].mythicWeek then all = false end end
      if all then try("mythic_clear") end
    end
  end
  st.benchCount = (st.benchCount or 0) + #out.benched
  if st.benchCount >= 5 then try("bench5") end
  return got
end
G.pullAchievements = pullAchievements

-- ---------------------------------------------------------------- the Training Dummy (design doc 10.3)
-- Runs the pull as it would go with this prep, once a day, and changes nothing.
function G.Dummy(st, prep)
  if not (st.hall and (st.hall.dummy or 0) > 0) then return { error = "Build the Training Dummy first." } end
  if st.dummyDay == (st.days or 0) then return { error = "The dummy is tired. Once a day." } end
  local bad = G.Problems(st, prep)
  if #bad > 0 then return { error = bad[1] } end
  st.dummyDay = st.days or 0
  -- Never the next ranked fight's seed: the dummy is practice, not a preview.
  local input = buildInput(st, prep, (seedFor(st, { boss = prep.boss, mode = "normal" }) + 7919 * (st.days or 0)) % 2147483646 + 1)
  local s = ns.Simulate(input)
  return { result = s.result, rounds = s.rounds, bossPct = round(100 * math.max(0, s.boss_hp) / s.boss_maxhp), survivors = s.survivors }
end

-- ---------------------------------------------------------------- JSON (for the playtest page and tests)
local function isArray(t)
  local n = #t
  if n == 0 then return next(t) == nil end
  local c = 0
  for _ in pairs(t) do c = c + 1 end
  return c == n
end
local function esc(s)
  if not string.find(s, "[%z\1-\31\\\"]") then return "\"" .. s .. "\"" end
  s = string.gsub(s, "\\", "\\\\"); s = string.gsub(s, "\"", "\\\""); s = string.gsub(s, "\n", "\\n")
  s = string.gsub(s, "[%z\1-\31]", function(ch) return string.format("\\u%04x", string.byte(ch)) end)
  return "\"" .. s .. "\""
end
local function enc(v)
  local t = type(v)
  if t == "table" then
    local parts = {}
    if isArray(v) then
      for i = 1, #v do parts[i] = enc(v[i]) end
      return "[" .. table.concat(parts, ",") .. "]"
    end
    for k, val in pairs(v) do  -- key order is whatever pairs gives: JSON objects are unordered
      if type(val) ~= "function" then parts[#parts + 1] = esc(type(k) == "number" and string.format("%d", k) or tostring(k)) .. ":" .. enc(val) end
    end
    return "{" .. table.concat(parts, ",") .. "}"
  elseif t == "string" then return esc(v)
  elseif t == "number" then
    if v ~= v or v == math.huge or v == -math.huge then return "0" end
    if v == floor(v) and v > -1e15 and v < 1e15 then return string.format("%d", v) end
    return string.format("%.6g", v)
  elseif t == "boolean" then return v and "true" or "false" end
  return "null"
end
function G.ToJSON(v) return enc(v) end
-- Data the page needs (no functions).
function G.Static()
  local journalAnswers = {}
  for boss, list in pairs(G.LESSONS) do
    journalAnswers[boss] = {}
    for i = 1, #list do journalAnswers[boss][list[i].id] = list[i].t[3] end
  end
  return { SPECS = G.SPECS, CLASS_NAMES = G.CLASS_NAMES, ARMOR = G.ARMOR, RARITY = G.RARITY, ECON = G.ECON, MODES = G.MODES, CARDS = G.CARDS,
    CARD_ORDER = G.CARD_ORDER, CARD_TEXT = G.CARD_TEXT, WB = G.WB, WB_ORDER = G.WB_ORDER, TRAITS = G.TRAITS, MORALE = G.MORALE,
    BOSSES = G.BOSSES, RAID_BOSSES = G.RAID_BOSSES, HALL = G.HALL, ACHIEVEMENTS = G.ACHIEVEMENTS, BANK = G.BANK, ATTUNE = G.ATTUNE, ANSWERS = journalAnswers, FLAVOUR = G.FLAVOUR, LEVEL = G.LEVEL }
end

return G
