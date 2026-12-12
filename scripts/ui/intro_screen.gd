extends "res://scripts/ui/story_screen.gd"
# =============================================================================
# intro_screen.gd  -  THE ANIMATED INTRO CUTSCENE
# =============================================================================
# The intro story (GameData.INTRO_PAGES) with a pixel-art scene behind every
# page. It IS the story screen (same typewriter text; click, Space or Enter to
# continue) with a different layout: the scene fills the screen and the text
# sits in a box along the bottom. Esc skips the whole intro.
#
# Each scene is a 320x180 picture from assets/sprites/intro/, drawn 4x so it
# fills 1280x720, with animated sprites placed on it in the picture's own
# pixels. In every background the floor characters stand on is row FLOOR_Y,
# and the strip below it is left plain for the text box.
#
# EDIT THIS FILE WHEN: changing what happens in a scene (_build_scene()).
# To change the WORDS, edit game_data.gd -> INTRO_PAGES (one scene per page).
# =============================================================================

const SCENE_SIZE := Vector2(320, 180)
const SCENE_SCALE := 4.0
const FLOOR_Y := 150
const LIB_FEET := 61  # the row her feet are on in her 64x64 frames
const INTRO := "intro/"
const LIB := "librarian/"
# How fast she walks, in scene pixels per second.
const WALK_SPEED := 90.0
# Page 5: where she stands, and the middle of the tower's open doors.
const START_X := 60.0
const DOOR_X := 243.0

var scene: Control      # the 320x180 picture, scaled up; rebuilt for every page
var her: TextureRect    # the librarian in the current scene
var gear: TextureRect   # page 5's glowing quill, inkwell and dictionary
var leaving := false    # true once she starts walking into the tower (or Esc)


## Builds the layout: black behind everything, the scene, the text box along
## the bottom, and an "Esc to skip" hint. Then shows the first page.
func _ready() -> void:
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(black)
	black.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	scene = Control.new()
	scene.size = SCENE_SIZE
	scene.scale = Vector2.ONE * SCENE_SCALE  # hard pixels: the project draws textures unfiltered
	scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scene)
	resized.connect(_center_scene)
	_center_scene()

	var box := UI.panel(UI.FRAME_LOG)
	add_child(box)
	box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	box.offset_top = -116  # covers the plain strip below the floor (row FLOOR_Y = 600 px)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	box.add_child(row)
	body = UI.label("", 24, UI.PAPER)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(body)
	var side := VBoxContainer.new()
	side.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(side)
	page_counter = UI.label("", 16, UI.MUTED, true)
	side.add_child(page_counter)
	next_button = UI.button("Next", 22, 220)
	next_button.pressed.connect(_advance)
	side.add_child(next_button)

	var skip := UI.nowrap(UI.label("Esc to skip", 16, UI.MUTED))
	add_child(skip)
	skip.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 20)

	_show_page()


## Keeps the 1280x720 scene in the middle of the window (black around it if
## the window is a different shape).
func _center_scene() -> void:
	scene.position = (size - SCENE_SIZE * SCENE_SCALE) / 2.0


## Shows a page's text (the story screen's typewriter), then builds its scene.
func _show_page() -> void:
	super()
	_build_scene(page_index)


## Esc skips the intro. While she is walking into the tower, input waits.
func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if not leaving:
			leaving = true
			set_process(false)
			finished.emit()
		return
	if not leaving:
		super(event)


## Turning the last page first plays her walk into the tower, then finishes.
func _advance() -> void:
	if leaving:
		return
	var typing: bool = body.visible_characters != -1 and body.visible_characters < body.text.length()
	if not typing and page_index == pages.size() - 1:
		leaving = true
		next_button.disabled = true
		await _walk_through_door()
	super()


# ------------------------------------------------------------------ scenes

## Builds the scene for page i (0-4), one per line of INTRO_PAGES, and fades
## it in from black.
func _build_scene(i: int) -> void:
	UI.clear(scene)  # also stops the old scene's animations (they belong to its sprites)
	her = null
	gear = null
	match i:
		0:  # "For forty years you kept the Ashgrove Free Library..."
			_background("intro_1_library")
			for d in [[Vector2(30, 30), 5.0], [Vector2(140, 10), 6.0], [Vector2(220, 50), 7.0], [Vector2(90, 80), 5.5]]:
				_sheet(INTRO + "fx_dust.png", 6, d[0], d[1])
			_walk(25, 195)  # from the shelves to her desk
		1:  # "Then the models came... Nobody borrowed yours any more."
			_background("intro_2_empty_library")
			_sheet(INTRO + "book_flood.png", 6, Vector2(20, FLOOR_Y - 62), 8.0)
			her = _librarian(INTRO + "librarian_sad.png", 4, 3.0, 165)
		2:  # "...You scanned yourself, page by page, into the machine."
			_background("intro_3_scanner_room")
			her = _librarian(INTRO + "librarian_scan.png", 8, 7.0, 105, true, 0.9)
		3:  # "Now you stand at the foot of the Tower..."
			_background("intro_4_tower_base")
			her = _librarian(INTRO + "librarian_back.png", 4, 4.0, 70)
			for p in [Vector2(150, 40), Vector2(232, 72), Vector2(176, 106), Vector2(252, 26)]:
				var drone := _sheet(INTRO + "agent_drone.png", 4, p, 12.0)
				var bob := drone.create_tween().set_loops()  # buzzing up and down
				bob.tween_property(drone, "position:y", p.y - 4, 0.7).set_trans(Tween.TRANS_SINE)
				bob.tween_property(drone, "position:y", p.y, 0.7).set_trans(Tween.TRANS_SINE)
		4:  # "You have a quill, an inkwell, and every line of poetry... Climb."
			_background("intro_5_tower_door")
			her = _librarian(LIB + "librarian_idle.png", 4, 4.0, START_X)
			gear = _sheet(INTRO + "gear_glow.png", 4, Vector2(START_X + 14, 44), 5.0)
	scene.modulate.a = 0.0
	scene.create_tween().tween_property(scene, "modulate:a", 1.0, 0.5)


## The page's background picture (assets/sprites/intro/<name>.png).
func _background(bg_name: String) -> void:
	var bg := TextureRect.new()
	bg.texture = load(UI.SPRITES + INTRO + bg_name + ".png")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scene.add_child(bg)


## Adds an animated sprite sheet (a row of equal frames, path inside
## assets/sprites/) to the scene, its top-left corner at `pos` in scene pixels.
## It loops forever, or with once = true plays once after `delay` seconds and
## holds its last frame. The animation stops when the scene is rebuilt.
func _sheet(path: String, frames: int, pos: Vector2, fps: float, once: bool = false, delay: float = 0.0) -> TextureRect:
	var tex: Texture2D = load(UI.SPRITES + path)
	var fw: float = tex.get_width() / float(frames)
	var fh: float = tex.get_height()
	var atlas := AtlasTexture.new()
	atlas.atlas = tex
	atlas.region = Rect2(0, 0, fw, fh)
	var s := TextureRect.new()
	s.texture = atlas
	s.position = pos
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scene.add_child(s)
	var t := s.create_tween().set_loops(1 if once else 0)
	if delay > 0.0:
		t.tween_interval(delay)
	t.tween_method(func(f: float) -> void: atlas.region = Rect2(mini(int(f), frames - 1) * fw, 0, fw, fh), 0.0, float(frames), frames / fps)
	return s


## The librarian (one of her 64x64 sheets) standing on the floor, centred on center_x.
func _librarian(path: String, frames: int, fps: float, center_x: float, once: bool = false, delay: float = 0.0) -> TextureRect:
	return _sheet(path, frames, Vector2(center_x - 32, FLOOR_Y - LIB_FEET), fps, once, delay)


## She walks from one spot to another on the floor, then stands idle there.
## The switch to idle is a callback on the walk itself (not an await), so if the
## page changes mid-walk it is dropped cleanly along with the old scene.
func _walk(from_x: float, to_x: float) -> void:
	var walker := _librarian(LIB + "librarian_walk.png", 6, 10.0, from_x)
	walker.flip_h = to_x < from_x
	her = walker
	var t := walker.create_tween()
	t.tween_property(walker, "position:x", to_x - 32, absf(to_x - from_x) / WALK_SPEED)
	t.tween_callback(func() -> void:
		walker.queue_free()
		her = _librarian(LIB + "librarian_idle.png", 4, 4.0, to_x))


## The end of the intro: her gear fades, she walks to the tower's doors and
## disappears into the light.
func _walk_through_door() -> void:
	if gear:
		gear.create_tween().tween_property(gear, "modulate:a", 0.0, 0.3)
	if her:
		her.queue_free()
	her = _librarian(LIB + "librarian_walk.png", 6, 10.0, START_X)
	var t := her.create_tween()
	t.tween_property(her, "position:x", DOOR_X - 32, (DOOR_X - START_X) / WALK_SPEED)
	t.tween_property(her, "modulate:a", 0.0, 0.4)
	await t.finished
