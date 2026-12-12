class_name Enemy
extends RefCounted
# =============================================================================
# enemy.gd  -  ONE ENEMY IN A FIGHT  (use it anywhere as Enemy)
# =============================================================================
# Each enemy on screen is one of these objects. It is made from an entry in
# GameData.MINIONS or GameData.BOSSES and remembers that enemy's live state:
# current HP, block, which move it will do next (its "intent"), etc.
#
# It does NOT draw anything or deal damage itself. combat_screen.gd draws the
# cards and carries out the moves.
#
# EDIT THIS FILE WHEN: you add a new kind of move (a new "kind" in
# game_data.gd). Add how it's described in intent_text(), then add what it
# does in combat_screen.gd -> _enemy_act().
# =============================================================================

# ---- Set once from the data when the enemy is created ----
var id: String = ""
var display_name: String = ""
var blurb: String = ""
var color: Color = Color.WHITE
var is_boss: bool = false
var is_elite: bool = false
# Whose sprites it uses (its own id unless the data says "art") and their tint.
var art: String = ""
var tint: Color = Color.WHITE
# ---- Change during the fight ----
var max_hp: int = 1
var hp: int = 1
var block: int = 0
# Extra damage on every attack (from "buff" moves like Grok's Spicy Mode).
var attack_bonus: int = 0
var resist: Dictionary = {}
var moves: Array = []
var move_index: int = 0
# The move this enemy will use on its next turn. Shown on its card as "Next: ...".
var intent: Dictionary = {}


## Makes a new Enemy from a GameData entry.
## hp_scale makes enemies tougher on higher floors (1.0 = normal).
## Example: Enemy.from_data(GameData.MINIONS[0], 1.0, false) -> a Spam Bot.
static func from_data(data: Dictionary, hp_scale: float, boss: bool) -> Enemy:
	var e := Enemy.new()
	e.id = data["id"]
	e.display_name = data["name"]
	e.blurb = data.get("blurb", "")
	e.color = Color(str(data["color"]))
	e.is_boss = boss
	e.art = data.get("art", e.id)
	e.tint = Color(str(data.get("tint", "ffffff")))
	e.max_hp = int(round(float(data["hp"]) * hp_scale))
	e.hp = e.max_hp
	e.resist = (data.get("resist", {}) as Dictionary).duplicate()
	e.moves = (data["moves"] as Array).duplicate(true)
	if not boss:
		e.move_index = randi() % e.moves.size()
	return e


## True while HP is above 0. Dead enemies stay on screen, greyed out.
func is_alive() -> bool:
	return hp > 0


## Picks the move this enemy will use on its next turn and shows it as an intent.
## Bosses go through their moves in order; agents pick at random.
func choose_intent() -> void:
	if is_boss:
		intent = moves[move_index % moves.size()]
		move_index += 1
	else:
		intent = moves[randi() % moves.size()]


## Turns the next move into the short text on the enemy's card,
## e.g. "Attack 6 x3" or "Block 12". Add a line here for any new move kind.
func intent_text() -> String:
	if intent.is_empty():
		return ""
	var kind: String = intent.get("kind", "attack")
	var value: int = int(intent.get("value", 0))
	match kind:
		"attack":
			var hits: int = int(intent.get("hits", 1))
			var dmg: int = value + attack_bonus
			var t := "Attack %d" % dmg
			if hits > 1:
				t = "Attack %d x%d" % [dmg, hits]
			if intent.has("miss"):
				t += " (may miss)"
			return t
		"block":
			return "Block %d" % value
		"heal":
			return "Heal %d" % value
		"steal_ink":
			return "Attack %d, steal %d Ink" % [value + attack_bonus, int(intent.get("ink", 1))]
		"burn":
			return "Smog: %d dmg for %d turns" % [value, int(intent.get("turns", 1))]
		"buff":
			return "Power up +%d" % value
		"charge":
			return "Charging something big..."
	return "???"


## How much of a damage type this enemy takes: 1.0 normally,
## 0.5 if it resists, 1.5 if it's weak. Set by "resist" in game_data.gd.
func damage_multiplier(damage_type: String) -> float:
	return float(resist.get(damage_type, 1.0))
