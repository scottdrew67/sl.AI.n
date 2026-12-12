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
const INK_ARROW := preload("res://assets/sprites/ink_arrow.png")          # points right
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

# ---- The librarian's animations (assets/sprites/librarian/). Every frame is
# 64x64 with her feet on the same spot, facing right.
# name -> [sheet, frame count, frames per second]. idle and walk loop; the
# others play once and go back to idle.
const LIB := {
	"idle": [preload("res://assets/sprites/librarian/librarian_idle.png"), 4, 4.0],
	"walk": [preload("res://assets/sprites/librarian/librarian_walk.png"), 6, 10.0],
	"sword": [preload("res://assets/sprites/librarian/librarian_sword.png"), 6, 12.0],
	"bow": [preload("res://assets/sprites/librarian/librarian_bow.png"), 5, 10.0],
	"cast": [preload("res://assets/sprites/librarian/librarian_cast.png"), 5, 10.0],
	"defend": [preload("res://assets/sprites/librarian/librarian_defend.png"), 3, 8.0],
	"hurt": [preload("res://assets/sprites/librarian/librarian_hurt.png"), 3, 10.0],
	"drink": [preload("res://assets/sprites/librarian/librarian_drink.png"), 4, 8.0],
}
const LIB_LOOPING := ["idle", "walk"]
const LIB_FRAME := 64
# The frame (counting from 1) where each action lands: the sword hits, the
# arrow leaves the bow, the spell leaves the book.
const LIB_IMPACT_FRAME := 4
# Characters on the stage (the librarian, enemies, bosses) are drawn this many
# times their pixel size: bigger than the effects (PX), Pokémon style.
const STAGE_PX := 3.0
# Her frames are empty above row 14 except when the sword goes up, so her slot
# on the stage starts there (the nameplate sits just above her head) and the
# sprite pokes out above the slot only mid-swing.
const LIB_HEAD := 14
# Where her bow and book are at the impact frame, in frame pixels from the
# centre of her slot (multiplied by STAGE_PX where it's used).
const LIB_HAND := Vector2(18, -3)
# Height of the floor strip the characters stand on.
const FLOOR_H := 28
# How fast she walks to the front enemy and back (pixels per second).
const WALK_SPEED := 700.0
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
# The librarian's spot on the stage: a fixed slot holding her sprite. Effects
# aim at it (arrows leave from it, enemy hits land on it).
var portrait: Control
# The librarian's animated sprite inside the slot. lib_atlas picks the frame;
# lib_tween steps through the frames (see _lib_play()).
var lib_sprite: TextureRect
var lib_atlas: AtlasTexture
var lib_tween: Tween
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
# One entry per enemy (same order as enemies): its sprite and nameplate parts
# on the stage. Built once by _enemy_unit(), updated in place by _refresh(),
# so HP bars can slide down and effects always know where an enemy stands.
var units: Array = []
# The librarian's nameplate above her on the stage (see _nameplate()).
var mc_plate: Dictionary = {}
# Nameplate borders: grey, or gold on the current target.
var plate_normal: StyleBoxFlat
var plate_target: StyleBoxFlat
var log_box: RichTextLabel
var hp_bar: ProgressBar
var hp_text: Label
var ink_bar: ProgressBar
var ink_text: Label
var status_box: GridContainer  # icon + text per status, two columns, rebuilt by _refresh()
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
##   top bar (floor + turn) / the stage (librarian + enemies on the floor) /
##   action menu / combat log + the librarian's stats (bottom-right)
## Enemy and boss sprites are loaded by _enemy_unit() from assets/sprites/.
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

	# The stage, Pokémon style: the librarian on the left and the enemies on
	# the right, standing on a floor strip, each with a nameplate above them.
	plate_normal = _plate_style(UI.MUTED.darkened(0.3))
	plate_target = _plate_style(UI.GOLD)
	var stage := Control.new()
	stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(stage)
	var floor_strip := ColorRect.new()
	floor_strip.color = Color(UI.BG, 0.75)
	floor_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(floor_strip)
	floor_strip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	floor_strip.offset_top = -FLOOR_H
	var floor_edge := ColorRect.new()  # a faint line along the floor's front edge
	floor_edge.color = Color(UI.MUTED, 0.35)
	floor_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floor_strip.add_child(floor_edge)
	floor_edge.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	floor_edge.offset_bottom = 2

	var stage_row := HBoxContainer.new()
	stage_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(stage_row)
	stage_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage_row.offset_left = 40
	stage_row.offset_right = -40
	stage_row.offset_bottom = -FLOOR_H / 2.0  # feet stand halfway into the floor strip

	# The librarian: her nameplate, then a fixed slot with her 64x64 frames at
	# STAGE_PX, starting LIB_HEAD rows down so the nameplate sits over her head.
	var mc := VBoxContainer.new()
	mc.alignment = BoxContainer.ALIGNMENT_END
	mc.size_flags_vertical = Control.SIZE_SHRINK_END
	mc.add_theme_constant_override("separation", 4)
	mc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mc_plate = _nameplate("THE LIBRARIAN", UI.PAPER, 220, GameState.max_hp, GameState.hp)
	mc.add_child(mc_plate["box"])
	portrait = Control.new()
	portrait.custom_minimum_size = Vector2(LIB_FRAME, LIB_FRAME - LIB_HEAD) * STAGE_PX
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lib_atlas = AtlasTexture.new()
	lib_sprite = TextureRect.new()
	lib_sprite.texture = lib_atlas
	lib_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lib_sprite.stretch_mode = TextureRect.STRETCH_SCALE
	lib_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lib_sprite.size = Vector2(LIB_FRAME, LIB_FRAME) * STAGE_PX
	lib_sprite.position.y = -LIB_HEAD * STAGE_PX
	portrait.add_child(lib_sprite)
	mc.add_child(portrait)
	stage_row.add_child(mc)
	_lib_play("idle")
	# Smog hangs around her feet while Grok's Turbine Smog burns (_refresh() shows it).
	smog_fx = _sheet_rect(SMOG_CLOUD, 4)
	smog_fx.position = Vector2((portrait.custom_minimum_size.x - smog_fx.size.x) / 2.0, portrait.custom_minimum_size.y - smog_fx.size.y)
	smog_fx.visible = false
	smog_fx.modulate.a = 0.6  # see-through, so the librarian still shows behind it
	portrait.add_child(smog_fx)
	_animate_frames(smog_fx, 4, 0.8, 0)  # 0 loops = forever; stops when the screen closes

	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_row.add_child(gap)

	# The enemies, front (index 0) nearest the librarian.
	enemy_row = HBoxContainer.new()
	enemy_row.size_flags_vertical = Control.SIZE_SHRINK_END
	enemy_row.add_theme_constant_override("separation", 28)
	enemy_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_row.add_child(enemy_row)
	for i in enemies.size():
		units.append(_enemy_unit(enemies[i], i))
		enemy_row.add_child(units[i]["root"])
	# The stage is a plain Control, so tell the layout how tall the characters are.
	stage.custom_minimum_size.y = stage_row.get_combined_minimum_size().y + FLOOR_H / 2.0 + 4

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

	# Bottom: the combat log, and the librarian's stats in the bottom-right corner.
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 16)
	root.add_child(bottom)
	var log_panel := UI.panel(UI.FRAME_LOG)
	log_panel.custom_minimum_size.y = 130  # tests/smoke_layout.gd checks the screen still fits 720 px
	log_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	log_box = RichTextLabel.new()
	log_box.bbcode_enabled = true
	log_box.scroll_following = true
	log_box.add_theme_font_size_override("normal_font_size", 17)
	log_box.add_theme_font_size_override("bold_font_size", 17)
	log_box.add_theme_color_override("default_color", UI.PAPER)
	log_panel.add_child(log_box)
	bottom.add_child(log_panel)

	var stats_panel := UI.panel()
	stats_panel.custom_minimum_size.x = 440
	var sbox := VBoxContainer.new()
	sbox.add_theme_constant_override("separation", 6)
	stats_panel.add_child(sbox)
	# HP and Ink, Pokémon style: icon, bar, numbers on one row each.
	hp_text = UI.label("", 16)
	hp_bar = UI.bar(GameState.max_hp, GameState.hp, UI.INK)
	sbox.add_child(_bar_row("icons/heart.png", hp_bar, hp_text))
	ink_text = UI.label("", 16)
	ink_bar = UI.bar(GameState.max_ink, ink, UI.AI)
	sbox.add_child(_bar_row("icons/ink_drop.png", ink_bar, ink_text))
	status_box = GridContainer.new()
	status_box.columns = 2
	status_box.add_theme_constant_override("h_separation", 14)
	status_box.add_theme_constant_override("v_separation", 2)
	sbox.add_child(status_box)
	bottom.add_child(stats_panel)


## One row of the stats box: an icon, a bar filling the space, the numbers.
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

## Updates everything that can change: HP and Ink (bars slide to their new
## values), statuses, the enemies' nameplates and which buttons are greyed out.
## Nothing is rebuilt, so it's cheap: call it after anything changes.
func _refresh() -> void:
	turn_label.text = "Turn %d" % turn
	_set_bar(hp_bar, GameState.max_hp, GameState.hp)
	hp_text.text = "%d/%d" % [GameState.hp, GameState.max_hp]  # the heart icon says it's HP
	_set_bar(mc_plate["bar"], GameState.max_hp, GameState.hp)
	mc_plate["numbers"].text = hp_text.text
	_set_bar(ink_bar, GameState.max_ink, ink)
	ink_text.text = "%d/%d" % [ink, GameState.max_ink]  # the ink-drop icon says it's Ink
	var statuses: Array = []  # [icon, text] pairs
	if block > 0:
		statuses.append(["icons/shield.png", "Block %d" % block])
	if burn_turns > 0:
		statuses.append(["icons/smog.png", "Smog %d dmg, %d turns" % [burn_damage, burn_turns]])
	if hyperbole:
		statuses.append(["icons/hyperbole.png", "Next attack x2"])
	if GameState.damage_bonus > 0:
		statuses.append(["icons/sword.png", "Damage +%d" % GameState.damage_bonus])
	UI.clear(status_box)
	for s in statuses:
		status_box.add_child(UI.with_icon(s[0], UI.label(s[1], 15, UI.MUTED)))
	smog_fx.visible = burn_turns > 0

	_fix_target()
	var front: int = _front()
	for i in enemies.size():
		_update_unit(enemies[i], units[i], i == target and enemies[i].is_alive(), i == front)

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
## Tints a Control, then fades back to normal. Values above 1 brighten (a glow).
func _flash(node: Control, color: Color) -> void:
	node.modulate = color
	create_tween().tween_property(node, "modulate", Color.WHITE, 0.3)

## A number that floats up over a Control and fades out. It is parented to the
## screen itself, so it's drawn on top of everything.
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

## An enemy's sprite on the stage: where its hits, effects and damage numbers
## play. Enemies are built once per fight, so it never moves or changes.
func _body(e: Enemy) -> Control:
	return units[enemies.find(e)]["sprite"]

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
## sprite is deleted (or the combat screen closes).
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


## Plays one of the librarian's animations (a name in LIB). idle and walk loop;
## the others play once, then she goes back to idle. Starting a new one stops
## the old one. To wait for the moment an action lands: await _lib_impact(name).
func _lib_play(anim: String) -> void:
	var sheet: Texture2D = LIB[anim][0]
	var frames: int = LIB[anim][1]
	var fps: float = LIB[anim][2]
	var looping: bool = anim in LIB_LOOPING
	lib_atlas.atlas = sheet
	lib_atlas.region = Rect2(0, 0, LIB_FRAME, LIB_FRAME)
	if lib_tween:
		lib_tween.kill()
	# Bound to the sprite, so it stops when the combat screen closes.
	lib_tween = lib_sprite.create_tween().set_loops(0 if looping else 1)
	lib_tween.tween_method(
		func(f: float) -> void: lib_atlas.region = Rect2(mini(int(f), frames - 1) * LIB_FRAME, 0, LIB_FRAME, LIB_FRAME),
		0.0, float(frames), frames / fps)
	if not looping:
		lib_tween.finished.connect(_lib_play.bind("idle"))


## Waits from the start of an animation until its impact frame (LIB_IMPACT_FRAME).
func _lib_impact(anim: String) -> void:
	await get_tree().create_timer((LIB_IMPACT_FRAME - 1) / float(LIB[anim][2])).timeout


## Waits for an animation's frames after the impact frame to finish.
func _lib_rest(anim: String) -> void:
	var after: int = int(LIB[anim][1]) - (LIB_IMPACT_FRAME - 1)
	await get_tree().create_timer(after / float(LIB[anim][2])).timeout


## A stand-in for the librarian on top of the whole screen, exactly over her
## spot on the stage, showing the same frames (it shares lib_atlas). Used to
## walk her across the screen: the real sprite is hidden meanwhile, because the
## stage's layout would pin it in place and the enemies would be drawn over it.
func _lib_stand_in() -> TextureRect:
	var s := TextureRect.new()
	s.texture = lib_atlas
	s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	s.stretch_mode = TextureRect.STRETCH_SCALE
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.size = lib_sprite.size
	s.position = lib_sprite.global_position - global_position
	add_child(s)
	lib_sprite.visible = false
	return s


## Walks the stand-in to x (its left edge, in screen pixels), facing the way it goes.
func _lib_walk(s: TextureRect, to_x: float) -> void:
	s.flip_h = to_x < s.position.x
	_lib_play("walk")
	var t := create_tween()
	t.tween_property(s, "position:x", to_x, absf(to_x - s.position.x) / WALK_SPEED)
	await t.finished
	s.flip_h = false


## A nameplate border: a crisp 2 px line round a dark, slightly see-through box.
func _plate_style(border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(UI.BG, 0.85)
	s.border_color = border
	s.set_border_width_all(2)
	s.set_content_margin_all(6)
	return s


## A small box shown above a character on the stage: its name, then its HP bar
## with the numbers beside it. Returns its parts so _refresh() can update them:
## "box", "col" (add more lines here), "name_row", "bar", "numbers".
func _nameplate(title: String, color: Color, width: int, max_hp: int, hp: int) -> Dictionary:
	var box := PanelContainer.new()
	box.custom_minimum_size.x = width
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel", plate_normal)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(col)
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 4)
	name_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_row.add_child(UI.nowrap(UI.label(title, 16, color)))
	col.add_child(name_row)
	var bar := UI.bar(max_hp, hp, UI.INK)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var numbers := UI.nowrap(UI.label("%d/%d" % [hp, max_hp], 14))
	numbers.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var bar_row := HBoxContainer.new()
	bar_row.add_theme_constant_override("separation", 6)
	bar_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar_row.add_child(bar)
	bar_row.add_child(numbers)
	col.add_child(bar_row)
	return {"box": box, "col": col, "name_row": name_row, "bar": bar, "numbers": numbers}


## One enemy on the stage, built once per fight: a bobbing gold arrow (shown
## on the target), its nameplate (with its next move under the bar), and its
## sprite standing on the floor. Click it to target it; hover over it to see its
## resistances and description. Returns its parts (see units).
func _enemy_unit(e: Enemy, index: int) -> Dictionary:
	var root := VBoxContainer.new()
	root.alignment = BoxContainer.ALIGNMENT_END
	root.size_flags_vertical = Control.SIZE_SHRINK_END
	root.add_theme_constant_override("separation", 4)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	root.gui_input.connect(_on_card_input.bind(index))
	var tip: Array = []
	if _resist_text(e) != "":
		tip.append(_resist_text(e))
	if e.blurb != "":
		tip.append(e.blurb)
	root.tooltip_text = "\n".join(PackedStringArray(tip))

	var marker := _sheet_rect(TARGET_MARKER, 4)
	marker.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(marker)
	_animate_frames(marker, 4, 0.6, 0)  # loops for the whole fight; _refresh() hides it

	var u := _nameplate(e.display_name, e.color.lightened(0.3), 240 if e.is_boss else 200, e.max_hp, e.hp)
	# A crown for a boss; a sword on the front enemy (the only one Strike reaches).
	if e.is_boss:
		var crown := UI.icon("icons/boss_crown.png")
		u["name_row"].add_child(crown)
		u["name_row"].move_child(crown, 0)
	var front_icon := UI.icon("icons/sword.png")
	u["name_row"].add_child(front_icon)
	var intent := UI.label("", 14, UI.INK.lightened(0.25))
	u["col"].add_child(intent)
	root.add_child(u["box"])

	var sprite: Control
	var path: String = "%senemies/%s.png" % [UI.SPRITES, e.id]
	if e.is_boss:
		path = "%sbosses/boss_%s.png" % [UI.SPRITES, e.id]
	if ResourceLoader.exists(path):
		var tr := TextureRect.new()
		tr.texture = load(path)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = tr.texture.get_size() * STAGE_PX
		sprite = tr
	else:
		# No sprite yet (e.g. a boss before its art is added): a box in its colour.
		var placeholder := ColorRect.new()
		placeholder.color = e.color
		placeholder.custom_minimum_size = Vector2(64, 64) * STAGE_PX if e.is_boss else Vector2(48, 48) * STAGE_PX
		sprite = placeholder
	sprite.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sprite)

	u["root"] = root
	u["marker"] = marker
	u["front_icon"] = front_icon
	u["intent"] = intent
	u["sprite"] = sprite
	u["gone"] = false  # true once it has faded out after dying
	return u


## Brings one enemy's nameplate up to date: HP (the bar slides down), next
## move, block, target arrow and border, and the sword on the front enemy.
## A dead enemy fades out; its place on the floor stays empty.
func _update_unit(e: Enemy, u: Dictionary, targeted: bool, front: bool) -> void:
	_set_bar(u["bar"], e.max_hp, e.hp)
	u["numbers"].text = "%d/%d" % [e.hp, e.max_hp]
	if not e.is_alive():
		if not u["gone"]:
			u["gone"] = true
			u["root"].mouse_filter = Control.MOUSE_FILTER_IGNORE
			var fade: Tween = u["root"].create_tween()
			fade.tween_interval(0.4)  # let the "deleted" effect play first
			fade.tween_property(u["root"], "modulate:a", 0.0, 0.4)
		return
	var text: String = "Next: " + e.intent_text()
	if e.block > 0:
		text += "\nBlock %d" % e.block
	u["intent"].text = text
	u["box"].add_theme_stylebox_override("panel", plate_target if targeted else plate_normal)
	u["marker"].modulate.a = 1.0 if targeted else 0.0  # hidden, but keeps its space
	u["front_icon"].visible = front and not e.is_boss


## Sets a bar's maximum and slides it to `value`, so HP visibly drains.
func _set_bar(bar: ProgressBar, max_value: float, value: float) -> void:
	bar.max_value = max_value
	if not is_equal_approx(bar.value, value):
		bar.create_tween().tween_property(bar, "value", value, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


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

## Clicking an enemy (its sprite or nameplate) makes it the target.
func _on_card_input(event: InputEvent, index: int) -> void:
	var mb := event as InputEventMouseButton
	if mb and mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
		if enemies[index].is_alive():
			target = index
			_refresh()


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

	# Lock input while the animation plays (_refresh() greys the buttons out);
	# the enemy turn (or Hyperbole) unlocks it again. Back to the main menu,
	# like Pokémon, ready for the next turn.
	busy = true
	_show_menu("")
	_refresh()

	# Each branch plays the librarian's animation and deals damage when the
	# effect lands. The enemy is picked at the start, so clicking another enemy
	# mid-animation doesn't redirect an attack that is already under way.
	match id:
		# Melee: she walks up to the front enemy, swings the quill-blade (damage
		# lands on the impact frame), then walks back to her spot.
		"strike":
			var e: Enemy = enemies[_front()]
			var mult: float = _take_hyperbole()
			var s := _lib_stand_in()
			var home_x: float = s.position.x
			# Stop left of the enemy, close enough that the blade's tip (column 60
			# of her 64 px frame) reaches about 40 px into its sprite.
			var body_left: float = _body(e).global_position.x - global_position.x
			await _lib_walk(s, body_left - s.size.x * 0.73)
			_lib_play("sword")
			await _lib_impact("sword")
			_hit(e, STRIKE_DMG + GameState.damage_bonus, "melee", mult, "Strike")
			await _lib_rest("sword")
			await _lib_walk(s, home_x)
			s.queue_free()
			lib_sprite.visible = true
			_lib_play("idle")
		# Ranged: she draws her bow; the ink arrow leaves it on the release frame
		# and flies to whichever enemy is targeted.
		"shoot":
			var e: Enemy = enemies[target]
			_lib_play("bow")
			await _lib_impact("bow")
			var from := _center_of(portrait) + LIB_HAND * STAGE_PX
			var to := _center_of(_body(e))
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
			_lib_play("defend")
			_flash(portrait, Color(2, 2, 2))  # white glow: bracing
			await _burst(BOOKMARK_SHIELD, 4, _center_of(portrait), 0.5)
		# Free action: doubles the next attack, costs a little HP.
		"hyperbole":
			hyperbole = true
			GameState.hp = maxi(1, GameState.hp - HYPERBOLE_HP_COST)
			_log("You exaggerate wildly. Your next attack will be TWICE as strong. (-%d HP)" % HYPERBOLE_HP_COST)
			_lib_play("cast")
			await _lib_impact("cast")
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
			_lib_play("cast")
			await _lib_impact("cast")
			for _i in 3:
				if not e.is_alive():
					break
				var glyph := _sprite(ALLITERATION_GLYPH, _center_of(portrait) + LIB_HAND * STAGE_PX, 4)
				_animate_frames(glyph, 4, 0.12, 2)
				await _move(glyph, _center_of(_body(e)), 0.24)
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
			_lib_play("cast")
			await _lib_impact("cast")
			var wave := _sprite(PALINDROME_WAVE, _center_of(portrait) + LIB_HAND * STAGE_PX)
			for i in order:
				if not enemies[i].is_alive():
					continue
				await _move(wave, _center_of(_body(enemies[i])), 0.18)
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
	_lib_play("drink")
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

	# Every player hit: an ink splatter on the enemy, a floating number, and its
	# HP bar slides down (_refresh()), hit by hit for multi-hit spells.
	var body := _body(e)
	_burst(INK_HIT, 5, _center_of(body), 0.3)
	_damage_popup(str(dmg), body, UI.GOOD)

	if not e.is_alive():
		if e.is_boss:
			var data: Dictionary = GameData.boss_for_floor(GameState.floor_num)
			_log("[color=#%s][b]%s[/b]: \"%s\"[/color]" % [e.color.to_html(false), e.display_name, data["defeat"]])
		_log("[color=#%s]%s has been deleted.[/color]" % [UI.GOOD.to_html(false), e.display_name])
		_burst(DELETED, 6, _center_of(body), 0.6)  # it breaks apart into pixels, then fades
	_refresh()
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
	# She casts from the dictionary, then the book bursts open over the target;
	# damage lands as the pages fly out.
	var e: Enemy = enemies[target]
	_lib_play("cast")
	await _lib_impact("cast")
	_burst(RECITE_BLAST, 6, _center_of(_body(e)), 0.5)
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
	var at: Vector2 = _center_of(_body(e))  # where this enemy's effects play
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

	# Enemy damage: she flinches, a red number floats up, her HP bars slide down.
	_lib_play("hurt")
	_flash(portrait, Color(2.5, 1, 1))
	_burst(GLITCH_HIT, 5, _center_of(portrait), 0.3)
	_damage_popup(str(dmg), portrait, UI.INK.lightened(0.3))
	_refresh()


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
