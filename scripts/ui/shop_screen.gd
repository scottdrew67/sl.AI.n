extends Control
# =============================================================================
# shop_screen.gd  -  BETWEEN NORMAL FLOORS
# =============================================================================
# Shown after every floor that isn't a boss floor (boss floors get the
# treasure room instead). It does two jobs:
#   1. Moves the story on with that floor's note (GameData.FLOOR_NOTES).
#   2. Lets the player spend coins on GameData.SHOP_ITEMS, as many as they
#      can afford.
# Sends "finished" when the player leaves; main.gd then goes up a floor.
#
# EDIT THIS FILE WHEN: changing how the shop works. To change items or
# prices, edit game_data.gd -> SHOP_ITEMS instead.
# =============================================================================

signal finished

# Holds UI.stats_row(), rebuilt by _update() after every purchase.
var stats_holder: CenterContainer
# Item id -> its Button, so _update() can grey out what the player can't afford.
var buttons: Dictionary = {}


## Builds the screen: heading, story note, stats, one button per item, Leave.
func _ready() -> void:
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# A see-through frame so the text reads clearly over the stall background.
	var frame := UI.panel(UI.FRAME_LOG)
	center.add_child(frame)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 980
	box.add_theme_constant_override("separation", 12)
	frame.add_child(box)

	UI.floor_header(box, GameState.floor_num)
	box.add_child(UI.label("The Archivist's Stall", 28, UI.GOLD, true))
	box.add_child(UI.label("Buy anything you can afford. Whatever you don't spend carries over.", 18, UI.MUTED, true))
	stats_holder = CenterContainer.new()
	box.add_child(stats_holder)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	for id in GameData.SHOP_ITEMS:
		var item: Dictionary = GameData.SHOP_ITEMS[id]
		var text := "%s\n%d coins\n\n%s" % [item["name"], int(item["price"]), str(item["desc"]) % int(item["value"])]
		var b := UI.card_button(text, 220, 230, item["icon"])
		b.pressed.connect(_buy.bind(id))
		row.add_child(b)
		buttons[id] = b

	var leave := UI.button("Climb to floor %d" % (GameState.floor_num + 1), 22, 300)
	leave.pressed.connect(_leave)
	box.add_child(UI.centered(leave))
	_update()


## Refreshes the stats row and greys out items the player can't afford.
func _update() -> void:
	UI.clear(stats_holder)
	stats_holder.add_child(UI.stats_row())
	for id in buttons:
		buttons[id].disabled = GameState.coins < int(GameData.SHOP_ITEMS[id]["price"])


## Pays for one item and applies it. Each branch is one item in SHOP_ITEMS.
func _buy(id: String) -> void:
	var item: Dictionary = GameData.SHOP_ITEMS[id]
	var price: int = int(item["price"])
	if GameState.coins < price:
		return
	GameState.coins -= price
	var value: int = int(item["value"])
	match id:
		"potion":
			GameState.potions += 1  # the heal happens when it's drunk in combat
		"inkwell":
			GameState.max_ink += value
		"armour":
			GameState.armour += value
		"whetstone":
			GameState.damage_bonus += value
	Analytics.log_event("shop_buy", {"floor": GameState.floor_num, "detail": id, "player_hp": GameState.hp})
	_update()


## Leaves the shop. Logs how many coins were saved, for balancing prices.
func _leave() -> void:
	Analytics.log_event("shop_leave", {"floor": GameState.floor_num, "detail": "%d coins left" % GameState.coins, "player_hp": GameState.hp})
	finished.emit()
