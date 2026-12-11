extends Control
# =============================================================================
# reward_screen.gd  -  BETWEEN FLOORS
# =============================================================================
# Shown after each floor is cleared. It does two jobs:
#   1. Moves the story on with that floor's note (GameData.FLOOR_NOTES).
#   2. Lets the player pick ONE upgrade: heal, more damage, or more Ink.
# Sends "finished" when a choice is made; main.gd then goes up a floor.
#
# EDIT THIS FILE WHEN: adding or changing rewards. Add a button with
# _choice(), then add what it does in _pick().
# =============================================================================

signal finished

# How strong each reward is.
const HEAL_AMOUNT := 25
const QUILL_BONUS := 2
const INKWELL_BONUS := 2


## Builds the screen: heading, story note, current stats, three reward buttons.
func _ready() -> void:
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 820
	box.add_theme_constant_override("separation", 18)
	center.add_child(box)

	var n: int = GameState.floor_num
	box.add_child(UI.label("Floor %d cleared" % n, 40, UI.GOLD, true))

	var note_index: int = clampi(n - 1, 0, GameData.FLOOR_NOTES.size() - 1)
	var note_panel := UI.panel(Color(0, 0, 0, 0.3), UI.PAPER.darkened(0.5), 1)
	var note := UI.label(GameData.FLOOR_NOTES[note_index], 22, UI.PAPER, true)
	note_panel.add_child(note)
	box.add_child(note_panel)

	box.add_child(UI.spacer(10))
	box.add_child(UI.label("HP %d / %d   Max Ink %d   Damage bonus +%d" % [GameState.hp, GameState.max_hp, GameState.max_ink, GameState.damage_bonus], 18, UI.MUTED, true))
	box.add_child(UI.label("Choose one before you climb:", 22, UI.PAPER, true))

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	row.add_child(_choice("Rest", "Heal %d HP." % HEAL_AMOUNT, "rest"))
	row.add_child(_choice("Sharpen quill", "+%d damage on every attack." % QUILL_BONUS, "quill"))
	row.add_child(_choice("Bigger inkwell", "+%d max Ink." % INKWELL_BONUS, "inkwell"))


## Makes one reward button. id is passed to _pick() when it's clicked.
func _choice(title: String, desc: String, id: String) -> Button:
	var b := UI.button("%s\n%s" % [title, desc], 20, 250)
	b.custom_minimum_size.y = 90
	b.pressed.connect(_pick.bind(id))
	return b


## Applies the chosen reward to GameState, logs it, and moves on.
func _pick(id: String) -> void:
	match id:
		"rest":
			GameState.hp = mini(GameState.max_hp, GameState.hp + HEAL_AMOUNT)
		"quill":
			GameState.damage_bonus += QUILL_BONUS
		"inkwell":
			GameState.max_ink += INKWELL_BONUS
	Analytics.log_event("reward", {"floor": GameState.floor_num, "detail": id, "player_hp": GameState.hp})
	finished.emit()
