extends Control
# =============================================================================
# treasure_screen.gd  -  AFTER EVERY BOSS
# =============================================================================
# The defeated model's treasure room. Shows that floor's story note, then
# offers THREE chests and the player takes ONE:
#   - a new spell for the dictionary, while there are spells left to learn
#     (its literary device is explained on the chest: serious game element)
#   - strong permanent buffs, picked at random from GameData.TREASURES
# Sends "finished" once a chest is taken; main.gd then goes up a floor.
#
# EDIT THIS FILE WHEN: changing what treasure rooms offer. To change the
# buffs themselves, edit game_data.gd -> TREASURES instead.
# =============================================================================

signal finished

const CHOICES := 3

# The ids on offer: spell ids (GameData.SPELLS) and treasure ids (GameData.TREASURES).
var offers: Array = []


## Picks the offers, then builds the screen: heading, note, stats, chests.
func _ready() -> void:
	var unlearned: Array = []
	for id in GameData.SPELLS:
		if not GameState.spells.has(id):
			unlearned.append(id)
	if unlearned.size() > 0:
		offers.append(unlearned.pick_random())
	var buffs: Array = GameData.TREASURES.keys()
	buffs.shuffle()
	for id in buffs:
		if offers.size() >= CHOICES:
			break
		offers.append(id)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 900
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)

	UI.floor_header(box, GameState.floor_num)
	box.add_child(UI.spacer(6))
	box.add_child(UI.label("Treasure Room", 28, UI.GOLD, true))
	box.add_child(UI.label("The model's hoard lies open. Take one thing before you climb.", 18, UI.MUTED, true))
	box.add_child(UI.label(GameState.summary(), 18, UI.GOLD, true))

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	for id in offers:
		var b := UI.card_button(_chest_text(id), 280, 190)
		b.pressed.connect(_take.bind(id))
		row.add_child(b)


## What a chest says. A spell chest also teaches its literary device.
func _chest_text(id: String) -> String:
	if GameData.SPELLS.has(id):
		var spell: Dictionary = GameData.SPELLS[id]
		return "New spell: %s (%d Ink)\n%s\n\n%s" % [spell["name"], int(spell["cost"]), spell["effect"], spell["device"]]
	var t: Dictionary = GameData.TREASURES[id]
	return "%s\n\n%s" % [t["name"], str(t["desc"]) % int(t["value"])]


## Applies the chosen chest. Each branch is one entry in TREASURES.
func _take(id: String) -> void:
	if GameData.SPELLS.has(id):
		GameState.spells.append(id)
	else:
		var value: int = int(GameData.TREASURES[id]["value"])
		match id:
			"vitality":
				GameState.max_hp += value
				GameState.hp = mini(GameState.max_hp, GameState.hp + value)
			"edge":
				GameState.damage_bonus += value
			"reservoir":
				GameState.max_ink += value
			"plating":
				GameState.armour += value
			"satchel":
				GameState.potions += value
	Analytics.log_event("treasure", {"floor": GameState.floor_num, "detail": id, "player_hp": GameState.hp})
	finished.emit()
