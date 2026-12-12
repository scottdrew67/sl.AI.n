extends Control
# =============================================================================
# rest_screen.gd  -  A REST SITE ON THE MAP ("Reading room")
# =============================================================================
# The player picks ONE:
#   Rest  - heal GameData.REST_HEAL of max HP
#   Study - upgrade one spell for the rest of the run (its name gets a +;
#           what the upgrade does is "upgrade" in GameData.SPELLS, and the
#           numbers are the [normal, upgraded] pairs in combat_screen.gd)
# Sends "finished" afterwards; main.gd goes back to the map.
#
# EDIT THIS FILE WHEN: changing what rest sites offer.
# =============================================================================

signal finished

# The cards on offer; Study swaps the two choices for one card per spell.
var row: HFlowContainer


func _ready() -> void:
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := UI.panel(UI.FRAME_LOG)
	center.add_child(frame)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 1200  # five spell cards a line, so nine fit on two
	box.add_theme_constant_override("separation", 12)
	frame.add_child(box)

	box.add_child(UI.label("A Quiet Reading Room", 36, UI.GOLD, true))
	box.add_child(UI.divider())
	box.add_child(UI.label("Lamplight, a soft chair, and not an agent in sight. Rest, or study one of your spells.", 18, UI.MUTED, true))
	box.add_child(UI.centered(UI.stats_row()))
	row = HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 16)
	row.add_theme_constant_override("v_separation", 12)
	box.add_child(row)
	_show_choices()


## How much Rest heals right now (never past max HP).
func heal_amount() -> int:
	return mini(GameState.max_hp - GameState.hp, int(round(GameState.max_hp * GameData.REST_HEAL)))


## The two choices: Rest and Study.
func _show_choices() -> void:
	UI.clear(row)
	var rest := UI.card_button("Rest\n\nHeal %d HP (%d%% of your max HP)." % [heal_amount(), int(GameData.REST_HEAL * 100)], 320, 200, "icons/heart.png", 4)
	rest.pressed.connect(rest_up)
	row.add_child(rest)
	var study := UI.card_button("Study\n\nUpgrade one of your spells for the rest of the run.", 320, 200, "icons/dictionary.png", 4)
	study.disabled = GameState.upgradable_spells().is_empty()
	if study.disabled:
		study.tooltip_text = "Every spell you know is already upgraded."
	study.pressed.connect(_show_spells)
	row.add_child(study)


## One card per spell that can still be upgraded, showing what it becomes.
func _show_spells() -> void:
	UI.clear(row)
	for id in GameState.upgradable_spells():
		var spell: Dictionary = GameData.SPELLS[id]
		var b := UI.card_button("%s+\n\n%s" % [spell["name"], spell["upgrade"]], 220, 190, spell["icon"], 4)
		b.pressed.connect(upgrade.bind(id))
		row.add_child(b)
	var back := UI.button("Back", 20, 160)
	back.icon = UI.tex("icons/back_arrow.png")
	back.pressed.connect(_show_choices)
	row.add_child(back)


func rest_up() -> void:
	var heal: int = heal_amount()
	GameState.hp += heal
	Analytics.log_event("rest", {"floor": GameState.floor_num, "detail": "heal %d" % heal, "player_hp": GameState.hp})
	finished.emit()


func upgrade(id: String) -> void:
	GameState.upgraded[id] = true
	Analytics.log_event("rest", {"floor": GameState.floor_num, "detail": "upgrade " + id, "player_hp": GameState.hp})
	finished.emit()
