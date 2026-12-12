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
# EDIT THIS FILE WHEN: you want to restyle the game (colours, frames, button
# and bar art) or add a new reusable widget.
#
# PIXEL ART: every image lives in assets/sprites/ and is drawn at 2x (SCALE)
# with hard pixels. make_theme() turns the frame images in assets/sprites/ui/
# into the look of every Button, panel, tooltip, bar and text box; main.gd
# applies it to the whole game once at start-up.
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

# ---- Pixel art ----
const SPRITES := "res://assets/sprites/"
# Every piece of pixel art is drawn this many times its size (16 px icon -> 32 px).
const SCALE := 2
# Frames for panels: [image in assets/sprites, border width in the image's own
# pixels]. The border keeps its shape; the middle stretches (9-slice).
const FRAME_PANEL := ["ui/panel.png", 12]
const FRAME_PARCHMENT := ["ui/panel_parchment.png", 12]
const FRAME_BOSS := ["ui/card_boss.png", 16]
const FRAME_LOG := ["ui/log_panel.png", 8]

# Scaled copies of images, made once and reused (see tex()).
static var _scaled: Dictionary = {}


## An image from assets/sprites, scaled up with hard pixels (2x by default).
## Example: UI.tex("icons/coin.png") -> a 32x32 coin.
## A path ending in #rrggbb gives a one-colour copy in that colour, used as
## stand-in art, e.g. UI.tex("icons/shield.png#c98fe0") -> a purple shield.
static func tex(path: String, factor: int = SCALE) -> Texture2D:
	var key := "%s@%d" % [path, factor]
	if not _scaled.has(key):
		var parts := path.split("#")
		var img: Image = load(SPRITES + parts[0]).get_image()
		if parts.size() > 1:
			if img.is_compressed():
				img.decompress()
			var tint := Color(parts[1])
			for y in img.get_height():
				for x in img.get_width():
					var c := img.get_pixel(x, y)
					var v: float = minf(1.0, c.get_luminance() * 1.5)  # brightened, so dark art still shows the colour
					img.set_pixel(x, y, Color(tint.r * v, tint.g * v, tint.b * v, c.a))
		img.resize(img.get_width() * factor, img.get_height() * factor, Image.INTERPOLATE_NEAREST)
		_scaled[key] = ImageTexture.create_from_image(img)
	return _scaled[key]


## A stretchable frame (9-slice) from one of the FRAME_ constants, or any
## [image, border]. pad is the space between the frame's edge and its content;
## by default 3/4 of the border, so content sits just inside the decoration.
static func frame(def: Array, pad: int = -1) -> StyleBoxTexture:
	var border: int = def[1] * SCALE
	var s := StyleBoxTexture.new()
	s.texture = tex(def[0])
	s.set_texture_margin_all(border)
	s.set_content_margin_all(border * 3 / 4 if pad < 0 else pad)
	return s


## The game's look, applied to everything by main.gd: pixel-art buttons,
## panels, tooltips, bars and text boxes, and a dark outline on all text so
## it stays readable over the backgrounds.
static func make_theme() -> Theme:
	var t := Theme.new()
	t.set_stylebox("normal", "Button", frame(["ui/button_normal.png", 8], 12))
	t.set_stylebox("hover", "Button", frame(["ui/button_hover.png", 8], 12))
	t.set_stylebox("pressed", "Button", frame(["ui/button_pressed.png", 8], 12))
	t.set_stylebox("hover_pressed", "Button", frame(["ui/button_pressed.png", 8], 12))
	t.set_stylebox("disabled", "Button", frame(["ui/button_disabled.png", 8], 12))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", PAPER)
	t.set_color("font_hover_color", "Button", GOLD.lightened(0.3))
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_hover_pressed_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", MUTED.darkened(0.3))
	t.set_color("icon_disabled_color", "Button", Color(1, 1, 1, 0.4))
	t.set_constant("h_separation", "Button", 8)
	t.set_constant("outline_size", "Button", 4)
	t.set_color("font_outline_color", "Button", BG)

	t.set_stylebox("panel", "PanelContainer", frame(FRAME_PANEL))
	t.set_stylebox("panel", "TooltipPanel", frame(["ui/tooltip.png", 8], 10))
	t.set_color("font_color", "TooltipLabel", PANEL)  # dark text on the parchment tag
	t.set_constant("outline_size", "TooltipLabel", 0)

	t.set_constant("outline_size", "Label", 4)
	t.set_color("font_outline_color", "Label", BG)
	t.set_constant("outline_size", "RichTextLabel", 3)
	t.set_color("font_outline_color", "RichTextLabel", BG)

	t.set_stylebox("background", "ProgressBar", frame(["ui/bar_frame.png", 4], 0))
	t.set_stylebox("fill", "ProgressBar", frame(["ui/bar_fill_hp.png", 4], 0))
	t.set_stylebox("normal", "LineEdit", frame(FRAME_LOG, 12))
	t.set_stylebox("focus", "LineEdit", StyleBoxEmpty.new())
	return t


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


## A box with a pixel-art frame, used for cards and pop-ups. Put one child
## inside. Pick the frame with a FRAME_ constant, e.g. UI.panel(UI.FRAME_LOG).
static func panel(def: Array = FRAME_PANEL) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", frame(def))
	return p


## A pixel-art icon, e.g. UI.icon("icons/coin.png") -> a 32x32 coin.
static func icon(path: String, factor: int = SCALE) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex(path, factor)
	r.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## An icon followed by a control in a row, e.g. a heart before "HP 40 / 80".
static func with_icon(path: String, c: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if c is Label:
		nowrap(c)  # a wrapping Label in a row shrinks to nothing
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon(path))
	row.add_child(c)
	return row


## The ornamental line from ui/divider.png, centred.
static func divider() -> TextureRect:
	return icon("ui/divider.png")


## The player's stats as a row of icons, shown on the shop and treasure screens.
static func stats_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 20)
	for stat in [
		["icons/heart.png", "HP %d / %d" % [GameState.hp, GameState.max_hp]],
		["icons/coin.png", "%d coins" % GameState.coins],
		["icons/potion.png", "%d potions" % GameState.potion_total()],
		["icons/ink_drop.png", "Max Ink %d" % GameState.max_ink],
		["icons/sword.png", "Damage +%d" % GameState.damage_bonus],
		["icons/shield.png", "Armour %d" % GameState.armour],
		["icons/hyperbole.png", "Crit %d%%" % roundi(GameState.crit_chance * 100)],
	]:
		row.add_child(with_icon(stat[0], label(stat[1], 18, PAPER)))
	return row


## The player's relics, then their passive items (with "x2" when stacked),
## as a row of icons; hover over one to see what it does.
static func relic_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	for id in GameState.relics:
		var r: Dictionary = GameData.RELICS[id]
		row.add_child(_owned_icon(r["icon"], "%s: %s" % [r["name"], r["desc"]], 1))
	var counts := {}
	for id in GameState.items:
		counts[id] = int(counts.get(id, 0)) + 1
	for id in counts:
		var it: Dictionary = GameData.ITEMS[id]
		row.add_child(_owned_icon(it["icon"], "%s x%d: %s" % [it["name"], counts[id], it["desc"]], counts[id], 1))
	return row


## One icon in relic_row(): factor 2 for 16 px relic art, 1 for 32 px item art.
static func _owned_icon(path: String, tip: String, count: int, factor: int = SCALE) -> Control:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_STOP  # so it shows its tooltip
	box.tooltip_text = tip
	box.add_child(icon(path, factor))
	if count > 1:
		var n := nowrap(label("x%d" % count, 14, GOLD))
		n.size_flags_vertical = Control.SIZE_SHRINK_END
		box.add_child(n)
	return box


## Thinner padding on a button (the theme's is 12 px), for compact buttons.
static func tighten(b: Button, pad: int) -> void:
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var art: String = "pressed" if state == "hover_pressed" else state
		b.add_theme_stylebox_override(state, frame(["ui/button_%s.png" % art, 8], pad))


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
## fill INK uses the red HP bar art, AI the cyan Ink bar art; any other colour
## is drawn as a flat fill inside the bar's frame (e.g. the gold Recite timer).
static func bar(max_value: float, value: float, fill: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.max_value = max_value
	b.value = value
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, 12 * SCALE)
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if fill == AI:
		b.add_theme_stylebox_override("fill", frame(["ui/bar_fill_ink.png", 4], 0))
	elif fill != INK:  # INK is the theme's default fill
		var flat := StyleBoxFlat.new()
		flat.bg_color = fill
		b.add_theme_stylebox_override("fill", flat)
	return b


## "Floor N cleared" plus that floor's story note (GameData.FLOOR_NOTES).
## The shop and the treasure room both open with this, so the story moves on
## after every floor.
static func floor_header(box: VBoxContainer, n: int) -> void:
	box.add_child(label("Floor %d cleared" % n, 40, GOLD, true))
	box.add_child(divider())
	var i: int = clampi(n - 1, 0, GameData.FLOOR_NOTES.size() - 1)
	var note := panel(FRAME_PARCHMENT)
	note.add_child(parchment_label(GameData.FLOOR_NOTES[i], 22))
	box.add_child(note)


## Dark text for parchment backgrounds (the light theme outline is turned off).
static func parchment_label(text: String, size: int) -> Label:
	var l := label(text, size, PANEL, true)
	l.add_theme_constant_override("outline_size", 0)
	return l


## A tall button whose text wraps, used for shop items and treasure chests.
## icon_path (optional) shows a picture above the text, e.g. "items/item_potion.png",
## scaled icon_factor times.
static func card_button(text: String, width: int, height: int, icon_path: String = "", icon_factor: int = SCALE) -> Button:
	var b := button(text, 17, width)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size.y = height
	if icon_path != "":
		b.icon = tex(icon_path, icon_factor)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	return b


## Deletes all children of a node (used to redraw the enemy cards).
static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()
