extends Node
# =============================================================================
# game_state.gd  -  THE PLAYER'S CURRENT RUN  (Autoload: "GameState")
# =============================================================================
# An "autoload" is a script Godot keeps alive the whole time the game runs.
# Any script can reach it by name, e.g. GameState.hp or GameState.floor_num.
# (Autoloads are set up in Project > Project Settings > Globals > Autoload.)
#
# Screens get deleted when you move on, so anything that must SURVIVE between
# screens lives here: HP, the floor you're on, upgrades, bosses beaten.
#
# EDIT THIS FILE WHEN: you want to change the player's starting stats, or how
# many enemies appear on each floor.
# =============================================================================

# ---- Starting stats (change these to balance the game) ----
const START_HP := 80
const START_MAX_INK := 10
const START_INK := 5
const INK_PER_TURN := 2
const START_COINS := 0
const START_POTIONS := 3   # health potions in the bag at the start
const START_CRIT := 0.10   # chance that a hit is critical (x1.5 damage)
const POTION_DROP_CHANCE := 0.4  # chance a won fight drops a health potion (elites and bosses always do)

# ---- Current run (these change while playing) ----
var floor_num: int = 1
var max_hp: int = START_HP
var hp: int = START_HP
var max_ink: int = START_MAX_INK
var damage_bonus: int = 0
var coins: int = START_COINS
# The bag: potion id (GameData.POTIONS) -> how many. "potion" is the health potion.
var potions: Dictionary = {}
var armour: int = 0   # block the player starts every turn with
# Base stats that passive items (GameData.ITEMS) can raise.
var start_ink: int = START_INK
var ink_per_turn: int = INK_PER_TURN
var crit_chance: float = START_CRIT
var items: Array = []             # passive item ids (GameData.ITEMS); repeats when stacked
var spells: Array = []  # spell ids in the dictionary; also the order of the spell buttons
var bosses_defeated: Array = []
var spells_seen: Dictionary = {}  # spell id -> true once its device has been explained
var upgraded: Dictionary = {}     # spell id -> true once upgraded at a rest site
var relics: Array = []            # relic ids (GameData.RELICS), in the order found
var events_seen: Array = []       # event ids already shown this run
# The map of the Tower (see make_map()): one Array of rooms per floor, index 0
# is floor 1. Each room is {"type": "fight", "next": [rooms it leads to on the
# next floor, as indexes]}.
var map: Array = []
# The room the player is in on floor_num (an index into map[floor_num - 1]),
# or -1 before they pick their first room.
var map_lane: int = -1
var path: Array = []              # the room index picked on each floor so far
var room: String = "fight"        # the type of room being played ("fight", "elite", ...)


## Resets everything for a brand new run. Called when the player presses Begin
## or Climb again.
func new_run() -> void:
	map = make_map()
	map_lane = -1
	path.clear()
	room = "fight"
	upgraded.clear()
	relics.clear()
	items.clear()
	events_seen.clear()
	floor_num = 1
	max_hp = START_HP
	hp = START_HP
	max_ink = START_MAX_INK
	damage_bonus = 0
	coins = START_COINS
	potions = {"potion": START_POTIONS}
	armour = 0
	start_ink = START_INK
	ink_per_turn = INK_PER_TURN
	crit_chance = START_CRIT
	spells = GameData.STARTING_SPELLS.duplicate()
	bosses_defeated.clear()
	spells_seen.clear()


## Coins for clearing floor n: more the higher you climb, double for a boss,
## half as much again in an elite room.
## Example: floor 1 -> 12, floor 5 (boss) -> 40, floor 7 elite -> 36.
func coins_for_floor(n: int) -> int:
	var c: int = 10 + 2 * n
	if GameData.is_boss_floor(n):
		c *= 2
	elif room == "elite":
		c = c * 3 / 2
	return c


# ------------------------------------------------------------------ the map

## Builds a new map. Boss floors, floor 1 and the compulsory fights before
## each boss have one room; every other floor has three: a fight plus two
## different rooms picked using GameData.ROOM_WEIGHTS (no elites in the first
## area). Each of the three leads to the room straight above it and one
## beside it, so the route matters.
func make_map() -> Array:
	var rows: Array = []
	# Exactly one shop per area, on one of its choice floors. The compulsory
	# fights and the boss sit between areas, so two shops can never link.
	var choice_floors: Dictionary = {}  # area -> its floors with a choice of rooms
	for f in range(2, GameData.MAX_FLOOR + 1):
		if not GameData.is_boss_floor(f) and not GameData.is_compulsory_fight(f):
			choice_floors.get_or_add(GameData.area_index(f), []).append(f)
	var shop_floors: Array = []
	for area in choice_floors:
		shop_floors.append(choice_floors[area].pick_random())
	for f in range(1, GameData.MAX_FLOOR + 1):
		var types: Array = ["fight"]
		if GameData.is_boss_floor(f):
			types = ["boss"]
		elif f > 1 and not GameData.is_compulsory_fight(f):
			var weights: Dictionary = GameData.ROOM_WEIGHTS.duplicate()
			if GameData.area_index(f) == 0:
				weights.erase("elite")
			if shop_floors.has(f):
				types.append("shop")
			while types.size() < 3:
				var pick: String = _weighted_pick(weights)
				types.append(pick)
				weights.erase(pick)
			types.shuffle()
		var row: Array = []
		for t in types:
			row.append({"type": t, "next": []})
		rows.append(row)
	for f in rows.size() - 1:
		var count: int = rows[f + 1].size()
		for i in rows[f].size():
			if count == 1:
				rows[f][i]["next"] = [0]
			elif rows[f].size() == 1:
				rows[f][i]["next"] = range(count)
			else:  # 3 rooms to 3 rooms: straight up, plus one neighbour
				var side: int = 1 if i != 1 else [0, 2].pick_random()
				rows[f][i]["next"] = [mini(i, side), maxi(i, side)]
	return rows


## A random key of weights (key -> how likely), e.g. {"shop": 2, "rest": 1}.
func _weighted_pick(weights: Dictionary) -> String:
	var total := 0
	for k in weights:
		total += int(weights[k])
	var roll: int = randi() % total
	for k in weights:
		roll -= int(weights[k])
		if roll < 0:
			return k
	return weights.keys()[0]


## The floor the player picks a room on next.
func next_floor() -> int:
	return 1 if map_lane < 0 else floor_num + 1


## The rooms (indexes into map[next_floor() - 1]) the player can go to next.
func next_rooms() -> Array:
	if map_lane < 0:
		return range(map[0].size())
	return map[floor_num - 1][map_lane]["next"]


## Moves the player into room i on the next floor.
func enter_room(i: int) -> void:
	floor_num = next_floor()
	map_lane = i
	path.append(i)
	room = map[floor_num - 1][i]["type"]


# ------------------------------------------------------------------ relics, spells, events

func has_relic(id: String) -> bool:
	return relics.has(id)


## Relics the player doesn't have yet.
func unowned_relics() -> Array:
	return GameData.RELICS.keys().filter(func(id) -> bool: return not relics.has(id))


## Spells not yet in the dictionary.
func unlearned_spells() -> Array:
	return GameData.SPELLS.keys().filter(func(id) -> bool: return not spells.has(id))


## Spells in the dictionary that aren't upgraded yet.
func upgradable_spells() -> Array:
	return spells.filter(func(id) -> bool: return not upgraded.has(id))


## A spell's name, with a + once it's upgraded, e.g. "Alliteration+".
func spell_name(id: String) -> String:
	return GameData.SPELLS[id]["name"] + ("+" if upgraded.has(id) else "")


## False if a choice's effects would take coins or potions the player lacks.
func can_afford(effects: Dictionary) -> bool:
	return coins + int(effects.get("coins", 0)) >= 0 and int(potions.get("potion", 0)) + int(effects.get("potions", 0)) >= 0


## How many potions of every kind are in the bag.
func potion_total() -> int:
	var n := 0
	for id in potions:
		n += int(potions[id])
	return n


## Adds a passive item and applies its stat boost.
func gain_item(id: String) -> void:
	items.append(id)
	apply_effects(GameData.ITEMS[id]["effects"])


## Applies an event choice's effects (see GameData.EVENTS) and returns a short
## line for each, e.g. ["-5 HP", "Upgraded: Alliteration+"]. HP never drops below 1.
func apply_effects(effects: Dictionary) -> Array:
	var notes: Array = []
	for key in effects:
		var v: int = int(effects[key])
		match key:
			"hp":
				var before: int = hp
				hp = clampi(hp + v, 1, max_hp)
				notes.append("%+d HP" % (hp - before))
			"max_hp":  # gaining max HP heals that much too
				max_hp = maxi(1, max_hp + v)
				hp = clampi(hp + v, 1, max_hp)
				notes.append("%+d max HP" % v)
			"coins":
				coins += v
				notes.append("%+d coins" % v)
			"potions":  # health potions
				potions["potion"] = int(potions.get("potion", 0)) + v
				notes.append("%+d health potion" % v)
			"crit":
				crit_chance += v / 100.0
				notes.append("%+d%% critical chance" % v)
			"ink_per_turn":
				ink_per_turn += v
				notes.append("%+d Ink per turn" % v)
			"start_ink":
				start_ink += v
				notes.append("%+d starting Ink" % v)
			"item":
				var id: String = GameData.ITEMS.keys().pick_random()
				gain_item(id)
				notes.append("Item: " + GameData.ITEMS[id]["name"])
			"max_ink":
				max_ink += v
				notes.append("%+d max Ink" % v)
			"damage":
				damage_bonus += v
				notes.append("%+d damage" % v)
			"armour":
				armour += v
				notes.append("%+d armour" % v)
			"relic":
				var left: Array = unowned_relics()
				if left.is_empty():
					coins += 30
					notes.append("+30 coins (you have every relic)")
				else:
					var id: String = left.pick_random()
					relics.append(id)
					notes.append("Relic: " + GameData.RELICS[id]["name"])
			"spell":
				var left: Array = unlearned_spells()
				if left.is_empty():
					notes.append(_upgrade_random())
				else:
					var id: String = left.pick_random()
					spells.append(id)
					notes.append("New spell: " + GameData.SPELLS[id]["name"])
			"upgrade":
				notes.append(_upgrade_random())
	return notes


## Upgrades a random spell and says which, for apply_effects().
func _upgrade_random() -> String:
	var left: Array = upgradable_spells()
	if left.is_empty():
		return "Every spell you know is already upgraded"
	var id: String = left.pick_random()
	upgraded[id] = true
	return "Upgraded: " + spell_name(id)


## Builds the enemies for a floor. Every third floor is a boss.
## Example: build_enemies(4) might return [Spam Bot, Summariser].
## Normal enemies get 7.2% more HP for every floor climbed (hp_scale), so
## each 5-floor area is about a third tougher than the one before.
func build_enemies(n: int) -> Array:
	var result: Array = []
	var hp_scale: float = 1.0 + 0.072 * float(n - 1)
	if GameData.is_boss_floor(n):
		result.append(Enemy.from_data(GameData.boss_for_floor(n), 1.0, true))
		return result
	if room == "elite":  # one elite, with a minion beside it from the fourth area up
		var elite := Enemy.from_data(GameData.ELITES.pick_random(), hp_scale, false)
		elite.is_elite = true
		result.append(elite)
		if GameData.area_index(n) >= 3:
			result.append(Enemy.from_data(GameData.MINIONS.pick_random(), hp_scale, false))
		return result
	# Floor 1 is a one-on-one tutorial fight; later floors bring more agents.
	var count: int = 1
	if n > 1:
		count = 2
	# The last fight before the boss is three agents, from the third area up.
	if GameData.area_index(n) >= 2 and GameData.area_pos(n) == GameData.FLOORS_PER_AREA - 1:
		count = 3
	var pool: Array = GameData.MINIONS.duplicate()
	if n == 1:
		pool = [GameData.MINIONS[0]]
	for i in count:
		var data: Dictionary = pool[randi() % pool.size()]
		result.append(Enemy.from_data(data, hp_scale, false))
	return result
