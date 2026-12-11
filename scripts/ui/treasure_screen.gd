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

	# A see-through frame so the text reads clearly over the vault background.
	var frame := UI.panel(UI.FRAME_LOG)
	center.add_child(frame)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 980
	box.add_theme_constant_override("separation", 12)
	frame.add_child(box)

	UI.floor_header(box, GameState.floor_num)
	# "Treasure Room" between two open chests (frame 2 of items/chest.png).
	var heading := HBoxContainer.new()
	heading.alignment = BoxContainer.ALIGNMENT_CENTER
	heading.add_theme_constant_override("separation", 14)
	heading.add_child(_open_chest())
	heading.add_child(UI.nowrap(UI.label("Treasure Room", 28, UI.GOLD, true)))
	heading.add_child(_open_chest())
	box.add_child(heading)
	box.add_child(UI.label("The model's hoard lies open. Take one thing before you climb.", 18, UI.MUTED, true))
	box.add_child(UI.centered(UI.stats_row()))

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	for id in offers:
		var is_spell: bool = GameData.SPELLS.has(id)
		var b := UI.card_button(_chest_text(id), 290, 250, _chest_icon(id), 4 if is_spell else UI.SCALE)
		b.pressed.connect(_take.bind(id))
		row.add_child(b)


## The open chest from items/chest.png (2 frames: closed, open), at 2x.
func _open_chest() -> TextureRect:
	var sheet: Texture2D = UI.tex("items/chest.png")
	var open := AtlasTexture.new()
	open.atlas = sheet
	open.region = Rect2(sheet.get_width() / 2.0, 0, sheet.get_width() / 2.0, sheet.get_height())
	var r := TextureRect.new()
	r.texture = open
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## The picture on a chest: a spell's icon at 4x (to match the 32 px item art
## at 2x), or the treasure's own item picture.
func _chest_icon(id: String) -> String:
	if GameData.SPELLS.has(id):
		return GameData.SPELLS[id]["icon"]
	return GameData.TREASURES[id]["icon"]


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
