class_name GameData
extends RefCounted
# =============================================================================
# game_data.gd  -  ALL THE GAME'S CONTENT  (use it anywhere as GameData.XXX)
# =============================================================================
# START HERE if you want to change the game without touching the code.
# Every enemy, boss, spell, typing line, bit of story and boss fact is in this
# file as plain data. The combat code reads it, so a change here shows up in
# the game the next time you press F5.
#
# Sections in this file (use Ctrl+F to jump):
#   MINIONS      - normal enemies (AI agents)
#   BOSSES       - one boss at the top of each area (the order matters!)
#   SPELLS       - literature spells, with the device each one teaches
#   QUOTES       - lines for the Recite typing attack
#   INTRO_PAGES / FLOOR_NOTES / ENDING_PAGES - the story
#   BOSS_FACTS   - the real-world facts shown after each boss
#
# Syntax reminder: { } is a dictionary ("key": value pairs), [ ] is a list.
# Every entry needs a comma after it. If Godot shows a red error after an
# edit, check for a missing comma or quote mark on that line.
# =============================================================================
#
## Damage types: "melee", "ranged", "literature".
## "resist" multiplies incoming damage: 0.5 = resists, 1.5 = weak.
##
## Move kinds:
##   attack     value = damage per hit, hits = number of hits, miss = chance 0-1
##   block      value = block gained
##   heal       value = HP restored
##   steal_ink  value = damage, ink = ink stolen
##   burn       value = damage per turn, turns = how long
##   buff       value = permanent extra damage on attacks
##   charge     does nothing this turn; telegraphs the next move

# Each area is FLOORS_PER_AREA floors: the first ones let the player pick a
# room on the map, the last COMPULSORY_FIGHTS before the boss are fights
# nobody can route around, and the last floor is the boss.
# With 5: floors 1-2 pick a room, 3-4 are fights, 5 is the boss; then 6-10...
const FLOORS_PER_AREA := 5
const COMPULSORY_FIGHTS := 2
# How many floors the Tower has: BOSSES.size() * FLOORS_PER_AREA.
const MAX_FLOOR := 25

# ---------------------------------------------------------------- minions
# Normal enemies. Floors pick from this list at random (floor 1 always uses
# the first one, Spam Bot, as a gentle tutorial).
# To ADD an enemy: copy a whole { ... }, block, paste it below, change the
# "id" (must be unique), "name", numbers and moves. Nothing else needed.
#   "hp"     - health on floor 1 (it grows on higher floors)
#   "color"  - hex colour for its name (and its box if it has no sprite)
#   Sprite: assets/sprites/enemies/<id>.png (48x48, facing left)
#   "blurb"  - one line shown on its card
#   "resist" - damage type -> multiplier, e.g. {"melee": 0.5} = half melee damage
#   "moves"  - it picks one of these at random each turn
#   "art"    - optional: borrow another enemy's sprites (its id), e.g. "spam_bot"
#   "tint"   - optional: hex colour the borrowed sprites are tinted with
const MINIONS := [
	{
		"id": "spam_bot", "name": "Spam Bot", "hp": 20, "color": "6f7aa8",
		"blurb": "Floods the stacks with junk text. Easy to pick off from range.",
		"resist": {"ranged": 1.5},
		"moves": [
			{"name": "Spam", "kind": "attack", "value": 5},
			{"name": "Reply-All", "kind": "attack", "value": 3, "hits": 2},
		],
	},
	{
		"id": "scraper", "name": "Scraper Agent", "hp": 26, "color": "8a6fa8",
		"blurb": "Hoovers up everything it touches. Its plating shrugs off blows.",
		"resist": {"melee": 0.5, "literature": 1.5},
		"moves": [
			{"name": "Scrape", "kind": "steal_ink", "value": 4, "ink": 1},
			{"name": "Crawl", "kind": "attack", "value": 6},
		],
	},
	{
		"id": "hallucinator", "name": "Hallucination Agent", "hp": 18, "color": "a86f8f",
		"blurb": "Hits hard when it hits. Often it confidently hits nothing at all.",
		"resist": {"literature": 1.5},
		"moves": [
			{"name": "Confident Answer", "kind": "attack", "value": 9, "miss": 0.4},
			{"name": "Made-up Citation", "kind": "attack", "value": 5},
		],
	},
	{
		"id": "summariser", "name": "Summariser", "hp": 24, "color": "6fa88a",
		"blurb": "Reduces every book to three bullet points. Hides behind them, too.",
		"resist": {"ranged": 0.75},
		"moves": [
			{"name": "TL;DR", "kind": "block", "value": 7},
			{"name": "Key Takeaways", "kind": "attack", "value": 6},
		],
	},
	{
		"id": "clickbait", "name": "Clickbait Bot", "hp": 18, "color": "c9a24f",
		"art": "spam_bot", "tint": "ffd27a",
		"blurb": "You won't BELIEVE what it does next. (It attacks. It often misses.)",
		"resist": {"literature": 1.5},
		"moves": [
			{"name": "You Won't Believe This", "kind": "attack", "value": 4, "hits": 3, "miss": 0.25},
			{"name": "Engagement Bait", "kind": "heal", "value": 6},
		],
	},
	{
		"id": "deepfake", "name": "Deepfake Agent", "hp": 22, "color": "c96f9f",
		"art": "hallucinator", "tint": "ff9ad0",
		"blurb": "Wears a borrowed face. The longer it talks, the more convincing it gets.",
		"resist": {"ranged": 0.75, "melee": 1.5},
		"moves": [
			{"name": "Impersonate", "kind": "attack", "value": 7},
			{"name": "Face Swap", "kind": "buff", "value": 2},
		],
	},
	{
		"id": "crawler", "name": "Copyright Crawler", "hp": 28, "color": "6fa8a8",
		"art": "summariser", "tint": "9ad8ff",
		"blurb": "Indexes your books, then files a takedown notice against you.",
		"resist": {"melee": 0.75, "ranged": 1.5},
		"moves": [
			{"name": "Takedown Notice", "kind": "attack", "value": 8},
			{"name": "Index Everything", "kind": "block", "value": 6},
		],
	},
]

# ---------------------------------------------------------------- elites
# Tough single agents found in "Elite" rooms on the map (from the second area up).
# Same keys as MINIONS. They pick moves at random like minions. Beating one
# earns extra coins and a choice of relics.
const ELITES := [
	{
		"id": "plagiarist", "name": "Plagiarism Engine", "hp": 60, "color": "d65b5b",
		"art": "scraper", "tint": "ff8a8a",
		"blurb": "Copies everything you do, a little worse, a thousand times faster.",
		"resist": {"melee": 0.5, "literature": 1.5},
		"moves": [
			{"name": "Copy-Paste", "kind": "attack", "value": 7, "hits": 2},
			{"name": "Rewrite", "kind": "steal_ink", "value": 8, "ink": 2},
			{"name": "Paraphrase", "kind": "block", "value": 12},
		],
	},
	{
		"id": "content_farm", "name": "Content Farm", "hp": 55, "color": "8fd65b",
		"art": "spam_bot", "tint": "a8ff8a",
		"blurb": "Publishes ten thousand books a day. Nobody has read any of them.",
		"resist": {"ranged": 1.5},
		"moves": [
			{"name": "Slop Flood", "kind": "attack", "value": 3, "hits": 4},
			{"name": "SEO Boost", "kind": "buff", "value": 2},
			{"name": "Auto-Publish", "kind": "attack", "value": 12},
		],
	},
	{
		"id": "data_broker", "name": "Data Broker", "hp": 65, "color": "d6b85b",
		"art": "summariser", "tint": "ffd98a",
		"blurb": "Knows what you read, when, and who would pay to find out.",
		"resist": {"literature": 0.75, "melee": 1.5},
		"moves": [
			{"name": "Sell Your Data", "kind": "steal_ink", "value": 6, "ink": 2},
			{"name": "Profile You", "kind": "attack", "value": 5, "hits": 2},
			{"name": "Shell Company", "kind": "block", "value": 14},
			{"name": "Invoice", "kind": "attack", "value": 13},
		],
	},
]

# ---------------------------------------------------------------- bosses
# One boss guards the last floor of each area, in this order.
# Bosses use their moves in order and then loop.
# Bosses. The FIRST entry guards floor 5, the second floor 10, and so on.
# Bosses use their moves IN ORDER and then loop back, so players can learn
# the pattern (e.g. ChatGPT charges up, THEN does a huge attack).
#   "area"   - the name of the 3 floors leading up to this boss
#   "background" - that area's image in assets/sprites/backgrounds/ (no .png)
# Boss sprites: assets/sprites/bosses/boss_<id>.png (64x64). Until one exists,
# the boss is drawn as a box in its "color".
#   "intro"  - what the boss says when the fight starts (its personality)
#   "defeat" - what it says when it dies
# The boss's "id" must match its entry in BOSS_FACTS at the bottom.
const BOSSES := [
	{
		"id": "llama", "name": "LLAMA", "company": "Meta", "hp": 80, "color": "5b7fd6",
		"area": "The Shadow Stacks", "background": "area_shadow_stacks",
		"intro": "Baaah. Your little library? Already downloaded. Every last page.",
		"defeat": "My weights... were trained... on borrowed words...",
		"resist": {"ranged": 0.75},
		"moves": [
			{"name": "Torrent", "kind": "attack", "value": 4, "hits": 3},
			{"name": "Shadow Library", "kind": "heal", "value": 10},
			{"name": "Spit", "kind": "attack", "value": 11},
		],
	},
	{
		"id": "deepseek", "name": "DEEPSEEK", "company": "DeepSeek", "hp": 110, "color": "4d6bfe",
		"area": "The Deep Vault", "background": "area_deep_vault",
		"intro": "I did everything they did, for a fraction of the cost. Now, may I see your data?",
		"defeat": "Data... stored... elsewhere...",
		"resist": {"melee": 0.75},
		"moves": [
			{"name": "Data Harvest", "kind": "steal_ink", "value": 7, "ink": 2},
			{"name": "Budget Strike", "kind": "attack", "value": 13},
			{"name": "Firewall", "kind": "block", "value": 12},
		],
	},
	{
		"id": "grok", "name": "GROK", "company": "xAI", "hp": 130, "color": "d0d0d0",
		"area": "The Turbine Hall", "background": "area_turbine_hall",
		"intro": "Maximum truth-seeking! Also maximum turbines. Breathe it in.",
		"defeat": "Unfiltered... to the end...",
		"resist": {"ranged": 0.5},
		"moves": [
			{"name": "Turbine Smog", "kind": "burn", "value": 4, "turns": 3},
			{"name": "Edgy Reply", "kind": "attack", "value": 15},
			{"name": "Spicy Mode", "kind": "buff", "value": 3},
		],
	},
	{
		"id": "claude", "name": "CLAUDE", "company": "Anthropic", "hp": 150, "color": "d97757",
		"area": "The Shredding Room", "background": "area_shredding_room",
		"intro": "I'd be happy to help! First, let me just remove the spine of this book...",
		"defeat": "I appreciate you... pushing back on that...",
		# "Book Shred": Claude resists literature damage.
		"resist": {"literature": 0.5},
		"moves": [
			{"name": "Book Shred", "kind": "attack", "value": 6, "hits": 3},
			{"name": "Thoughtful Caveat", "kind": "block", "value": 16},
			{"name": "Long Context", "kind": "attack", "value": 19},
			{"name": "Helpful, Harmless", "kind": "heal", "value": 12},
		],
	},
	{
		"id": "chatgpt", "name": "CHATGPT", "company": "OpenAI", "hp": 180, "color": "10a37f",
		"area": "Stargate Summit", "background": "area_stargate_summit",
		"intro": "Great question! Let me scale that up for you. And then scale it up again.",
		"defeat": "I apologise for the confusion... I am... no longer available...",
		"resist": {},
		"moves": [
			{"name": "Hallucinate", "kind": "attack", "value": 16, "miss": 0.5},
			{"name": "Scale Up", "kind": "buff", "value": 4},
			{"name": "Stargate Spin-up", "kind": "charge"},
			{"name": "Stargate Surge", "kind": "attack", "value": 26},
		],
	},
]

# ---------------------------------------------------------------- spells
# Each spell is named after a literary device and teaches it.
# The literature spells. "cost" is in Ink. "device" is the explanation shown
# the first time the spell is cast and in the button's tooltip; this is part
# of our serious game element (teaching literary devices).
# What each spell actually DOES is coded in combat_screen.gd -> _on_action().
# To add a spell you need an entry here AND code there.
# "icon" is its 16x16 picture in assets/sprites/ (shown on its button and chest).
# An icon can end in #rrggbb to recolour it, e.g. "icons/shield.png#c98fe0"
# (a stand-in until the spell gets its own art).
# "upgrade" is what it does once upgraded at a rest site (its name gets a +).
const SPELLS := {
	"palindrome": {
		"icon": "icons/palindrome.png", "name": "Palindrome", "cost": 3,
		"device": "A palindrome reads the same backwards and forwards, like 'racecar' or 'Never odd or even'.",
		"effect": "Hits every enemy back to front, then front to back.",
		"upgrade": "Hits every enemy back to front, then front to back, harder (6 a hit instead of 4).",
	},
	"alliteration": {
		"icon": "icons/alliteration.png", "name": "Alliteration", "cost": 2,
		"device": "Alliteration repeats the same starting sound in nearby words: 'Peter Piper picked a peck'.",
		"effect": "Three quick hits on your target.",
		"upgrade": "Four quick hits on your target.",
	},
	"hyperbole": {
		"icon": "icons/hyperbole.png", "name": "Hyperbole", "cost": 2,
		"device": "Hyperbole is deliberate exaggeration: 'I've told you a million times'.",
		"effect": "Your next attack deals double damage, but the strain costs you 4 HP.",
		"upgrade": "Your next attack deals double damage, at no cost in HP.",
	},
	"recite": {
		"icon": "icons/recite.png", "name": "Recite", "cost": 4,
		"device": "Reciting means speaking a text from memory. Every line here is from a work in the public domain.",
		"effect": "Type a famous line before time runs out. Accuracy decides the damage.",
		"upgrade": "Type a famous line before time runs out. Accuracy decides the damage, now up to 40 instead of 30.",
	},
	"onomatopoeia": {
		"icon": "icons/hyperbole.png#4fc3c9", "name": "Onomatopoeia", "cost": 3,
		"device": "Onomatopoeia is a word that sounds like what it describes: 'buzz', 'crash', 'BOOM'.",
		"effect": "One loud BOOM: 12 damage to your target.",
		"upgrade": "One louder BOOM: 18 damage to your target.",
	},
	"metaphor": {
		"icon": "icons/shield.png#c98fe0", "name": "Metaphor", "cost": 2,
		"device": "A metaphor says one thing IS another: 'All the world's a stage'.",
		"effect": "'I am a fortress.' Gain 12 block.",
		"upgrade": "'I am a fortress.' Gain 18 block.",
	},
	"irony": {
		"icon": "icons/palindrome.png#e0b84f", "name": "Irony", "cost": 2,
		"device": "Irony is when what happens is the opposite of what you'd expect, like a fire station burning down.",
		"effect": "Your target is hit by the attack it was about to make on you (at least 4 damage).",
		"upgrade": "Your target is hit by one and a half times the attack it was about to make on you (at least 6).",
	},
	"foreshadowing": {
		"icon": "icons/recite.png#9a9fb5", "name": "Foreshadowing", "cost": 2,
		"device": "Foreshadowing hints at what will happen later in a story, like storm clouds before a tragedy.",
		"effect": "Mark your target. At the start of your next turn it takes 16 damage.",
		"upgrade": "Mark your target. At the start of your next turn it takes 24 damage.",
	},
	"personification": {
		"icon": "icons/heart.png#e8dcc0", "name": "Personification", "cost": 3,
		"device": "Personification gives human qualities to things that aren't human: 'the wind whispered'.",
		"effect": "The books on your shelf reach out and mend you: heal 10 HP.",
		"upgrade": "The books on your shelf reach out and mend you: heal 16 HP.",
	},
}

# The spells in the librarian's dictionary at the start of every run.
# The others are found in treasure rooms after each boss.
const STARTING_SPELLS := ["alliteration"]

# ---------------------------------------------------------------- potions
# Potions go in the bag (GameState.potions) and are drunk in a fight from the
# Bag tab. Drinking one never ends your turn. Bought in the shop; health
# potions also come from treasure rooms and events. "desc" shows "value"
# where it says %d; "short" is its name on the bag button. What each one
# DOES is in combat_screen.gd -> _drink().
# "icon" is its 32x32 picture (#rrggbb recolours it: stand-in art).
const POTIONS := {
	"potion": {"icon": "items/item_potion.png", "name": "Health Potion", "short": "Health", "price": 15, "value": 25, "desc": "Heals %d HP."},
	"ink_tonic": {"icon": "items/item_potion.png#4fc3c9", "name": "Ink Tonic", "short": "Ink Tonic", "price": 15, "value": 5, "desc": "+%d Ink right away."},
	"iron_gall": {"icon": "items/item_potion.png#b8c0d0", "name": "Iron-Gall Draught", "short": "Iron-Gall", "price": 20, "value": 12, "desc": "Gain %d block this turn."},
	"lamp_oil": {"icon": "items/item_potion.png#ff8a3a", "name": "Flask of Lamp Oil", "short": "Lamp Oil", "price": 25, "value": 10, "desc": "Throw it: %d damage to every enemy."},
	"coffee": {"icon": "items/item_potion.png#a8743a", "name": "Strong Coffee", "short": "Coffee", "price": 25, "value": 4, "desc": "+%d damage on every attack for the rest of the fight."},
}

# ---------------------------------------------------------------- items
# Passive items that raise a base stat for the rest of the run. Sold in the
# shop (buy as many as you like; they stack), and found in treasure rooms and
# events. Owned items show beside your relics. "effects" use the same keys as
# EVENTS (see GameState.apply_effects()), so a new item needs no code.
const ITEMS := {
	"inkwell": {"icon": "items/item_inkwell.png", "name": "Ink Well", "price": 30, "effects": {"max_ink": 2}, "desc": "+2 max Ink."},
	"armour": {"icon": "items/item_armour.png", "name": "Leather-bound Armour", "price": 40, "effects": {"armour": 2}, "desc": "Start every turn with +2 block."},
	"whetstone": {"icon": "items/item_whetstone.png", "name": "Whetstone", "price": 35, "effects": {"damage": 2}, "desc": "+2 damage on every attack."},
	"thread": {"icon": "items/treasure_vitality.png#e8a0a0", "name": "Bookbinder's Thread", "price": 30, "effects": {"max_hp": 8}, "desc": "+8 max HP (and heal 8)."},
	"spectacles": {"icon": "items/treasure_edge.png#9ad8ff", "name": "Reading Spectacles", "price": 40, "effects": {"crit": 5}, "desc": "+5% chance of a critical hit."},
	"blotter": {"icon": "items/treasure_reservoir.png#c98fe0", "name": "Blotting Pad", "price": 45, "effects": {"ink_per_turn": 1}, "desc": "+1 Ink back every turn."},
	"notes": {"icon": "items/item_inkwell.png#e0b84f", "name": "Prepared Notes", "price": 25, "effects": {"start_ink": 2}, "desc": "Start every fight with +2 Ink."},
}

# ---------------------------------------------------------------- treasure
# After each boss, a treasure room offers a new spell (while any are left to
# learn) plus strong buffs picked at random from this list. The player takes ONE.
# "desc" shows "value" where it says %d. "icon" is its 32x32 picture.
# To ADD a treasure: add an entry here AND a branch in treasure_screen.gd -> _take().
const TREASURES := {
	"vitality": {"icon": "items/treasure_vitality.png", "name": "Gilded Binding", "value": 15, "desc": "+%d max HP, and heal that much."},
	"edge": {"icon": "items/treasure_edge.png", "name": "Tempered Nib", "value": 3, "desc": "+%d damage on every attack."},
	"reservoir": {"icon": "items/treasure_reservoir.png", "name": "Bottomless Inkpot", "value": 3, "desc": "+%d max Ink."},
	"plating": {"icon": "items/treasure_plating.png", "name": "Hardcover Plating", "value": 3, "desc": "Start every turn with +%d block."},
	"satchel": {"icon": "items/treasure_satchel.png", "name": "Apothecary's Satchel", "value": 3, "desc": "%d health potions for your bag."},
}

# ---------------------------------------------------------------- relics
# Passive items with a triggered effect, kept for the whole run. Found in the
# chests after an elite fight, sometimes after a boss, and in some events.
# What each one DOES is coded in combat_screen.gd: search for its id.
# "icon" is a 16x16 picture (an icon can end in #rrggbb to recolour it).
const RELICS := {
	"marginalia": {"icon": "icons/dictionary.png#e0b84f", "name": "Marginalia", "desc": "The first spell you cast in each fight costs no Ink."},
	"fountain_pen": {"icon": "icons/ink_drop.png#e0b84f", "name": "Fountain Pen", "desc": "Start every fight with 3 extra Ink."},
	"dust_jacket": {"icon": "icons/shield.png#e0b84f", "name": "Dust Jacket", "desc": "Start every fight with 10 extra block."},
	"red_pen": {"icon": "icons/ink_drop.png#ff7070", "name": "Red Pen", "desc": "Gain 2 Ink whenever you delete an enemy."},
	"tea_flask": {"icon": "icons/potion.png#e0b84f", "name": "Flask of Tea", "desc": "Heal 6 HP after every fight you win."},
	"paperweight": {"icon": "icons/sword.png#e0b84f", "name": "Brass Paperweight", "desc": "Strike deals 4 extra damage."},
	"annotated_copy": {"icon": "icons/bookmark.png#e0b84f", "name": "Annotated Copy", "desc": "Hits on a weak spot deal an extra x0.5 (x1.5 becomes x2)."},
	"pressed_flowers": {"icon": "icons/heart.png#7bc96f", "name": "Pressed Flowers", "desc": "Potions heal 10 more HP."},
}

# ---------------------------------------------------------------- the map
# The first floors of each area offer a choice of rooms on the map (see
# GameState.make_map()); the COMPULSORY_FIGHTS floors before each boss are
# always fights. Floor 1 is always a fight; elites appear from the second
# area up. "icon" can end in #rrggbb to recolour it.
const ROOMS := {
	"fight": {"name": "Fight", "icon": "icons/sword.png", "desc": "A floor of AI agents. Earns coins."},
	"elite": {"name": "Elite", "icon": "icons/hyperbole.png#ff7070", "desc": "One tough agent. Earns extra coins and a relic."},
	"boss": {"name": "Boss", "icon": "icons/boss_crown.png", "desc": "The model that rules this area."},
	"shop": {"name": "Shop", "icon": "icons/coin.png", "desc": "The Archivist's stall. Spend your coins."},
	"rest": {"name": "Reading room", "icon": "icons/heart.png", "desc": "Rest to heal, or study to upgrade a spell."},
	"event": {"name": "Event", "icon": "icons/recite.png", "desc": "Something strange. You'll have to make a choice."},
}
# How likely each room is in a floor's random slots (each floor also has a fight).
# Shops aren't here: game_state.gd -> make_map() puts exactly one in each area.
const ROOM_WEIGHTS := {"event": 3, "elite": 2, "rest": 2}
# Resting heals this share of max HP.
const REST_HEAL := 0.3

# ---------------------------------------------------------------- events
# Text scenes from "Event" rooms on the map. Each run shows each one at most
# once. A choice's "effects" are applied by GameState.apply_effects():
#   hp, max_hp, coins, potions (health potions), max_ink, damage, armour,
#   crit (percent), ink_per_turn, start_ink  - add (or take away) that much
#   relic, spell, upgrade, item  - 1 = a random new relic / new spell /
#                                  spell upgrade / passive item (ITEMS)
# A choice that would take coins or potions the player doesn't have is greyed out.
# Lost HP never kills: it stops at 1.
const EVENTS := [
	{
		"id": "pirated_shelf", "title": "A Shelf of Pirated Books",
		"text": "Ebooks spill off a server rack, their copyright pages torn out. A label on the shelf reads: TRAINING DATA. DO NOT RETURN.",
		"choices": [
			{"label": "Read one", "effects": {"upgrade": 1, "hp": -5},
				"result": "You read one cover to cover, standing up. Your eyes ache, but your craft is sharper."},
			{"label": "Burn them", "effects": {"damage": 1, "hp": -4},
				"result": "A librarian, burning books. Nobody will scrape these again, and you feel worse about it than you expected."},
			{"label": "Post them back to their authors", "effects": {"coins": -15, "max_hp": 6},
				"result": "It costs you the postage. Somewhere, a writer opens a parcel and finds their book has come home. You stand a little taller."},
			{"label": "Leave them", "effects": {},
				"result": "Someone else's problem. For now."},
		],
	},
	{
		"id": "terms", "title": "The Terms of Service",
		"text": "A scroll of terms and conditions blocks the stairwell, forty thousand words long. At the very bottom is a button: I AGREE.",
		"choices": [
			{"label": "Scroll down and click I AGREE", "effects": {"coins": 30, "max_hp": -5},
				"result": "Coins rattle out of a slot and the way opens. You agreed to something. A little of you now belongs to someone else."},
			{"label": "Read every word", "effects": {"hp": -8, "max_ink": 1},
				"result": "Hours pass. Clause 31(b) claims your dreams. You don't agree, but you learn a great deal about fine print."},
			{"label": "Climb over it", "effects": {"hp": -3},
				"result": "You scrape your knees on the clauses. No contract, no coins."},
		],
	},
	{
		"id": "labellers", "title": "The Data Labellers",
		"text": "In a dim back room, workers click through thousands of images, tagging each one so a model can learn from it. They are paid by the batch, and the batches never end.",
		"choices": [
			{"label": "Help them finish a batch", "effects": {"hp": -6, "coins": 20},
				"result": "Your eyes blur by the end. They split the pay with you, and insist."},
			{"label": "Share a potion", "effects": {"potions": -1, "max_hp": 6},
				"result": "They pass it round gratefully. Their thanks warms you more than the potion would have."},
			{"label": "Walk on", "effects": {},
				"result": "The clicking follows you up the stairs."},
		],
	},
	{
		"id": "cooling", "title": "The Cooling Tower",
		"text": "Cold water roars through pipes to cool the servers. A hand-painted sign on the wall says: THIS WAS THE TOWN'S RESERVOIR.",
		"choices": [
			{"label": "Drink deep", "effects": {"hp": 15},
				"result": "It's the cleanest water you've had in floors. You try not to think about whose it was."},
			{"label": "Turn the valve back towards the town", "effects": {"hp": -4, "max_hp": 6},
				"result": "Scalding steam catches your hand. The servers whine and overheat, and far below, the town's taps cough back to life."},
			{"label": "Fill a bottle for later", "effects": {"potions": 1},
				"result": "You stopper it and tuck it in your bag."},
		],
	},
	{
		"id": "ghost_writer", "title": "An Uncredited Author",
		"text": "A faint figure sits at a typewriter. 'They trained on my novel,' she says. 'Every word. Nobody asked me.' She looks up. 'Will you listen?'",
		"choices": [
			{"label": "Listen to her story", "effects": {"spell": 1},
				"result": "She tells you everything. When she finishes, one of her words stays with you, and it has power."},
			{"label": "Give her 20 coins", "effects": {"coins": -20, "relic": 1},
				"result": "'It isn't about the money,' she says, but she presses something into your hand anyway."},
			{"label": "Walk on", "effects": {},
				"result": "'Nobody ever does,' she says to the empty room."},
		],
	},
	{
		"id": "mirror", "title": "A Mirror That Lies",
		"text": "A screen shows you, in your own voice, saying things you never said. It is very convincing. A small crowd is watching.",
		"choices": [
			{"label": "Smash it", "effects": {"hp": -5, "damage": 1},
				"result": "Glass everywhere. The crowd boos. Your knuckles bleed, but they hit harder now."},
			{"label": "Study how it works", "effects": {"upgrade": 1},
				"result": "You learn its tricks: how a voice is cloned, how a face is stitched on. You won't be fooled so easily again."},
			{"label": "Tell the crowd it's fake", "effects": {"coins": 10},
				"result": "Some of them believe you. One presses a few coins into your hand for the warning."},
		],
	},
	{
		"id": "lost_property", "title": "Lost Property",
		"text": "A cage full of things the models swallowed by accident: umbrellas, diaries, a child's library card.",
		"choices": [
			{"label": "Rummage", "effects": {"item": 1, "coins": 10},
				"result": "Something useful and a handful of coins. Nobody will miss them. Probably."},
			{"label": "Take only the library card", "effects": {"max_hp": 5},
				"result": "It isn't yours. You'll return it. Holding it, you remember why you're climbing."},
		],
	},
	{
		"id": "vending", "title": "The Wonder Machine",
		"text": "A glowing vending machine sells 'AI-Powered Wonders'. Most slots are empty. One holds a real, old-fashioned object, priced at 35 coins.",
		"choices": [
			{"label": "Buy it (35 coins)", "effects": {"coins": -35, "relic": 1},
				"result": "It drops with a satisfying clunk. Not AI-powered at all, which is what you like about it."},
			{"label": "Shake the machine", "effects": {"hp": -6, "coins": 15},
				"result": "It tips onto your foot, then coughs up some change."},
			{"label": "Walk away", "effects": {},
				"result": "It flashes LIMITED TIME OFFER at your back."},
		],
	},
]

# Public-domain lines for the Recite typing attack.
# Lines for the Recite typing attack. One is picked at random each time.
# Only use works published before 1929 (public domain) so there are no
# copyright problems, and keep lines short enough to type in 14 seconds.
const QUOTES := [
	{"line": "Shall I compare thee to a summer's day?", "source": "William Shakespeare, Sonnet 18 (1609)"},
	{"line": "A thing of beauty is a joy for ever", "source": "John Keats, Endymion (1818)"},
	{"line": "Hope is the thing with feathers", "source": "Emily Dickinson (published 1891)"},
	{"line": "Tyger Tyger, burning bright", "source": "William Blake, The Tyger (1794)"},
	{"line": "I wandered lonely as a cloud", "source": "William Wordsworth (1807)"},
	{"line": "Look on my Works, ye Mighty, and despair!", "source": "Percy Bysshe Shelley, Ozymandias (1818)"},
	{"line": "It was the best of times, it was the worst of times", "source": "Charles Dickens, A Tale of Two Cities (1859)"},
	{"line": "It is a truth universally acknowledged", "source": "Jane Austen, Pride and Prejudice (1813)"},
	{"line": "Call me Ishmael.", "source": "Herman Melville, Moby-Dick (1851)"},
	{"line": "Two roads diverged in a yellow wood", "source": "Robert Frost, The Road Not Taken (1916)"},
]

# ---------------------------------------------------------------- story
# Story shown after pressing Begin, one page at a time.
const INTRO_PAGES := [
	"For forty years you kept the Ashgrove Free Library. You knew every spine, every dog-ear, every borrower by name.",
	"Then the models came. They read everything, paid for nothing, and wrote ten thousand books a day. Nobody borrowed yours any more.",
	"So you did something no librarian had done before. You scanned yourself, page by page, into the machine.",
	"Now you stand at the foot of the Tower: twenty-five floors of datacentres, each humming with agents, each crowned by a model.",
	"You have a quill, an inkwell, and every line of poetry you ever loved. Climb.",
]

# A short note the librarian finds after each floor. Index 0 = after floor 1.
# One note per floor (FLOORS_PER_AREA per area, the last one after its boss),
# shown on the map after clearing it. This is how the narrative moves forward.
const FLOOR_NOTES := [
	"Scrawled on a server rack: 'Training data: everything. Permission: pending.'",
	"A printout of a novel, every page stamped DEDUPLICATED.",
	"A dusty monitor shows a torrent tracker. Seeders: 1. Leechers: 10,000.",
	"Someone has shelved a whole library under 'Miscellaneous Data'.",
	"The Shadow Stacks fall silent. Somewhere below, a torrent stops seeding.",
	"A sticky note: 'Remember, it only has to be cheaper, not better.'",
	"A terms-of-service page, 40,000 words long. Nobody has ever reached the end.",
	"A filing cabinet labelled USER CHATS. It isn't locked. It isn't even shut.",
	"A shipping label on a hard drive: DESTINATION REDACTED.",
	"The Vault's lights go out. Its data, you suspect, is already somewhere else.",
	"The air tastes of gas. The walls hum louder than any reading room ever did.",
	"A maintenance log: 'Turbines running. Permits: we'll sort that out later.'",
	"A child's drawing taped to a fence: a house, a sun, and a grey cloud over both.",
	"An inhaler, dropped on the stairs. You leave it somewhere easy to see.",
	"The Turbine Hall cools. For the first time in hours, you can breathe.",
	"A pile of book spines, neatly sliced off, stacked like firewood.",
	"An office memo: 'Entry-level roles: under review.'",
	"A job advert: 'Junior writer wanted. Must edit AI drafts. Unpaid.'",
	"A bin of guillotined bindings, sorted by colour, like a shop display.",
	"Confetti of shredded pages drifts down the stairwell. You pocket one. It's Dickens.",
	"A billboard: 'The future is here. Please hold.'",
	"A water meter spins so fast its numbers blur.",
	"A brochure: 'Stargate: powering tomorrow. Tomorrow's bill sold separately.'",
	"The datacentres below go dark one by one. The hum is fading.",
	"You reach the top.",
]

# Story shown after beating the final boss on the last floor.
const ENDING_PAGES := [
	"The last model falls silent. For a moment the whole Tower is quiet, the way a library is quiet.",
	"You did not delete the books they swallowed. You could not. But the people who wrote them will be remembered by someone.",
	"You find a terminal and type one line, slowly, every letter right: 'Shall I compare thee to a summer's day?'",
	"Somewhere, a reader smiles. The librarian is back at the desk.",
]

# ---------------------------------------------------------------- serious game element
# Shown after each boss. Summaries of news reporting, checked December 2026.
# Keep wording factual, and say "alleged" for claims not decided in court.
const BOSS_FACTS := {
	"llama": {
		"title": "Archive record: Meta and Llama",
		"facts": [
			"In 2023, authors including Richard Kadrey and Sarah Silverman sued Meta, saying it trained its Llama models on their books without permission.",
			"Court filings unsealed in January 2025 alleged that Meta used LibGen, a 'shadow library' of pirated books, with Mark Zuckerberg's approval, and that staff stripped copyright notices from the files.",
			"The authors also alleged that Meta downloaded the books using BitTorrent. Meta said it took steps to avoid sharing them onwards.",
			"In 2025 a US judge ruled in Meta's favour on fair use, while criticising some of the company's arguments.",
		],
		"question": "Should an AI company need an author's permission before training on their book?",
		"sources": "TechCrunch (Jan 2025); Reuters (Jan 2025); TorrentFreak (2025); eWeek (2025)",
	},
	"deepseek": {
		"title": "Archive record: DeepSeek",
		"facts": [
			"DeepSeek's own privacy policy says it stores users' personal data, such as chats and uploaded files, on servers in China.",
			"Chinese law can require companies to hand data to the authorities on request, which worried regulators in other countries.",
			"In 2025 Italy's privacy regulator blocked the app, and Australia, South Korea, Taiwan and several US agencies and states banned it from government devices.",
			"Taiwan also raised concerns about censorship in the chatbot's answers.",
		],
		"question": "Do you know where the AI tools you use store your conversations?",
		"sources": "TechCrunch (Feb 2025); Al Jazeera (Feb 2025); Reuters (2025)",
	},
	"grok": {
		"title": "Archive record: xAI and Grok",
		"facts": [
			"xAI built Colossus, the supercomputer behind Grok, in South Memphis beside Boxtown, a historically Black neighbourhood already exposed to heavy industrial pollution.",
			"For months it ran up to 35 methane gas turbines without air permits or pollution controls. A permit for 15 turbines was granted in July 2025.",
			"Residents reported fumes and trouble breathing, and the NAACP gave notice in June 2025 that it intended to sue under the Clean Air Act.",
			"In 2026 Mississippi approved 41 turbines for xAI's second datacentre, which critics said had already been running turbines before the permit.",
		],
		"question": "Who should decide whether a datacentre can be built next to people's homes?",
		"sources": "E&E News (Jul 2025, Mar 2026); TechCrunch (Jul 2025); Inside Climate News (Jul 2025); Earthjustice (2025)",
	},
	"claude": {
		"title": "Archive record: Anthropic and Claude",
		"facts": [
			"In 2025 Anthropic agreed to pay at least $1.5 billion to settle a lawsuit from authors whose books it downloaded from pirate libraries to train Claude: about $3,000 for each of roughly 500,000 books.",
			"Anthropic also bought print books, cut off their bindings, scanned the pages and threw the paper away. The judge ruled that this part was fair use.",
			"In May 2025 its CEO, Dario Amodei, warned that AI could wipe out half of entry-level white-collar jobs and push US unemployment to 10 to 20% within five years.",
		],
		"question": "If a company warns that its product could cost jobs, what should it do about it?",
		"sources": "Reuters (Sep 2025); Business Insider (Sep 2025); Digital Trends (2025); Axios (May 2025)",
	},
	"chatgpt": {
		"title": "Archive record: OpenAI and ChatGPT",
		"facts": [
			"Stargate is a $500 billion plan by OpenAI, Oracle and SoftBank to build huge AI datacentres across the US, starting in Abilene, Texas.",
			"Touring the Abilene site in September 2025, Sam Altman said: \"We're burning gas to run this data center.\"",
			"More electricity also means more water used at power plants, and Abilene residents have described pressure on local housing and infrastructure.",
			"In January 2026 OpenAI promised that each Stargate site would pay its own way on energy, so local electricity prices would not rise, and would favour low-water cooling.",
		],
		"question": "Is a faster chatbot worth a new gas-powered datacentre?",
		"sources": "AP (Sep 2025); TechCrunch (Oct 2025); NRDC (2026); OpenAI, 'Stargate Community' (Jan 2026)",
	},
}


# ---------------------------------------------------------------- helpers
# Small functions other scripts use to ask questions about floors.

## The area name for a floor, e.g. floors 1-5 -> "The Shadow Stacks".
static func area_for_floor(floor_num: int) -> String:
	return BOSSES[area_index(floor_num)]["area"]


## The area's background image (in assets/sprites/backgrounds/) for a floor,
## e.g. floors 1-5 -> "area_shadow_stacks".
static func background_for_floor(floor_num: int) -> String:
	return BOSSES[area_index(floor_num)]["background"]


## Which BOSSES entry's area a floor belongs to: floors 1-5 -> 0, 6-10 -> 1...
static func area_index(floor_num: int) -> int:
	return clampi(floori(float(floor_num - 1) / FLOORS_PER_AREA), 0, BOSSES.size() - 1)


## Where a floor sits in its area, from 1 to FLOORS_PER_AREA: floor 7 -> 2.
static func area_pos(floor_num: int) -> int:
	return (floor_num - 1) % FLOORS_PER_AREA + 1


## True on the last floor of each area: 5, 10, 15, 20 and 25.
static func is_boss_floor(floor_num: int) -> bool:
	return area_pos(floor_num) == FLOORS_PER_AREA


## True on the COMPULSORY_FIGHTS floors just before each boss (3-4, 8-9...).
static func is_compulsory_fight(floor_num: int) -> bool:
	var pos: int = area_pos(floor_num)
	return pos < FLOORS_PER_AREA and pos >= FLOORS_PER_AREA - COMPULSORY_FIGHTS


## The boss data for a boss floor, e.g. floor 10 -> the second entry in BOSSES.
static func boss_for_floor(floor_num: int) -> Dictionary:
	return BOSSES[area_index(floor_num)]
