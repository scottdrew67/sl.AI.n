extends Control
# =============================================================================
# fact_screen.gd  -  BOSS "ARCHIVE RECORD"  (our serious game element)
# =============================================================================
# Shown after every boss. Gives real facts about the company behind that AI
# model (copyright, environment, jobs, privacy), a question for the player to
# think about, and the sources.
#
# The text is in game_data.gd -> BOSS_FACTS, looked up by the boss's id.
# The Continue button unlocks after a few seconds so players don't skip it
# by accident, and the time they spend reading is logged for playtesting.
#
# EDIT THIS FILE WHEN: changing how the facts screen looks or behaves.
# To change the FACTS themselves, edit game_data.gd instead.
# =============================================================================

signal finished

# Seconds before the Continue button can be pressed.
const MIN_READ_SECONDS := 3.0

var boss_id: String = ""
var opened_msec: int = 0
var continue_button: Button


## Call before adding the screen: the id of the boss just beaten, e.g. "grok".
func setup(id: String) -> void:
	boss_id = id


## Builds the screen from that boss's BOSS_FACTS entry.
func _ready() -> void:
	opened_msec = Time.get_ticks_msec()
	var data: Dictionary = GameData.BOSS_FACTS.get(boss_id, {})

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := UI.panel(UI.FRAME_BOSS)
	panel.custom_minimum_size.x = 940
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)

	box.add_child(UI.label(str(data.get("title", "Archive record")), 32, UI.GOLD))
	box.add_child(UI.divider())

	var facts := UI.rich(19)
	var text := ""
	for f in data.get("facts", []):
		text += "[indent]• %s[/indent]\n" % str(f).replace("[", "[lb]")
	facts.text = text
	box.add_child(facts)

	var question := UI.label("Think about it: " + str(data.get("question", "")), 20, UI.AI)
	box.add_child(question)

	box.add_child(UI.label("Sources: " + str(data.get("sources", "")), 14, UI.MUTED))
	box.add_child(UI.label("These are short summaries of news reporting. Read the sources for the full story.", 14, UI.MUTED))

	continue_button = UI.button("File it away", 22, 240)
	continue_button.disabled = true
	continue_button.pressed.connect(_on_continue)
	box.add_child(UI.centered(continue_button))

	# Short delay so the record isn't skipped by accident.
	get_tree().create_timer(MIN_READ_SECONDS).timeout.connect(func() -> void:
		if is_instance_valid(continue_button):
			continue_button.disabled = false
	)


## Logs the reading time for the playtest data, then tells main.gd to move on.
func _on_continue() -> void:
	var seconds: float = (Time.get_ticks_msec() - opened_msec) / 1000.0
	Analytics.log_event("fact_read", {"floor": GameState.floor_num, "detail": boss_id, "seconds": snappedf(seconds, 0.1)})
	finished.emit()
