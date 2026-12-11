extends Control
# =============================================================================
# game_over_screen.gd  -  SHOWN WHEN THE PLAYER DIES
# =============================================================================
# Shows how far the player got, with buttons to start a new run or go back to
# the title. Also shows where the playtest spreadsheet is saved, which is
# handy during playtesting sessions.
# =============================================================================

signal retry
signal quit_to_title


## Builds the screen from GameState (floor reached, bosses beaten).
func _ready() -> void:
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	box.add_child(UI.label("SLAIN", 90, UI.INK, true))
	box.add_child(UI.label("Your story ends on floor %d of %d." % [GameState.floor_num, GameData.MAX_FLOOR], 26, UI.PAPER, true))
	if GameState.bosses_defeated.size() > 0:
		box.add_child(UI.label("Models defeated: %d" % GameState.bosses_defeated.size(), 20, UI.MUTED, true))
	box.add_child(UI.spacer(30))

	var again := UI.button("Climb again", 26, 260)
	again.pressed.connect(func() -> void: retry.emit())
	box.add_child(UI.centered(again))
	var title := UI.button("Title screen", 26, 260)
	title.pressed.connect(func() -> void: quit_to_title.emit())
	box.add_child(UI.centered(title))

	box.add_child(UI.spacer(30))
	box.add_child(UI.label("Playtest data saved to: " + Analytics.file_path_for_display(), 14, UI.MUTED, true))
