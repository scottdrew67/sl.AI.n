extends Control
# =============================================================================
# map_screen.gd  -  THE MAP OF THE TOWER: PICK YOUR NEXT ROOM
# =============================================================================
# Shown before every floor. The whole Tower is laid out left (floor 1) to
# right (the top), one column per floor, with the paths between rooms. The
# single rooms just before each boss are its compulsory fights.
# The rooms the player can reach next glow; clicking one sends "chosen" with
# its index, and main.gd opens that room. The route so far is drawn in gold.
#
# The map itself is made once per run by GameState.make_map(). Room types,
# icons and how often each appears are in GameData.ROOMS / ROOM_WEIGHTS.
#
# EDIT THIS FILE WHEN: changing how the map looks.
# =============================================================================

signal chosen(index: int)

const COL_W := 46   # width of one floor's column (25 floors fit 1150 px)
const LANE_H := 80  # height of one of the three lanes
const TOP := 26     # room for the area names above the rooms
const NODE := 40    # room buttons are this big

var canvas: Control
var buttons: Array = []  # [floor index][room index] -> Button


## Builds the screen: the floor's story note (or a welcome), the player's
## stats and relics, then the map.
func _ready() -> void:
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var frame := UI.panel(UI.FRAME_LOG)
	center.add_child(frame)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	frame.add_child(box)

	var next: int = GameState.next_floor()
	if GameState.map_lane >= 0:
		UI.floor_header(box, GameState.floor_num)  # the story moves on after every floor
	else:
		box.add_child(UI.label("The Tower", 40, UI.GOLD, true))
		box.add_child(UI.divider())
	box.add_child(UI.centered(UI.stats_row()))
	if not GameState.relics.is_empty():
		box.add_child(UI.relic_row())
	box.add_child(UI.label("Choose a glowing room on floor %d. Hover over a room to see what it is." % next, 18, UI.MUTED, true))

	canvas = Control.new()
	canvas.custom_minimum_size = Vector2(COL_W * GameState.map.size(), TOP + 3 * LANE_H + 20)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_draw_paths)
	box.add_child(UI.centered(canvas))

	# Area names over each group of three floors, floor numbers underneath.
	var area_w: float = GameData.FLOORS_PER_AREA * COL_W
	for a in GameData.BOSSES.size():
		var area := UI.label(GameData.BOSSES[a]["area"], 15, UI.GOLD, true)
		area.position = Vector2(a * area_w, 0)
		area.size = Vector2(area_w, TOP)
		canvas.add_child(area)
	for f in GameState.map.size():
		var num := UI.label(str(f + 1), 14, UI.PAPER if f + 1 == next else UI.MUTED, true)
		num.position = Vector2(f * COL_W, TOP + 3 * LANE_H)
		num.size = Vector2(COL_W, 20)
		canvas.add_child(num)

	var reachable: Array = GameState.next_rooms()
	for f in GameState.map.size():
		var row: Array = []
		for i in GameState.map[f].size():
			var b := _room_button(f, i, f + 1 == next and reachable.has(i))
			canvas.add_child(b)
			row.append(b)
		buttons.append(row)


## One room on the map: its icon, a tooltip saying what it is, and a look
## that shows whether it's on the route so far, reachable now, or neither.
func _room_button(f: int, i: int, can_pick: bool) -> Button:
	var type: String = GameState.map[f][i]["type"]
	var room: Dictionary = GameData.ROOMS[type]
	var b := UI.button("")
	UI.tighten(b, 4)
	b.icon = UI.tex(room["icon"])
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(NODE, NODE)
	b.size = b.custom_minimum_size
	b.position = _pos(f, i) - b.size / 2.0
	b.tooltip_text = "Floor %d: %s\n%s" % [f + 1, room["name"], room["desc"]]
	if GameData.is_compulsory_fight(f + 1):
		b.tooltip_text += "\nNo way round: every route fights here before the boss."
	b.disabled = not can_pick
	var visited: bool = f < GameState.path.size() and GameState.path[f] == i
	if visited:
		b.modulate = Color(1.4, 1.2, 0.6)  # gold: the route so far
	elif f < GameState.path.size():
		b.modulate.a = 0.35  # a room you passed by
	if can_pick:
		b.pressed.connect(func() -> void: chosen.emit(i))
		var pulse := b.create_tween().set_loops()
		pulse.tween_property(b, "modulate", Color(1.5, 1.4, 0.9), 0.6)
		pulse.tween_property(b, "modulate", Color.WHITE, 0.6)
	return b


## Where room i of floor f (0-based) sits on the canvas. A floor with one
## room (floor 1 and the bosses) puts it in the middle lane.
func _pos(f: int, i: int) -> Vector2:
	var lane: int = i if GameState.map[f].size() > 1 else 1
	return Vector2(f * COL_W + COL_W / 2.0, TOP + lane * LANE_H + LANE_H / 2.0)


## Draws every path between rooms, under the buttons: gold where the player
## went, faint grey elsewhere.
func _draw_paths() -> void:
	var map: Array = GameState.map
	for f in map.size() - 1:
		for i in map[f].size():
			for j in map[f][i]["next"]:
				var walked: bool = GameState.path.size() > f + 1 and GameState.path[f] == i and GameState.path[f + 1] == j
				var color: Color = UI.GOLD if walked else Color(UI.MUTED, 0.35)
				canvas.draw_line(_pos(f, i), _pos(f + 1, j), color, 4.0 if walked else 2.0)
