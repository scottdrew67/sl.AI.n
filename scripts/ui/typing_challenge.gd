extends Control
# =============================================================================
# typing_challenge.gd  -  THE "RECITE" TYPING POP-UP
# =============================================================================
# Opened by combat_screen.gd when the player casts Recite. Shows a famous
# line (from GameData.QUOTES) and a text box. Letters turn green when right
# and red when wrong. Capital letters don't matter.
#
# When the player presses Enter or time runs out, it sends "done" with an
# accuracy from 0.0 to 1.0 and deletes itself. combat_screen.gd turns the
# accuracy into damage.
#
# EDIT THIS FILE WHEN: changing the time limit, how accuracy is scored, or
# how the pop-up looks.
# =============================================================================

signal done(accuracy: float)

# Seconds the player gets to type the line.
const TIME_LIMIT := 14.0

var quote: Dictionary = {}
var time_left: float = TIME_LIMIT
var closed: bool = false

var input: LineEdit
var preview: RichTextLabel
var timer_bar: ProgressBar
var timer_label: Label


## Call before adding the pop-up: q is one entry from GameData.QUOTES.
func setup(q: Dictionary) -> void:
	quote = q


## Builds the pop-up: dark overlay, the line, its source, the text box and
## a timer bar. Puts the cursor in the text box straight away.
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := UI.panel(UI.FRAME_BOSS)
	panel.custom_minimum_size = Vector2(820, 0)
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)

	box.add_child(UI.with_icon("icons/recite.png", UI.label("RECITE", 30, UI.GOLD)))
	box.get_child(-1).alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(UI.label("Type the line, then press Enter. Capital letters don't matter.", 18, UI.MUTED, true))
	preview = UI.rich(30)
	box.add_child(preview)
	box.add_child(UI.label(str(quote.get("source", "")), 16, UI.MUTED, true))

	input = LineEdit.new()
	input.add_theme_font_size_override("font_size", 26)
	input.placeholder_text = "Start typing..."
	input.text_changed.connect(_on_changed)
	input.text_submitted.connect(_on_submitted)
	box.add_child(input)

	timer_bar = UI.bar(TIME_LIMIT, TIME_LIMIT, UI.GOLD)
	box.add_child(timer_bar)
	timer_label = UI.label("", 16, UI.MUTED, true)
	box.add_child(timer_label)

	_on_changed("")
	input.call_deferred("grab_focus")


## Runs every frame: counts the timer down and finishes at 0.
func _process(delta: float) -> void:
	if closed:
		return
	time_left -= delta
	timer_bar.value = maxf(time_left, 0.0)
	timer_label.text = "%.1f seconds left" % maxf(time_left, 0.0)
	if time_left <= 0.0:
		_finish()


## Runs every time a key is typed: recolours each letter of the line.
## Green = right, red = wrong, grey = not typed yet.
func _on_changed(typed: String) -> void:
	var line: String = quote.get("line", "")
	var out := ""
	for i in line.length():
		var ch: String = line[i]
		var shown: String = ch
		if i < typed.length():
			var ok: bool = typed[i].to_lower() == ch.to_lower()
			if not ok and ch == " ":
				shown = "_"
			var colour: Color = UI.GOOD if ok else UI.INK
			out += "[color=#%s]%s[/color]" % [colour.to_html(false), _escape(shown)]
		else:
			out += "[color=#%s]%s[/color]" % [UI.MUTED.to_html(false), _escape(shown)]
	preview.text = "[center]%s[/center]" % out


## Stops a "[" in a quote from being read as BBCode.
func _escape(ch: String) -> String:
	return "[lb]" if ch == "[" else ch


## Share of letters typed correctly. Extra characters count against you.
func _accuracy(typed: String) -> float:
	var line: String = quote.get("line", "")
	if line.is_empty():
		return 0.0
	var correct: int = 0
	for i in mini(line.length(), typed.length()):
		if typed[i].to_lower() == line[i].to_lower():
			correct += 1
	return float(correct) / float(maxi(line.length(), typed.length()))


## Enter was pressed.
func _on_submitted(_text: String) -> void:
	_finish()


## Sends the score once, then removes the pop-up.
func _finish() -> void:
	if closed:
		return
	closed = true
	done.emit(_accuracy(input.text))
	queue_free()
