extends Control
# =============================================================================
# story_screen.gd  -  STORY PAGES (used for the intro AND the ending)
# =============================================================================
# Shows a list of pages one at a time with a typewriter effect.
# Click, Space or Enter once to finish the current page, again to turn it.
# When the last page is turned it sends "finished" so main.gd moves on.
#
# The text itself is in game_data.gd (INTRO_PAGES, ENDING_PAGES).
# To show story somewhere new (e.g. before a boss), create this screen in
# main.gd and call setup() with your own pages.
# EDIT THIS FILE WHEN: changing how story pages look or the typing speed.
# =============================================================================

signal finished

# Typewriter speed: higher = faster.
const CHARS_PER_SECOND := 45.0

var title_text: String = ""
var pages: Array = []
var final_button_text: String = "Continue"
var page_index: int = 0
var shown: float = 0.0

var body: Label
var next_button: Button
var page_counter: Label


## Call this BEFORE adding the screen: the heading, the list of pages, and
## the text for the final button (e.g. "Enter the Tower").
func setup(title: String, story_pages: Array, last_button: String) -> void:
	title_text = title
	pages = story_pages
	final_button_text = last_button


func _ready() -> void:
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 200)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 90)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# A see-through frame so the text reads clearly over the background art.
	var frame := UI.panel(UI.FRAME_LOG)
	margin.add_child(frame)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 30)
	frame.add_child(box)

	box.add_child(UI.label(title_text, 40, UI.GOLD, true))
	box.add_child(UI.divider())
	body = UI.label("", 28, UI.PAPER)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(body)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	page_counter = UI.label("", 18, UI.MUTED)
	page_counter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(page_counter)
	next_button = UI.button("Next", 22, 220)
	next_button.pressed.connect(_advance)
	row.add_child(next_button)
	box.add_child(row)

	_show_page()


## Shows the current page from the start of the typewriter effect.
func _show_page() -> void:
	body.text = pages[page_index]
	body.visible_characters = 0
	shown = 0.0
	page_counter.text = "%d / %d" % [page_index + 1, pages.size()]
	next_button.text = final_button_text if page_index == pages.size() - 1 else "Next"


## Runs every frame: reveals a few more letters of the page.
func _process(delta: float) -> void:
	if body and body.visible_characters != -1 and body.visible_characters < body.text.length():
		shown += delta * CHARS_PER_SECOND
		body.visible_characters = int(shown)


## Space, Enter or a mouse click anywhere advances the story.
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		_advance()
		get_viewport().set_input_as_handled()
	else:
		var mb := event as InputEventMouseButton
		if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			_advance()


## First press: show the rest of the page. Second press: next page, or
## "finished" if this was the last one.
func _advance() -> void:
	# First press finishes the typewriter; the next one turns the page.
	if body.visible_characters != -1 and body.visible_characters < body.text.length():
		body.visible_characters = -1
		return
	page_index += 1
	if page_index >= pages.size():
		set_process(false)
		set_process_unhandled_input(false)
		finished.emit()
	else:
		_show_page()
