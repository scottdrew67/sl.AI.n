extends Control
# =============================================================================
# event_screen.gd  -  AN EVENT ROOM ON THE MAP
# =============================================================================
# Shows one text scene from GameData.EVENTS (one the player hasn't seen this
# run), with a button per choice. Each button says what the choice will do.
# Picking one applies its effects (GameState.apply_effects()), shows what
# happened, and a Continue button sends "finished"; main.gd goes back to the map.
#
# EDIT THIS FILE WHEN: changing how events look. To add or change events,
# edit GameData.EVENTS instead.
# =============================================================================

signal finished

var event: Dictionary
var stats_holder: CenterContainer
var choices_box: VBoxContainer


func _ready() -> void:
	var pool: Array = GameData.EVENTS.filter(func(ev) -> bool: return not GameState.events_seen.has(ev["id"]))
	if pool.is_empty():  # seen them all this run: start again
		GameState.events_seen.clear()
		pool = GameData.EVENTS
	event = pool.pick_random()
	GameState.events_seen.append(event["id"])

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := UI.panel(UI.FRAME_LOG)
	center.add_child(frame)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 900
	box.add_theme_constant_override("separation", 12)
	frame.add_child(box)

	box.add_child(UI.label(event["title"], 36, UI.GOLD, true))
	box.add_child(UI.divider())
	var note := UI.panel(UI.FRAME_PARCHMENT)
	note.add_child(UI.parchment_label(event["text"], 22))
	box.add_child(note)
	stats_holder = CenterContainer.new()
	stats_holder.add_child(UI.stats_row())
	box.add_child(stats_holder)
	choices_box = VBoxContainer.new()
	choices_box.add_theme_constant_override("separation", 8)
	box.add_child(choices_box)
	for choice in event["choices"]:
		var b := UI.button("%s   (%s)" % [choice["label"], describe(choice["effects"])], 19, 860)
		b.disabled = not GameState.can_afford(choice["effects"])
		b.pressed.connect(choose.bind(choice))
		choices_box.add_child(b)


## What a choice's effects will do, in words, e.g. "Upgrade a random spell, lose 5 HP".
static func describe(effects: Dictionary) -> String:
	var parts: Array = []
	for key in effects:
		var v: int = int(effects[key])
		match key:
			"hp": parts.append(("heal %d HP" if v > 0 else "lose %d HP") % absi(v))
			"max_hp": parts.append("%+d max HP" % v)
			"coins": parts.append(("gain %d coins" if v > 0 else "pay %d coins") % absi(v))
			"potions": parts.append(("gain %d potion" if v > 0 else "give up %d potion") % absi(v))
			"max_ink": parts.append("%+d max Ink" % v)
			"damage": parts.append("%+d damage" % v)
			"armour": parts.append("%+d armour" % v)
			"relic": parts.append("a random relic")
			"spell": parts.append("learn a random spell")
			"upgrade": parts.append("upgrade a random spell")
	if parts.is_empty():
		return "nothing happens"
	return ", ".join(PackedStringArray(parts))


## Applies a choice, then shows what happened and a Continue button.
func choose(choice: Dictionary) -> void:
	var notes: Array = GameState.apply_effects(choice["effects"])
	Analytics.log_event("event", {"floor": GameState.floor_num, "detail": "%s: %s" % [event["id"], choice["label"]], "player_hp": GameState.hp})
	UI.clear(choices_box)
	choices_box.add_child(UI.label(choice["result"], 20, UI.PAPER, true))
	if not notes.is_empty():
		choices_box.add_child(UI.label("   ".join(PackedStringArray(notes)), 18, UI.GOLD, true))
	UI.clear(stats_holder)
	stats_holder.add_child(UI.stats_row())
	var cont := UI.button("Continue", 22, 260)
	cont.pressed.connect(finished.emit)
	choices_box.add_child(UI.centered(cont))
