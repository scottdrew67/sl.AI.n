extends Control
# =============================================================================
# combat_screen.gd  -  THE FIGHT ON ONE FLOOR  (the core gameplay)
# =============================================================================
# This is the biggest script. It builds the combat screen, handles the
# player's actions, runs the enemies' turns, and says when the fight is won
# or lost. main.gd creates a new one for every floor.
#
# HOW A FIGHT WORKS
#   1. _ready() gets this floor's enemies from GameState and builds the screen.
#   2. PLAYER TURN: the player clicks an action button (or presses 1-9).
#      _on_action() does it. Every action ends the turn EXCEPT Hyperbole
#      and drinking a potion.
#   3. ENEMY TURN: _enemy_turn() makes each living enemy do the move shown
#      on its card ("Next: ..."), via _enemy_act().
#   4. The player gets Ink back, enemies pick new moves, back to step 2.
#   5. All enemies dead -> _win() -> emits "won". Player HP 0 -> _lose().
#
# RULES TO KNOW
#   - Strike (melee) only hits the enemy at the FRONT (leftmost alive one).
#   - Shoot, Alliteration and Recite hit your TARGET (click a card to pick it).
#   - Damage types (melee/ranged/literature) are multiplied by the enemy's
#     resistances from game_data.gd.
#   - Block soaks up damage before HP. At the start of every turn it resets
#     to the player's armour (bought in the shop, found in treasure rooms).
#   - Only spells in the player's dictionary (GameState.spells) get buttons.
#
# THIS FILE IS SPLIT INTO SECTIONS (Ctrl+F the names):
#   setup, drawing, input, player actions, enemy turn, end of fight
#
# EDIT THIS FILE WHEN: you change what an action does, add a new spell or
# enemy move kind, or change the layout / swap placeholders for real art.
# TEAM TIP: only one person should edit this file at a time.
# =============================================================================

# Signals tell main.gd the fight is over. boss_id is "" on normal floors.
signal won(boss_id: String)
signal lost

# The pop-up used by the Recite spell (see typing_challenge.gd).
const TypingChallenge := preload("res://scripts/ui/typing_challenge.gd")

# ---- Pixel-art sprites (assets/sprites). Sheets are one row of equal frames;
# the number after each sheet is its frame count, used by _sprite().
const LIBRARIAN := preload("res://assets/sprites/librarian.png")
const INK_ARROW := preload("res://assets/sprites/ink_arrow.png")          # points right
const QUILL_BLADE := preload("res://assets/sprites/quill_blade.png")      # points up, grip at bottom
const PALINDROME_WAVE := preload("res://assets/sprites/palindrome_wave.png")
const ALLITERATION_GLYPH := preload("res://assets/sprites/alliteration_glyph.png")  # 4 frames
const BOOKMARK_SHIELD := preload("res://assets/sprites/bookmark_shield.png")        # 4 frames
const HYPERBOLE_BURST := preload("res://assets/sprites/hyperbole_burst.png")        # 6 frames
const RECITE_BLAST := preload("res://assets/sprites/recite_blast.png")              # 6 frames
const INK_HIT := preload("res://assets/sprites/ink_hit.png")                        # 5 frames
const GLITCH_HIT := preload("res://assets/sprites/glitch_hit.png")                  # 5 frames
const HEAL_SPARKLE := preload("res://assets/sprites/fx/heal_sparkle.png")           # 5 frames
const ENEMY_SHIELD := preload("res://assets/sprites/fx/enemy_shield.png")           # 4 frames
const POWER_UP := preload("res://assets/sprites/fx/power_up.png")                   # 5 frames
const SMOG_CLOUD := preload("res://assets/sprites/fx/smog_cloud.png")               # 4 frames, loops
const DELETED := preload("res://assets/sprites/fx/deleted.png")                     # 6 frames
const TARGET_MARKER := preload("res://assets/sprites/fx/target_marker.png")         # 4 frames, loops
# Sprites are drawn this many times their pixel size (48 px art -> 96 px on screen).
const PX := 2.0
# Icons (assets/sprites/) on the menu tabs and the non-spell action buttons.
# Spell icons come from GameData.SPELLS -> "icon".
const TAB_ICONS := {"attack": "icons/sword.png", "dictionary": "icons/dictionary.png", "bag": "icons/bag.png"}
const ACTION_ICONS := {"strike": "icons/sword.png", "shoot": "icons/bow.png", "bookmark": "icons/bookmark.png", "potion": "icons/potion.png"}

# ---- Player balance numbers: change these to make the player stronger/weaker.
# (Spell Ink costs are in game_data.gd -> SPELLS.)
const STRIKE_DMG := 10
const SHOOT_DMG := 7
const BOOKMARK_BLOCK := 8
const BOOKMARK_INK := 2
const PALINDROME_DMG := 4
const ALLITERATION_DMG := 4
const RECITE_DMG := 30
const HYPERBOLE_HP_COST := 4

# The action menu, Pokémon style: the main menu shows these tabs in this
# order, and each tab opens a row of its actions plus Back. The Dictionary
# tab holds the spells the player knows (GameState.spells).
# A new spell needs an entry in GameData.SPELLS AND a branch in _on_action().
const MENU_ORDER := ["attack", "dictionary", "bag"]
const MENU_NAMES := {"attack": "Attack", "dictionary": "Dictionary", "bag": "Bag"}
const ATTACK_ACTIONS := ["strike", "shoot", "bookmark"]
const BAG_ACTIONS := ["potion"]

# ---- Fight state: reset for every new floor ----
# The enemies in this fight (Enemy objects). Index 0 is the FRONT (leftmost).
var enemies: Array = []
# Tab name -> its action ids, in button order. Built in _ready().
var menus: Dictionary = {}
# The open tab, or "" for the main menu. The number keys pick within it.
var current_menu: String = ""
# Which enemy the player has clicked (an index into enemies).
var target: int = 0
var turn: int = 1
# True while enemies are acting or the typing pop-up is open. Buttons are
# disabled while busy so the player can't act twice.
var busy: bool = false
var finished_fight: bool = false
# The player's sprite. Lives in the player panel, so it survives _refresh()
# rebuilding the enemy cards, which makes it safe to animate.
var portrait: TextureRect
# Ink is the mana for spells. It resets to START_INK each fight.
var ink: int = 0
var block: int = 0
# "Smog" damage over time from Grok's Turbine Smog move.
var burn_turns: int = 0
var burn_damage: int = 0
# True after casting Hyperbole: the next attack does double damage.
var hyperbole: bool = false
var start_msec: int = 0
# Numbers collected during the fight for the playtest spreadsheet (see _record()).
var stats: Dictionary = {
	"dmg_melee": 0, "dmg_ranged": 0, "dmg_literature": 0,
	"spells_cast": 0, "recite_attempts": 0, "recite_total": 0.0,
}

# ---- References to parts of the screen, so _refresh() can update them ----
var enemy_row: HBoxContainer
var log_box: RichTextLabel
var hp_bar: ProgressBar
var hp_text: Label
var ink_bar: ProgressBar
var ink_text: Label
var status_box: VBoxContainer  # one icon + text row per status, rebuilt by _refresh()
var smog_fx: TextureRect       # looping smog over the portrait while Smog burns
var turn_label: Label
var buttons: Dictionary = {}    # action id -> its Button
var tabs: Dictionary = {}       # tab name -> its Button on the main menu
var menu_rows: Dictionary = {}  # "" (main menu) or tab name -> its row of buttons


# ------------------------------------------------------------------ setup

## Runs when the fight starts: loads enemies, builds the screen, picks the
## enemies' first moves and writes the opening lines in the combat log.
func _ready() -> void:
	start_msec = Time.get_ticks_msec()
	enemies = GameState.build_enemies(GameState.floor_num)
	menus = {"attack": ATTACK_ACTIONS, "dictionary": GameState.spells, "bag": BAG_ACTIONS}
	ink = GameState.START_INK
	block = GameState.armour
	_build_ui()
	for e in enemies:
		e.choose_intent()

	var n: int = GameState.floor_num
	_log("[color=#%s]Floor %d: %s[/color]" % [UI.GOLD.to_html(false), n, GameData.area_for_floor(n)])
	if GameData.is_boss_floor(n):
		var boss: Enemy = enemies[0]
		var data: Dictionary = GameData.boss_for_floor(n)
		_log("[color=#%s][b]%s[/b]: \"%s\"[/color]" % [boss.color.to_html(false), boss.display_name, data["intro"]])
	if n == 1:
		_log("Click an enemy to target it. Pick Attack, Dictionary or Bag, then an action (Esc goes back). Hover over an action to see what it does.")
		_log("Strike only reaches the enemy at the front. Spells cost Ink, and you get %d Ink back each turn." % GameState.INK_PER_TURN)
	_refresh()


## Builds the whole screen in code. Layout, top to bottom:
##   top bar (floor + turn) / player panel + enemy cards / action buttons / combat log
## Enemy and boss sprites are loaded by _enemy_card() from assets/sprites/.
func _build_ui() -> void:
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	margin.add_child(root)

	# Top bar
	var top := HBoxContainer.new()
	var floor_label := UI.label("Floor %d / %d   %s" % [GameState.floor_num, GameData.MAX_FLOOR, GameData.area_for_floor(GameState.floor_num)], 22, UI.GOLD)
	floor_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(floor_label)
	turn_label = UI.nowrap(UI.label("", 22, UI.MUTED))
	top.add_child(turn_label)
	root.add_child(top)

	# Middle: player on the left, enemies on the right
	var middle := HBoxContainer.new()
	middle.add_theme_constant_override("separation", 24)
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(middle)

	var player := UI.panel()
	player.custom_minimum_size.x = 280
	var pbox := VBoxContainer.new()
	pbox.add_theme_constant_override("separation", 6)
	player.add_child(pbox)
	pbox.add_child(UI.label("THE LIBRARIAN", 22, UI.PAPER))
	portrait = TextureRect.new()
	portrait.texture = LIBRARIAN
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.custom_minimum_size = Vector2(LIBRARIAN.get_size()) * PX
	pbox.add_child(UI.centered(portrait))
	# Smog hangs over the portrait while Grok's Turbine Smog burns (_refresh() shows it).
	smog_fx = _sheet_rect(SMOG_CLOUD, 4)
	smog_fx.position = Vector2((portrait.custom_minimum_size.x - smog_fx.size.x) / 2.0, portrait.custom_minimum_size.y - smog_fx.size.y)
	smog_fx.visible = false
	smog_fx.modulate.a = 0.6  # see-through, so the librarian still shows behind it
	portrait.add_child(smog_fx)
	_animate_frames(smog_fx, 4, 0.8, 0)  # 0 loops = forever; stops when the screen closes
	# HP and Ink, Pokémon style: icon, bar, numbers on one row each.
	hp_text = UI.label("", 16)
	hp_bar = UI.bar(GameState.max_hp, GameState.hp, UI.INK)
	pbox.add_child(_bar_row("icons/heart.png", hp_bar, hp_text))
	ink_text = UI.label("", 16)
	ink_bar = UI.bar(GameState.max_ink, ink, UI.AI)
	pbox.add_child(_bar_row("icons/ink_drop.png", ink_bar, ink_text))
	status_box = VBoxContainer.new()
	status_box.add_theme_constant_override("separation", 2)
	pbox.add_child(status_box)
	middle.add_child(player)

	enemy_row = HBoxContainer.new()
	enemy_row.alignment = BoxContainer.ALIGNMENT_CENTER
	enemy_row.add_theme_constant_override("separation", 18)
	enemy_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_child(enemy_row)

	# Action menu, Pokémon style. One row per menu, only one visible at a time
	# (_show_menu() switches): the main menu's tabs, then each tab's actions + Back.
	# Button text is set by _refresh(), since the potion count changes.
	var main_row := _menu_row(root)
	main_row.add_child(UI.nowrap(UI.label("What will you do?", 18, UI.MUTED)))
	for m in MENU_ORDER:
		var tab := UI.button("", 20, 190)
		tab.icon = UI.tex(TAB_ICONS[m])
		tab.pressed.connect(_show_menu.bind(m))
		main_row.add_child(tab)
		tabs[m] = tab
	menu_rows[""] = main_row
	for m in MENU_ORDER:
		var row := _menu_row(root)
		row.add_child(UI.nowrap(UI.label(MENU_NAMES[m], 18, UI.GOLD)))
		for id in menus[m]:
			var b := UI.button("", 18, 170)
			b.icon = UI.tex(GameData.SPELLS[id]["icon"] if GameData.SPELLS.has(id) else ACTION_ICONS[id])
			b.tooltip_text = _action_tooltip(id)
			b.pressed.connect(_on_action.bind(id))
			row.add_child(b)
			buttons[id] = b
		var back := UI.button("Back (Esc)", 18, 130)
		back.icon = UI.tex("icons/back_arrow.png")
		back.pressed.connect(_show_menu.bind(""))
		row.add_child(back)
		menu_rows[m] = row
	_show_menu("")

	# Combat log
	var log_panel := UI.panel(UI.FRAME_LOG)
	log_panel.custom_minimum_size.y = 130  # tests/smoke_layout.gd checks the screen still fits 720 px
	log_box = RichTextLabel.new()
	log_box.bbcode_enabled = true
	log_box.scroll_following = true
	log_box.add_theme_font_size_override("normal_font_size", 17)
	log_box.add_theme_font_size_override("bold_font_size", 17)
	log_box.add_theme_color_override("default_color", UI.PAPER)
	log_panel.add_child(log_box)
	root.add_child(log_panel)


## One row of the player panel: an icon, a bar filling the space, the numbers.
func _bar_row(icon_path: String, bar: ProgressBar, numbers: Label) -> HBoxContainer:
	var row := UI.with_icon(icon_path, bar)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(UI.nowrap(numbers))
	numbers.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return row


## One centred row of menu buttons, added to the screen.
func _menu_row(parent: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	return row


## Shows one menu: "" is the main menu (the tabs), otherwise a tab's name.
func _show_menu(m: String) -> void:
	current_menu = m
	for key in menu_rows:
		menu_rows[key].visible = key == m


## The text on each tab, e.g. "Bag (3)".
func _tab_label(m: String) -> String:
	if m == "bag":
		return "Bag (%d)" % GameState.potions
	return MENU_NAMES[m]


## The text on each action button, e.g. "Palindrome (3 Ink)".
func _action_label(id: String) -> String:
	match id:
		"strike": return "Strike"
		"shoot": return "Shoot"
		"bookmark": return "Bookmark"
		"potion": return "Potion (%d)" % GameState.potions
	var spell: Dictionary = GameData.SPELLS[id]
	return "%s (%d Ink)" % [spell["name"], int(spell["cost"])]


## The text shown when hovering over a button. For spells this includes the
## literary device explanation (serious game element).
func _action_tooltip(id: String) -> String:
	match id:
		"strike": return "Sword (melee): %d damage to the enemy at the front." % STRIKE_DMG
		"shoot": return "Bow (ranged): %d damage to your target." % SHOOT_DMG
		"bookmark": return "Defend: block %d damage this turn and regain %d Ink." % [BOOKMARK_BLOCK, BOOKMARK_INK]
		"potion": return "Drink a health potion: heal %d HP. Doesn't end your turn. Buy them in the shop." % int(GameData.SHOP_ITEMS["potion"]["value"])
	var spell: Dictionary = GameData.SPELLS[id]
	return "%s\n\n%s" % [spell["effect"], spell["device"]]


## How much Ink an action costs (0 for Strike, Shoot and Bookmark).
func _cost(id: String) -> int:
	if GameData.SPELLS.has(id):
		return int(GameData.SPELLS[id]["cost"])
	return 0


# ------------------------------------------------------------------ drawing

## Redraws everything that can change: HP, Ink, statuses, enemy cards and
## which buttons are greyed out. Call it after anything changes.
func _refresh() -> void:
	turn_label.text = "Turn %d" % turn
	hp_bar.max_value = GameState.max_hp
	hp_bar.value = GameState.hp
	hp_text.text = "%d/%d" % [GameState.hp, GameState.max_hp]  # the heart icon says it's HP
	ink_bar.max_value = GameState.max_ink
	ink_bar.value = ink
	ink_text.text = "%d/%d" % [ink, GameState.max_ink]  # the ink-drop icon says it's Ink
	var statuses: Array = []  # [icon, text] pairs
	if block > 0:
		statuses.append(["icons/shield.png", "Block %d" % block])
	if burn_turns > 0:
		statuses.append(["icons/smog.png", "Smog: %d dmg, %d turns" % [burn_damage, burn_turns]])
	if hyperbole:
		statuses.append(["icons/hyperbole.png", "Hyperbole ready (x2)"])
	if GameState.damage_bonus > 0:
		statuses.append(["icons/sword.png", "Damage +%d" % GameState.damage_bonus])
	UI.clear(status_box)
	for s in statuses:
		status_box.add_child(UI.with_icon(s[0], UI.label(s[1], 16, UI.MUTED)))
	smog_fx.visible = burn_turns > 0

	_fix_target()
	UI.clear(enemy_row)
	var front: int = _front()
	for i in enemies.size():
		enemy_row.add_child(_enemy_card(enemies[i], i, i == front))

	for m in tabs:
		tabs[m].text = "%d  %s" % [MENU_ORDER.find(m) + 1, _tab_label(m)]
		tabs[m].disabled = busy or finished_fight
	for id in buttons:
		var b: Button = buttons[id]
		var menu: Array = menus[_menu_of(id)]
		b.text = "%d  %s" % [menu.find(id) + 1, _action_label(id)]
		var can_afford: bool = ink >= _cost(id)
		var usable: bool = true
		if id == "hyperbole":
			usable = not hyperbole
		elif id == "potion":
			usable = GameState.potions > 0 and GameState.hp < GameState.max_hp
		b.disabled = busy or finished_fight or not can_afford or not usable


# -------------------------------------------------------------- animations
## Impact pulse. Uses scale, not position: containers own their children's
## position and would snap it back. Always returns to scale 1, so overlapping
## calls can't leave it stuck mid-pulse.
func _shake(node: Control) -> void:
	node.pivot_offset = node.size / 2.0  # pulse from the centre, not the top-left corner
	var t := create_tween()
	t.tween_property(node, "scale", Vector2(1.15, 1.15), 0.05)
	t.tween_property(node, "scale", Vector2(0.85, 0.85), 0.05)
	t.tween_property(node, "scale", Vector2.ONE, 0.08)

## Tints a Control, then fades back to normal. Values above 1 brighten (a glow).
func _flash(node: Control, color: Color) -> void:
	node.modulate = color
	create_tween().tween_property(node, "modulate", Color.WHITE, 0.3)

## A number that floats up over a Control and fades out. It is parented to this
## screen, so it survives _refresh() rebuilding the enemy cards.
func _damage_popup(text: String, over: Control, color: Color) -> void:
	var popup := UI.nowrap(UI.label(text, 26, color))
	add_child(popup)
	# Small random x offset so multi-hit spells don't stack numbers on one spot.
	popup.position = over.global_position - global_position + Vector2(over.size.x / 2.0 - 10 + randf_range(-24, 24), -10)
	var t := create_tween().set_parallel()
	t.tween_property(popup, "position:y", popup.position.y - 50, 0.7)
	t.tween_property(popup, "modulate:a", 0.0, 0.7)
	t.chain().tween_callback(popup.queue_free)

## The centre of a Control in this screen's coordinates (where sprites are placed).
func _center_of(c: Control) -> Vector2:
	return c.global_position - global_position + c.size / 2.0

## An enemy's card. Its index matches the enemies array because _refresh() adds
## cards in order. Cards are only rebuilt by _refresh(), which player actions
## don't call until all their animations have finished.
func _card(e: Enemy) -> Control:
	return enemy_row.get_child(enemies.find(e))

## A sprite (not yet added anywhere) showing a sheet's first frame, drawn at
## PX size. Use _animate_frames() to play the sheet.
func _sheet_rect(tex: Texture2D, frames: int = 1) -> TextureRect:
	var atlas := AtlasTexture.new()
	atlas.atlas = tex
	atlas.region = Rect2(0, 0, tex.get_width() / frames, tex.get_height())
	var s := TextureRect.new()
	s.texture = atlas
	s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	s.stretch_mode = TextureRect.STRETCH_SCALE
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.size = atlas.region.size * PX
	s.custom_minimum_size = s.size  # so containers give it its full size
	s.pivot_offset = s.size / 2.0
	return s

## Puts a sprite on top of the combat screen, centred on a point. For a sheet
## (frames > 1) it shows the first frame; use _animate_frames() to play it.
## The caller frees it (or uses _burst(), which does).
func _sprite(tex: Texture2D, center: Vector2, frames: int = 1) -> TextureRect:
	var s := _sheet_rect(tex, frames)
	s.position = center - s.pivot_offset
	add_child(s)
	return s

## Steps a sheet sprite through all its frames in `duration` seconds, `loops`
## times (0 = forever). The tween belongs to the sprite, so it stops when the
## sprite is deleted (e.g. when _refresh() rebuilds the enemy cards).
func _animate_frames(s: TextureRect, frames: int, duration: float, loops: int = 1) -> Tween:
	var atlas: AtlasTexture = s.texture
	var fw: float = atlas.region.size.x
	var fh: float = atlas.region.size.y
	var t := s.create_tween().set_loops(loops)
	t.tween_method(func(f: float): atlas.region = Rect2(mini(int(f), frames - 1) * fw, 0, fw, fh), 0.0, float(frames), duration)
	return t

## Plays a sheet once at a point, then removes it. Call it without await to let
## it play in the background, or await it to wait until it ends.
func _burst(tex: Texture2D, frames: int, center: Vector2, duration: float) -> void:
	var s := _sprite(tex, center, frames)
	await _animate_frames(s, frames, duration).finished
	s.queue_free()

## Slides a sprite so its centre ends on `to`. Await it to wait until it arrives.
func _move(s: TextureRect, to: Vector2, duration: float) -> void:
	var t := create_tween()
	t.tween_property(s, "position", to - s.pivot_offset, duration)
	await t.finished


## Builds one enemy's card: name, sprite, HP bar, resistances, next move and
## description. The gold frame and bobbing arrow mark the current target;
## bosses get the ornate frame and a crown.
func _enemy_card(e: Enemy, index: int, is_front: bool) -> Control:
	var selected: bool = index == target and e.is_alive()
	var frame_def: Array = UI.FRAME_ENEMY
	if e.is_boss:
		frame_def = UI.FRAME_BOSS
	elif selected:
		frame_def = UI.FRAME_TARGET
	var card := UI.panel(frame_def)
	card.custom_minimum_size.x = 300 if e.is_boss else 220
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(_on_card_input.bind(index))
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)

	# Name row: a crown for a boss, a bobbing gold arrow on the target.
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 6)
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if e.is_boss:
		name_row.add_child(UI.icon("icons/boss_crown.png"))
	if selected:
		var marker := _sheet_rect(TARGET_MARKER, 4)
		name_row.add_child(marker)
		_animate_frames(marker, 4, 0.6, 0)  # loops until _refresh() rebuilds the card
	var tag: String = "FRONT  " if is_front and not e.is_boss else ""
	var name_label := UI.label(tag + e.display_name, 22 if e.is_boss else 19, e.color.lightened(0.3))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL  # lets a long name wrap
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(name_label)
	box.add_child(name_row)

	var sprite: Control
	var path: String = "%senemies/%s.png" % [UI.SPRITES, e.id]
	if e.is_boss:
		path = "%sbosses/boss_%s.png" % [UI.SPRITES, e.id]
	if ResourceLoader.exists(path):
		var tr := TextureRect.new()
		tr.texture = load(path)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = tr.texture.get_size() * PX
		sprite = tr
	else:
		# No sprite yet (e.g. a boss before its art is added): a box in its colour.
		var placeholder := ColorRect.new()
		placeholder.color = e.color
		placeholder.custom_minimum_size = Vector2(120, 120) if e.is_boss else Vector2(96, 96)
		sprite = placeholder
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sprite_holder := UI.centered(sprite)
	sprite_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(sprite_holder)

	if not e.is_alive():
		box.add_child(UI.label("DELETED", 20, UI.MUTED))
		card.modulate = Color(1, 1, 1, 0.35)
		return card

	box.add_child(UI.bar(e.max_hp, e.hp, UI.INK))
	var hp_line := "HP %d / %d" % [e.hp, e.max_hp]
	if e.block > 0:
		hp_line += "   Block %d" % e.block
	box.add_child(UI.label(hp_line, 16))

	var res_line := _resist_text(e)
	if res_line != "":
		box.add_child(UI.label(res_line, 14, UI.MUTED))
	box.add_child(UI.label("Next: " + e.intent_text(), 17, UI.INK.lightened(0.25)))
	if e.blurb != "":
		box.add_child(UI.label(e.blurb, 13, UI.MUTED))
	return card


## Turns an enemy's resistances into text, e.g. "Resists melee. Weak to ranged".
func _resist_text(e: Enemy) -> String:
	var resists: Array = []
	var weak: Array = []
	for dtype in e.resist:
		if float(e.resist[dtype]) < 1.0:
			resists.append(dtype)
		elif float(e.resist[dtype]) > 1.0:
			weak.append(dtype)
	var parts: Array = []
	if resists.size() > 0:
		parts.append("Resists " + ", ".join(PackedStringArray(resists)))
	if weak.size() > 0:
		parts.append("Weak to " + ", ".join(PackedStringArray(weak)))
	return ". ".join(PackedStringArray(parts))


## Adds a line to the combat log at the bottom. Supports BBCode colours,
## e.g. _log("[color=#ff0000]Ouch[/color]").
func _log(text: String) -> void:
	log_box.append_text(text + "\n")


# ------------------------------------------------------------------ input

## Clicking an enemy card makes it the target.
func _on_card_input(event: InputEvent, index: int) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		if enemies[index].is_alive():
			target = index
			# Deferred so the card isn't rebuilt while it is handling its own click.
			call_deferred("_refresh")


## The tab an action lives in, e.g. "strike" -> "attack".
func _menu_of(id: String) -> String:
	for m in menus:
		if menus[m].has(id):
			return m
	return ""


## Keyboard shortcuts, matching the numbers on the buttons: on the main menu
## 1-3 open a tab; inside a tab they press its buttons. Esc/Backspace go back.
## Greyed-out buttons can't be pressed by key either.
func _unhandled_key_input(event: InputEvent) -> void:
	if busy or finished_fight:
		return
	var key := event as InputEventKey
	if not key or not key.pressed or key.echo:
		return
	if key.keycode == KEY_ESCAPE or key.keycode == KEY_BACKSPACE:
		_show_menu("")
		get_viewport().set_input_as_handled()
		return
	var n: int = key.keycode - KEY_1
	var options: Array = MENU_ORDER if current_menu == "" else menus[current_menu]
	if n < 0 or n >= options.size():
		return
	if current_menu == "":
		_show_menu(options[n])
	elif not buttons[options[n]].disabled:
		_on_action(options[n])
	get_viewport().set_input_as_handled()


## If the target died, move the target to the front enemy.
func _fix_target() -> void:
	if target < 0 or target >= enemies.size() or not enemies[target].is_alive():
		target = _front()


## Index of the front enemy: the first one still alive.
func _front() -> int:
	for i in enemies.size():
		if enemies[i].is_alive():
			return i
	return 0


## True when every enemy is dead, so the floor is cleared.
func _all_dead() -> bool:
	for e in enemies:
		if e.is_alive():
			return false
	return true


# ------------------------------------------------------------------ player actions

## THE PLAYER'S TURN. Called when an action button (or key 1-9) is pressed.
## Pays the Ink cost, explains the spell the first time, then does the action.
## Each branch of "match id" is one action. To add a spell, copy a branch.
func _on_action(id: String) -> void:
	if busy or finished_fight:
		return
	if id == "potion":
		_show_menu("")
		_drink_potion()
		return  # free action: the turn continues
	var cost: int = _cost(id)
	if ink < cost:
		_log("[color=#%s]Not enough Ink.[/color]" % UI.MUTED.to_html(false))
		return
	ink -= cost
	if GameData.SPELLS.has(id):
		stats["spells_cast"] += 1
		_explain_spell(id)

	# Lock input while the animation plays. The enemy turn (or Hyperbole) unlocks
	# it again. Buttons are disabled directly rather than via _refresh(), because
	# _refresh() rebuilds the enemy cards and the animations need their positions.
	# Back to the main menu, like Pokémon, ready for the next turn.
	busy = true
	for b in buttons.values() + tabs.values():
		b.disabled = true
	_show_menu("")
	_shake(portrait)

	# Each branch plays its animation and deals damage when the effect lands.
	# The enemy is picked at the start, so clicking another card mid-animation
	# doesn't redirect a spell that is already flying.
	match id:
		# Melee: always the front enemy. The quill-blade swings across its card.
		"strike":
			var e: Enemy = enemies[_front()]
			var mult: float = _take_hyperbole()
			var grip: Vector2 = _center_of(_card(e)) + Vector2(0, 40)
			var blade := _sprite(QUILL_BLADE, grip)
			blade.pivot_offset = Vector2(blade.size.x / 2.0, blade.size.y)  # swing around the grip
			blade.position = grip - blade.pivot_offset
			blade.rotation = -1.2
			var swing := create_tween()
			swing.tween_property(blade, "rotation", 1.2, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			await swing.finished
			blade.queue_free()
			_hit(e, STRIKE_DMG + GameState.damage_bonus, "melee", mult, "Strike")
		# Ranged: an ink arrow flies to whichever enemy is targeted.
		"shoot":
			var e: Enemy = enemies[target]
			var from := _center_of(portrait)
			var to := _center_of(_card(e))
			var arrow := _sprite(INK_ARROW, from)
			arrow.rotation = (to - from).angle()  # the art points right, so this aims it
			await _move(arrow, to, 0.25)
			arrow.queue_free()
			_hit(e, SHOOT_DMG + GameState.damage_bonus, "ranged", _take_hyperbole(), "Shoot")
		# Defend: block this turn and get some Ink back. A bookmark shield shimmers.
		"bookmark":
			block += BOOKMARK_BLOCK
			ink = mini(GameState.max_ink, ink + BOOKMARK_INK)
			_log("You mark your place and brace. Block %d, +%d Ink." % [BOOKMARK_BLOCK, BOOKMARK_INK])
			_flash(portrait, Color(2, 2, 2))  # white glow: bracing
			await _burst(BOOKMARK_SHIELD, 4, _center_of(portrait), 0.5)
		# Free action: doubles the next attack, costs a little HP.
		"hyperbole":
			hyperbole = true
			GameState.hp = maxi(1, GameState.hp - HYPERBOLE_HP_COST)
			_log("You exaggerate wildly. Your next attack will be TWICE as strong. (-%d HP)" % HYPERBOLE_HP_COST)
			_flash(portrait, Color(2.5, 2, 0.6))  # gold glow: powered up
			await _burst(HYPERBOLE_BURST, 6, _center_of(portrait), 0.45)
			busy = false
			_refresh()
			return  # free action: the turn continues
		# Three spinning letters fly at the target, like three words starting with the same sound.
		"alliteration":
			var e: Enemy = enemies[target]
			var mult: float = _take_hyperbole()
			var dmg: int = ALLITERATION_DMG + int(GameState.damage_bonus * 0.5)
			for _i in 3:
				if not e.is_alive():
					break
				var glyph := _sprite(ALLITERATION_GLYPH, _center_of(portrait), 4)
				_animate_frames(glyph, 4, 0.12, 2)
				await _move(glyph, _center_of(_card(e)), 0.24)
				glyph.queue_free()
				_hit(e, dmg, "literature", mult, "Alliteration")
		# One ink wave sweeps back-to-front, then front-to-back: the same both ways,
		# like a palindrome. The art is mirror-symmetrical, so it never needs flipping.
		"palindrome":
			var mult: float = _take_hyperbole()
			var dmg: int = PALINDROME_DMG + int(GameState.damage_bonus * 0.5)
			var order: Array = []
			for i in range(enemies.size() - 1, -1, -1):
				order.append(i)
			for i in enemies.size():
				order.append(i)
			var wave := _sprite(PALINDROME_WAVE, _center_of(portrait))
			for i in order:
				if not enemies[i].is_alive():
					continue
				await _move(wave, _center_of(_card(enemies[i])), 0.18)
				_hit(enemies[i], dmg, "literature", mult, "Palindrome")
			wave.queue_free()
		# Opens the typing challenge; the turn ends when it closes.
		"recite":
			_start_recite()
			return  # the typing challenge ends the turn when it closes
	_after_player_action()


## Free action: drinks a health potion from the bag (GameState.potions).
## Heals up to the potion's value without going over max HP.
func _drink_potion() -> void:
	if GameState.potions <= 0 or GameState.hp >= GameState.max_hp:
		return
	GameState.potions -= 1
	var heal: int = mini(GameState.max_hp - GameState.hp, int(GameData.SHOP_ITEMS["potion"]["value"]))
	GameState.hp += heal
	_log("[color=#%s]You drink a health potion: +%d HP.[/color]" % [UI.GOOD.to_html(false), heal])
	_shake(portrait)
	_flash(portrait, Color(1, 2.5, 1))  # green glow: healed
	_burst(HEAL_SPARKLE, 5, _center_of(portrait), 0.5)
	_damage_popup("+%d" % heal, portrait, UI.GOOD)
	_refresh()


## Returns 2.0 if Hyperbole is active (and uses it up), otherwise 1.0.
## Every attack calls this once, so all of its hits get doubled.
func _take_hyperbole() -> float:
	if hyperbole:
		hyperbole = false
		return 2.0
	return 1.0


## The first time each spell is cast in a run, writes its literary device
## explanation in the log. This is part of the serious game element.
func _explain_spell(id: String) -> void:
	if GameState.spells_seen.has(id):
		return
	GameState.spells_seen[id] = true
	var spell: Dictionary = GameData.SPELLS[id]
	_log("[color=#%s][b]%s[/b]: %s[/color]" % [UI.GOLD.to_html(false), spell["name"], spell["device"]])


## Deals damage from the player to one enemy. ALL player damage goes through here.
##   base        - damage before modifiers
##   damage_type - "melee", "ranged" or "literature" (checked against resistances)
##   mult        - extra multiplier (2.0 from Hyperbole)
##   source      - the action's name, for the log
## Block absorbs damage first. Returns the damage actually dealt to HP.
func _hit(e: Enemy, base: int, damage_type: String, mult: float, source: String) -> int:
	if not e.is_alive():
		return 0
	var type_mult: float = e.damage_multiplier(damage_type)
	var dmg: int = int(round(float(base) * mult * type_mult))
	var absorbed: int = mini(e.block, dmg)
	e.block -= absorbed
	dmg -= absorbed
	e.hp = maxi(0, e.hp - dmg)
	stats["dmg_" + damage_type] += dmg

	var note: String = ""
	if type_mult < 1.0:
		note = " [color=#%s](resisted)[/color]" % UI.MUTED.to_html(false)
	elif type_mult > 1.0:
		note = " [color=#%s](weak spot!)[/color]" % UI.GOOD.to_html(false)
	if absorbed > 0:
		note += " [color=#%s](%d blocked)[/color]" % [UI.MUTED.to_html(false), absorbed]
	_log("%s hits %s for %d.%s" % [source, e.display_name, dmg, note])

	# Every player hit: an ink splatter on the enemy's card and a floating number.
	var card := _card(e)
	_burst(INK_HIT, 5, _center_of(card), 0.3)
	_damage_popup(str(dmg), card, UI.GOOD)

	if not e.is_alive():
		if e.is_boss:
			var data: Dictionary = GameData.boss_for_floor(GameState.floor_num)
			_log("[color=#%s][b]%s[/b]: \"%s\"[/color]" % [e.color.to_html(false), e.display_name, data["defeat"]])
		_log("[color=#%s]%s has been deleted.[/color]" % [UI.GOOD.to_html(false), e.display_name])
		_burst(DELETED, 6, _center_of(card), 0.6)  # it breaks apart into pixels
	return dmg


## Opens the typing pop-up for the Recite spell with a random quote.
## The fight pauses (busy = true) until the pop-up sends "done".
func _start_recite() -> void:
	busy = true
	_refresh()
	var quote: Dictionary = GameData.QUOTES[randi() % GameData.QUOTES.size()]
	var popup = TypingChallenge.new()
	popup.setup(quote)
	popup.done.connect(_on_recite_done.bind(quote))
	add_child(popup)
	popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Called when the typing pop-up closes. accuracy is 0.0-1.0; damage scales
## with it, and 98%+ is a "perfect recital" with a 25% bonus.
func _on_recite_done(accuracy: float, quote: Dictionary) -> void:
	# busy stays true through the blast; the enemy turn unlocks input afterwards.
	stats["recite_attempts"] += 1
	stats["recite_total"] += accuracy
	var dmg: float = float(RECITE_DMG + GameState.damage_bonus) * accuracy
	if accuracy >= 0.98:
		dmg *= 1.25
		_log("[color=#%s]A perfect recital![/color]" % UI.GOOD.to_html(false))
	elif accuracy < 0.3:
		_log("You stumble over the words.")
	_log("[i]\"%s\"[/i]  %s. Accuracy %d%%." % [quote["line"], quote["source"], int(round(accuracy * 100.0))])
	# The book bursts open over the target; damage lands as the pages fly out.
	var e: Enemy = enemies[target]
	_burst(RECITE_BLAST, 6, _center_of(_card(e)), 0.5)
	await get_tree().create_timer(0.2).timeout
	_hit(e, int(round(dmg)), "literature", _take_hyperbole(), "Recite")
	_after_player_action()


## After the player acts: check for a win, otherwise it's the enemies' turn.
func _after_player_action() -> void:
	_refresh()
	if _all_dead():
		_win()
	else:
		_enemy_turn()


# ------------------------------------------------------------------ enemy turn

## THE ENEMIES' TURN. Each living enemy acts with a short pause so the
## player can follow it. Then the player's next turn starts: block resets,
## smog ticks, Ink comes back, and enemies choose their next moves.
## "await" means "wait here for this to finish before carrying on".
func _enemy_turn() -> void:
	busy = true
	_refresh()
	await get_tree().create_timer(0.4).timeout
	for e in enemies:
		if e.is_alive():
			await _enemy_act(e)
			if GameState.hp <= 0:
				_lose()
				return

	# Start of the player's next turn: block resets to the player's armour.
	block = GameState.armour
	turn += 1
	if burn_turns > 0:
		GameState.hp -= burn_damage
		burn_turns -= 1
		_log("The smog burns your lungs: -%d HP." % burn_damage)
		if GameState.hp <= 0:
			_lose()
			return
	ink = mini(GameState.max_ink, ink + GameState.INK_PER_TURN)
	for e in enemies:
		if e.is_alive():
			e.choose_intent()
	busy = false
	_refresh()


## One enemy does its chosen move. Each "kind" from game_data.gd has a branch
## here. To add a new kind of move, add a branch here and a matching line in
## enemy.gd -> intent_text().
func _enemy_act(e: Enemy) -> void:
	e.block = 0
	var m: Dictionary = e.intent
	var move_name: String = m.get("name", "???")
	var value: int = int(m.get("value", 0))
	var at: Vector2 = _center_of(_card(e))  # where this enemy's effects play
	match str(m.get("kind", "attack")):
		"attack":
			for _i in int(m.get("hits", 1)):
				if randf() < float(m.get("miss", 0.0)):
					_log("%s's %s misses: it confidently describes a librarian who isn't there." % [e.display_name, move_name])
				else:
					_hurt_player(value + e.attack_bonus, e, move_name)
		"block":
			e.block += value
			_log("%s uses %s and gains %d block." % [e.display_name, move_name, value])
			_burst(ENEMY_SHIELD, 4, at, 0.4)
		"heal":
			e.hp = mini(e.max_hp, e.hp + value)
			_log("%s uses %s and heals %d." % [e.display_name, move_name, value])
			_burst(HEAL_SPARKLE, 5, at, 0.5)
		"steal_ink":
			_hurt_player(value + e.attack_bonus, e, move_name)
			var stolen: int = mini(ink, int(m.get("ink", 1)))
			ink -= stolen
			if stolen > 0:
				_log("%s steals %d Ink." % [e.display_name, stolen])
		"burn":
			burn_turns = int(m.get("turns", 1))
			burn_damage = value
			_log("%s uses %s. The air turns thick and grey." % [e.display_name, move_name])
		"buff":
			e.attack_bonus += value
			_log("%s uses %s. Its attacks now deal +%d." % [e.display_name, move_name, e.attack_bonus])
			_burst(POWER_UP, 5, at, 0.5)
		"charge":
			_log("%s uses %s. Something enormous is powering up..." % [e.display_name, move_name])
			_burst(POWER_UP, 5, at, 0.5)
	_refresh()
	await get_tree().create_timer(0.5).timeout


## Deals damage to the player. The player's block absorbs it first.
func _hurt_player(amount: int, e: Enemy, move_name: String) -> void:
	var absorbed: int = mini(block, amount)
	block -= absorbed
	var dmg: int = amount - absorbed
	GameState.hp = maxi(0, GameState.hp - dmg)
	var note: String = ""
	if absorbed > 0:
		note = " (%d blocked)" % absorbed
	_log("[color=#%s]%s's %s hits you for %d.%s[/color]" % [UI.INK.lightened(0.3).to_html(false), e.display_name, move_name, dmg, note])

	# Enemy damage: portrait jabs back, number floats up in red.
	_shake(portrait)
	_flash(portrait, Color(2.5, 1, 1))
	_burst(GLITCH_HIT, 5, _center_of(portrait), 0.3)
	_damage_popup(str(dmg), portrait, UI.INK.lightened(0.3))


# ------------------------------------------------------------------ end of fight

## Sends this fight's numbers to the playtest spreadsheet (analytics.gd).
func _record(result: String) -> void:
	var names: Array = []
	for e in enemies:
		names.append(e.display_name)
	var attempts: int = int(stats["recite_attempts"])
	var avg: float = 0.0
	if attempts > 0:
		avg = float(stats["recite_total"]) / float(attempts)
	Analytics.log_event("fight", {
		"floor": GameState.floor_num,
		"detail": " + ".join(PackedStringArray(names)),
		"turns": turn,
		"result": result,
		"player_hp": GameState.hp,
		"dmg_melee": stats["dmg_melee"],
		"dmg_ranged": stats["dmg_ranged"],
		"dmg_literature": stats["dmg_literature"],
		"spells_cast": stats["spells_cast"],
		"recite_attempts": attempts,
		"recite_avg_accuracy": snappedf(avg, 0.01),
		"seconds": int((Time.get_ticks_msec() - start_msec) / 1000.0),
	})


## Floor cleared: log it, remember the boss if there was one, wait a moment
## so the player sees the result, then tell main.gd.
func _win() -> void:
	finished_fight = true
	_refresh()
	_record("win")
	var boss_id: String = ""
	if GameData.is_boss_floor(GameState.floor_num):
		boss_id = enemies[0].id
		GameState.bosses_defeated.append(boss_id)
	var coins: int = GameState.coins_for_floor(GameState.floor_num)
	GameState.coins += coins
	_log("[color=#%s][b]Floor cleared.[/b] +%d coins.[/color]" % [UI.GOOD.to_html(false), coins])
	await get_tree().create_timer(1.6).timeout
	won.emit(boss_id)


## Player died: log it, wait a moment, then tell main.gd to show game over.
func _lose() -> void:
	finished_fight = true
	busy = false
	_refresh()
	_record("loss")
	_log("[color=#%s][b]Your pages scatter into the void...[/b][/color]" % UI.INK.to_html(false))
	await get_tree().create_timer(1.6).timeout
	lost.emit()
