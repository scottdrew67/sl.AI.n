extends Control
# =============================================================================
# shop_screen.gd  -  BETWEEN NORMAL FLOORS
# =============================================================================
# A "Shop" room on the map. Lets the player spend coins on potions for the
# bag (GameData.POTIONS) and passive items that raise a stat for the rest of
# the run (GameData.ITEMS), as many as they can afford.
# Sends "finished" when the player leaves; main.gd then shows the map.
#
# EDIT THIS FILE WHEN: changing how the shop works. To change items or
# prices, edit game_data.gd -> POTIONS / ITEMS instead.
# =============================================================================

signal finished

# Holds UI.stats_row(), rebuilt by _update() after every purchase.
var stats_holder: CenterContainer
# Item id -> its Button, so _update() can grey out what the player can't afford.
var buttons: Dictionary = {}


## Builds the screen: heading, stats, a row of potions, a row of items, Leave.
func _ready() -> void:
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# A see-through frame so the text reads clearly over the stall background.
	var frame := UI.panel(UI.FRAME_LOG)
	center.add_child(frame)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 1180
	box.add_theme_constant_override("separation", 12)
	frame.add_child(box)

	box.add_child(UI.label("The Archivist's Stall", 28, UI.GOLD, true))
	box.add_child(UI.label("Buy anything you can afford. Whatever you don't spend carries over.", 18, UI.MUTED, true))
	stats_holder = CenterContainer.new()
	box.add_child(stats_holder)

	for shelf in [GameData.POTIONS, GameData.ITEMS]:
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 10)
		box.add_child(row)
		for id in shelf:
			var item: Dictionary = shelf[id]
			var desc: String = str(item["desc"]) % int(item["value"]) if item.has("value") else item["desc"]
			var b := UI.card_button("%s\n%d coins\n%s" % [item["name"], int(item["price"]), desc], 158, 190, item["icon"])
			b.add_theme_font_size_override("font_size", 15)
			UI.tighten(b, 8)
			b.pressed.connect(_buy.bind(id))
			row.add_child(b)
			buttons[id] = b

	var leave := UI.button("Back to the map", 22, 300)
	leave.pressed.connect(_leave)
	box.add_child(UI.centered(leave))
	_update()


## Refreshes the stats row and greys out items the player can't afford.
func _update() -> void:
	UI.clear(stats_holder)
	stats_holder.add_child(UI.stats_row())
	for id in buttons:
		buttons[id].disabled = GameState.coins < _price(id)


func _price(id: String) -> int:
	return int((GameData.POTIONS[id] if GameData.POTIONS.has(id) else GameData.ITEMS[id])["price"])


## Pays for a potion (into the bag) or a passive item (its stat goes up now).
func _buy(id: String) -> void:
	var price: int = _price(id)
	if GameState.coins < price:
		return
	GameState.coins -= price
	if GameData.POTIONS.has(id):
		GameState.potions[id] = int(GameState.potions.get(id, 0)) + 1  # drunk later, in a fight
	else:
		GameState.gain_item(id)
	Analytics.log_event("shop_buy", {"floor": GameState.floor_num, "detail": id, "player_hp": GameState.hp})
	_update()


## Leaves the shop. Logs how many coins were saved, for balancing prices.
func _leave() -> void:
	Analytics.log_event("shop_leave", {"floor": GameState.floor_num, "detail": "%d coins left" % GameState.coins, "player_hp": GameState.hp})
	finished.emit()
