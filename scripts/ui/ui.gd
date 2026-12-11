class_name UI
extends RefCounted
# =============================================================================
# ui.gd  -  SHARED COLOURS AND UI BUILDING BLOCKS  (use anywhere as UI.xxx)
# =============================================================================
# Every screen builds its buttons, labels and panels with these helpers so the
# whole game looks consistent. Change a colour here and it changes everywhere.
#
# Examples:
#   var title := UI.label("Hello", 32, UI.GOLD, true)   # big, gold, centred
#   var b := UI.button("Click me", 20)
#   b.pressed.connect(my_function)
#
# EDIT THIS FILE WHEN: you want to restyle the game (colours, panel corners,
# bar colours) or add a new reusable widget.
# =============================================================================

# ---- The colour palette (hex codes, same as in an image editor) ----
const BG := Color("1b1d26")
const PANEL := Color("2a2d3a")
const PAPER := Color("e8dcc0")
const MUTED := Color("9a9fb5")
const INK := Color("c94f4f")
const AI := Color("4fc3c9")
const GOOD := Color("7bc96f")
const GOLD := Color("e0b84f")


## A text label. center=true centres it. Long text wraps onto new lines.
static func label(text: String, size: int = 20, color: Color = PAPER, center: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if center:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## Labels inside an HBoxContainer must not wrap, or they shrink to zero width.
static func nowrap(l: Label) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


## A label that understands BBCode, e.g. "[b]bold[/b]" or "[color=#ff0000]red[/color]".
static func rich(size: int = 18) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_color_override("default_color", PAPER)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## A clickable button. min_width keeps a row of buttons the same size.
static func button(text: String, size: int = 20, min_width: int = 0) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_NONE
	if min_width > 0:
		b.custom_minimum_size.x = min_width
	return b


## The look of a panel: fill colour, border colour and border thickness.
static func panel_style(fill: Color, border: Color = Color(0, 0, 0, 0), border_width: int = 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(border_width)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(12)
	return s


## A box with a background, used for cards and pop-ups. Put one child inside.
static func panel(fill: Color = PANEL, border: Color = Color(0, 0, 0, 0), border_width: int = 0) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", panel_style(fill, border, border_width))
	return p


## Wraps a control so it sits in the middle of the space it's given.
static func centered(child: Control) -> CenterContainer:
	var c := CenterContainer.new()
	c.add_child(child)
	return c


## Empty space of a set height, to push things apart in a column.
static func spacer(height: int) -> Control:
	var s := Control.new()
	s.custom_minimum_size.y = height
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


## A health/Ink style bar. Set .value later to update it.
static func bar(max_value: float, value: float, fill: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = max_value
	b.value = value
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, 14)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	var bgs := StyleBoxFlat.new()
	bgs.bg_color = Color(0, 0, 0, 0.4)
	b.add_theme_stylebox_override("fill", fg)
	b.add_theme_stylebox_override("background", bgs)
	return b


## "Floor N cleared" plus that floor's story note (GameData.FLOOR_NOTES).
## The shop and the treasure room both open with this, so the story moves on
## after every floor.
static func floor_header(box: VBoxContainer, n: int) -> void:
	box.add_child(label("Floor %d cleared" % n, 40, GOLD, true))
	var i: int = clampi(n - 1, 0, GameData.FLOOR_NOTES.size() - 1)
	var note := panel(Color(0, 0, 0, 0.3), PAPER.darkened(0.5), 1)
	note.add_child(label(GameData.FLOOR_NOTES[i], 22, PAPER, true))
	box.add_child(note)


## A tall button whose text wraps, used for shop items and treasure chests.
static func card_button(text: String, width: int, height: int) -> Button:
	var b := button(text, 17, width)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size.y = height
	return b


## Deletes all children of a node (used to redraw the enemy cards).
static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()
