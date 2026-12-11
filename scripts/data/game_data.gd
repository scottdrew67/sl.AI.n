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
#   BOSSES       - one boss every 3rd floor (the order matters!)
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

# How many floors the Tower has. Bosses are on every 3rd floor, so this should
# be BOSSES.size() * 3.
const MAX_FLOOR := 15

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
]

# ---------------------------------------------------------------- bosses
# One boss guards every third floor, in this order.
# Bosses use their moves in order and then loop.
# Bosses. The FIRST entry guards floor 3, the second floor 6, and so on.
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
const SPELLS := {
	"palindrome": {
		"icon": "icons/palindrome.png", "name": "Palindrome", "cost": 3,
		"device": "A palindrome reads the same backwards and forwards, like 'racecar' or 'Never odd or even'.",
		"effect": "Hits every enemy back to front, then front to back.",
	},
	"alliteration": {
		"icon": "icons/alliteration.png", "name": "Alliteration", "cost": 2,
		"device": "Alliteration repeats the same starting sound in nearby words: 'Peter Piper picked a peck'.",
		"effect": "Three quick hits on your target.",
	},
	"hyperbole": {
		"icon": "icons/hyperbole.png", "name": "Hyperbole", "cost": 2,
		"device": "Hyperbole is deliberate exaggeration: 'I've told you a million times'.",
		"effect": "Your next attack deals double damage, but the strain costs you 4 HP.",
	},
	"recite": {
		"icon": "icons/recite.png", "name": "Recite", "cost": 4,
		"device": "Reciting means speaking a text from memory. Every line here is from a work in the public domain.",
		"effect": "Type a famous line before time runs out. Accuracy decides the damage.",
	},
}

# The spells in the librarian's dictionary at the start of every run.
# The others are found in treasure rooms after each boss.
const STARTING_SPELLS := ["alliteration"]

# ---------------------------------------------------------------- shop
# The shop appears after every normal (non-boss) floor. Coins come from
# winning fights (see GameState.coins_for_floor). The player can buy as many
# of each item as they can afford. "desc" shows "value" where it says %d.
# "icon" is its 32x32 picture in assets/sprites/ (shown on its shop card).
#   potion    - HP healed when drunk in a fight (kept in the bag until then)
#   inkwell   - extra max Ink
#   armour    - block the player starts every turn with
#   whetstone - extra damage on every attack
# To ADD an item: add an entry here AND a branch in shop_screen.gd -> _buy().
const SHOP_ITEMS := {
	"potion": {"icon": "items/item_potion.png", "name": "Health potion", "price": 15, "value": 25, "desc": "Heals %d HP. Drink it in a fight; it doesn't end your turn."},
	"inkwell": {"icon": "items/item_inkwell.png", "name": "Ink well", "price": 30, "value": 2, "desc": "+%d max Ink."},
	"armour": {"icon": "items/item_armour.png", "name": "Leather-bound armour", "price": 40, "value": 2, "desc": "Start every turn with +%d block."},
	"whetstone": {"icon": "items/item_whetstone.png", "name": "Whetstone", "price": 35, "value": 2, "desc": "+%d damage on every attack."},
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
	"Now you stand at the foot of the Tower: fifteen floors of datacentres, each humming with agents, each crowned by a model.",
	"You have a quill, an inkwell, and every line of poetry you ever loved. Climb.",
]

# A short note the librarian finds after each floor. Index 0 = after floor 1.
# One note per floor, shown on the reward screen after clearing it.
# This is how the narrative moves forward as you climb.
const FLOOR_NOTES := [
	"Scrawled on a server rack: 'Training data: everything. Permission: pending.'",
	"A printout of a novel, every page stamped DEDUPLICATED.",
	"The Shadow Stacks fall silent. Somewhere below, a torrent stops seeding.",
	"A sticky note: 'Remember, it only has to be cheaper, not better.'",
	"A terms-of-service page, 40,000 words long. Nobody has ever reached the end.",
	"The Vault's lights go out. Its data, you suspect, is already somewhere else.",
	"The air tastes of gas. The walls hum louder than any reading room ever did.",
	"A maintenance log: 'Turbines running. Permits: we'll sort that out later.'",
	"The Turbine Hall cools. For the first time in hours, you can breathe.",
	"A pile of book spines, neatly sliced off, stacked like firewood.",
	"An office memo: 'Entry-level roles: under review.'",
	"Confetti of shredded pages drifts down the stairwell. You pocket one. It's Dickens.",
	"A billboard: 'The future is here. Please hold.'",
	"The datacentres below go dark one by one. The hum is fading.",
	"You reach the top.",
]

# Story shown after beating the final boss on floor 15.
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

## The area name for a floor, e.g. floors 1-3 -> "The Shadow Stacks".
static func area_for_floor(floor_num: int) -> String:
	return BOSSES[_area_index(floor_num)]["area"]


## The area's background image (in assets/sprites/backgrounds/) for a floor,
## e.g. floors 1-3 -> "area_shadow_stacks".
static func background_for_floor(floor_num: int) -> String:
	return BOSSES[_area_index(floor_num)]["background"]


## Which BOSSES entry's area a floor belongs to: floors 1-3 -> 0, 4-6 -> 1...
static func _area_index(floor_num: int) -> int:
	return clampi(floori(float(floor_num - 1) / 3.0), 0, BOSSES.size() - 1)


## True on floors 3, 6, 9, 12 and 15.
static func is_boss_floor(floor_num: int) -> bool:
	return floor_num % 3 == 0


## The boss data for a boss floor, e.g. floor 6 -> the second entry in BOSSES.
static func boss_for_floor(floor_num: int) -> Dictionary:
	var i: int = clampi(floori(float(floor_num) / 3.0) - 1, 0, BOSSES.size() - 1)
	return BOSSES[i]
