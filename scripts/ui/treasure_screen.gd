extends Control
# =============================================================================
# treasure_screen.gd  -  AFTER EVERY BOSS
# =============================================================================
# The defeated model's treasure room. Offers THREE chests and the player
# takes ONE:
#   - a new spell for the dictionary, while there are spells left to learn
#     (its literary device is explained on the chest: serious game element)
#   - strong permanent buffs picked at random from GameData.TREASURES, and
#     maybe a relic (GameData.RELICS)
# After an ELITE fight (GameState.room == "elite") it's the elite's cache
# instead: three relics the player doesn't have yet.
# Sends "finished" once a chest is taken; main.gd then shows the map.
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
	var elite: bool = GameState.room == "elite"
	var relics: Array = GameState.unowned_relics()
	relics.shuffle()
	var buffs: Array = GameData.TREASURES.keys()
	if elite:
		buffs = relics + buffs  # relics first; buffs only if relics run out
	else:
		var unlearned: Array = GameState.unlearned_spells()
		if unlearned.size() > 0:
			offers.append(unlearned.pick_random())
		if relics.size() > 0:
			buffs.append(relics[0])
		buffs.append(GameData.ITEMS.keys().pick_random())  # a passive item can turn up too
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

	# "Treasure Room" between two open chests (frame 2 of items/chest.png).
	var heading := HBoxContainer.new()
	heading.alignment = BoxContainer.ALIGNMENT_CENTER
	heading.add_theme_constant_override("separation", 14)
	heading.add_child(_open_chest())
	heading.add_child(UI.nowrap(UI.label("The Elite's Cache" if elite else "Treasure Room", 28, UI.GOLD, true)))
	heading.add_child(_open_chest())
	box.add_child(heading)
	var hint: String = "The agent dropped its stash. Take one relic." if elite else "The model's hoard lies open. Take one thing before you climb."
	box.add_child(UI.label(hint, 18, UI.MUTED, true))
	box.add_child(UI.centered(UI.stats_row()))

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	for id in offers:
		var small_icon: bool = GameData.SPELLS.has(id) or GameData.RELICS.has(id)  # 16 px art
		var b := UI.card_button(_chest_text(id), 290, 250, _chest_icon(id), 4 if small_icon else UI.SCALE)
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
	if GameData.RELICS.has(id):
		return GameData.RELICS[id]["icon"]
	if GameData.ITEMS.has(id):
		return GameData.ITEMS[id]["icon"]
	return GameData.TREASURES[id]["icon"]


## What a chest says. A spell chest also teaches its literary device.
func _chest_text(id: String) -> String:
	if GameData.SPELLS.has(id):
		var spell: Dictionary = GameData.SPELLS[id]
		return "New spell: %s (%d Ink)\n%s\n\n%s" % [spell["name"], int(spell["cost"]), spell["effect"], spell["device"]]
	if GameData.RELICS.has(id):
		var r: Dictionary = GameData.RELICS[id]
		return "Relic: %s\n\n%s" % [r["name"], r["desc"]]
	if GameData.ITEMS.has(id):
		var it: Dictionary = GameData.ITEMS[id]
		return "Item: %s\n\n%s" % [it["name"], it["desc"]]
	var t: Dictionary = GameData.TREASURES[id]
	return "%s\n\n%s" % [t["name"], str(t["desc"]) % int(t["value"])]


## Applies the chosen chest. Each branch is one entry in TREASURES.
func _take(id: String) -> void:
	if GameData.SPELLS.has(id):
		GameState.spells.append(id)
	elif GameData.RELICS.has(id):
		GameState.relics.append(id)
	elif GameData.ITEMS.has(id):
		GameState.gain_item(id)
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
				GameState.potions["potion"] = int(GameState.potions.get("potion", 0)) + value
	Analytics.log_event("treasure", {"floor": GameState.floor_num, "detail": id, "player_hp": GameState.hp})
	finished.emit()
