extends Control
# =============================================================================
# title_screen.gd  -  THE TITLE SCREEN
# =============================================================================
# Shows the game name and the Begin / Quit buttons.
# Pressing Begin sends the "start_pressed" signal; main.gd then starts a run.
# EDIT THIS FILE WHEN: changing the title screen's text or adding buttons
# (e.g. Options or Credits).
# =============================================================================

signal start_pressed


## Builds the screen: a centred column with the title, tagline and buttons.
func _ready() -> void:
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	box.add_child(UI.label("SLAIN", 110, UI.PAPER, true))
	box.add_child(UI.label("One librarian. Fifteen floors. Every model must fall.", 24, UI.MUTED, true))
	box.add_child(UI.spacer(40))

	var start := UI.button("Begin", 28, 260)
	start.pressed.connect(func() -> void: start_pressed.emit())
	box.add_child(UI.centered(start))

	var quit := UI.button("Quit", 28, 260)
	quit.pressed.connect(func() -> void: get_tree().quit())
	box.add_child(UI.centered(quit))

	box.add_child(UI.spacer(30))
	box.add_child(UI.label("SOFT8009 Game Development prototype", 16, UI.MUTED, true))
