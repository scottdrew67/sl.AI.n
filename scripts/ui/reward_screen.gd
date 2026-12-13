extends Control
# =============================================================================
# reward_screen.gd  -  "WHAT YOU GOT" AFTER EVERY WON FIGHT
# =============================================================================
# Lists what the fight gave the player (coins, a dropped potion, Tea Flask
# healing...), collected by combat_screen.gd -> _win() as [icon, text] pairs.
# Sends "finished" on Continue; main.gd then carries on (boss fact, treasure
# room or map).
#
# EDIT THIS FILE WHEN: changing how the rewards are shown. What is GIVEN is
# decided in combat_screen.gd -> _win().
# =============================================================================

signal finished

var rewards: Array = []


func setup(list: Array) -> void:
	rewards = list


func _ready() -> void:
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := UI.panel(UI.FRAME_LOG)
	center.add_child(frame)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 640
	box.add_theme_constant_override("separation", 14)
	frame.add_child(box)

	box.add_child(UI.label("Floor %d cleared" % GameState.floor_num, 36, UI.GOLD, true))
	box.add_child(UI.divider())
	box.add_child(UI.label("You received:", 18, UI.MUTED, true))
	for r in rewards:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.add_child(UI.icon(r[0], 1 if str(r[0]).begins_with("items/") else UI.SCALE))
		var text := UI.nowrap(UI.label(r[1], 22))
		text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(text)
		box.add_child(UI.centered(row))
	box.add_child(UI.centered(UI.stats_row()))
	var go := UI.button("Continue", 22, 260)
	go.pressed.connect(func() -> void: finished.emit())
	box.add_child(UI.centered(go))
	go.grab_focus.call_deferred()
