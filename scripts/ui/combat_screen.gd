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

# ---- Character animations (the librarian and the enemies; see _play()).
# Frames are square (64x64 for her and the enemies) with the character's feet
# on the same spot in every frame. idle and walk loop; the others play once,
# then go back to idle.
const LOOPING := ["idle", "walk"]
# The frame (counting from 1) where every attack lands: her sword hits, her
# arrow leaves the bow, her spell leaves the book, an enemy's blow connects.
const IMPACT_FRAME := 4
# The librarian (assets/sprites/librarian/), facing right.
# name -> [sheet, frame count, frames per second].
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
const LIB_FRAME := 64
# Enemy animations: assets/sprites/enemy_anims/<id>_<name>.png, facing left.
# name -> [frame count, frames per second]. An enemy uses whichever of these
# sheets exist; one with no idle sheet (the bosses, for now) keeps its still
# sprite. Melee attacks walk over to the librarian if there's a walk sheet.
const ENEMY_ANIMS := {
	"idle": [4, 4.0], "walk": [6, 10.0], "attack": [6, 12.0],
	"hurt": [3, 10.0], "steal": [5, 10.0], "block": [4, 8.0],
}
# Like LIB_HEAD: enemy frames are empty above this row (out of 64) except when
# an attack swings up, so their slot on the stage starts there.
const ENEMY_HEAD := 14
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
# A hit this big (or a killing blow, or a critical hit) gets a hit-stop and a screen shake.
const BIG_HIT := 15
# Critical hits: any hit, the player's or an enemy's, can deal x CRIT_MULT.
# The player's chance is GameState.crit_chance (Reading Spectacles raise it);
# enemies use enemy_crit_chance (a var, so the tests can turn crits off).
const CRIT_MULT := 1.5
const ENEMY_CRIT := 0.08
# Each damage type's icon, used on the nameplates' weakness/resistance chips.
const DTYPE_ICONS := {"melee": "icons/sword.png", "ranged": "icons/bow.png", "literature": "icons/dictionary.png"}
# Icons (assets/sprites/) on the menu tabs and the non-spell action buttons.
# Spell icons come from GameData.SPELLS -> "icon".
const TAB_ICONS := {"attack": "icons/sword.png", "dictionary": "icons/dictionary.png", "bag": "icons/bag.png"}
const ACTION_ICONS := {"strike": "icons/sword.png", "shoot": "icons/bow.png", "bookmark": "icons/bookmark.png"}

# ---- Player balance numbers: change these to make the player stronger/weaker.
# (Spell Ink costs are in game_data.gd -> SPELLS.)
const STRIKE_DMG := 10
const SHOOT_DMG := 7
const BOOKMARK_BLOCK := 8
const BOOKMARK_INK := 2
const ALLITERATION_DMG := 4
# Spell numbers as [normal, upgraded] (spells are upgraded at rest sites; see _v()).
const PALINDROME_DMG := [4, 6]
const ALLITERATION_HITS := [3, 4]
const RECITE_DMG := [30, 40]
const HYPERBOLE_HP_COST := [4, 0]
const ONOMATOPOEIA_DMG := [12, 18]
const METAPHOR_BLOCK := [12, 18]
const IRONY_MULT := [1.0, 1.5]   # times the attack the target was about to make
const IRONY_MIN := [4, 6]
const FORESHADOW_DMG := [16, 24]
const PERSONIFICATION_HEAL := [10, 16]
# Relic numbers (what each relic does is in GameData.RELICS).
const PAPERWEIGHT_DMG := 4
const FOUNTAIN_PEN_INK := 3
const DUST_JACKET_BLOCK := 10
const RED_PEN_INK := 2
const TEA_FLASK_HEAL := 6
const PRESSED_FLOWERS_HEAL := 10

# The action menu, Pokémon style: the main menu shows these tabs in this
# order, and each tab opens a row of its actions plus Back. The Dictionary
# tab holds the spells the player knows (GameState.spells).
# A new spell needs an entry in GameData.SPELLS AND a branch in _on_action().
const MENU_ORDER := ["attack", "dictionary", "bag"]
const MENU_NAMES := {"attack": "Attack", "dictionary": "Dictionary", "bag": "Bag"}
const ATTACK_ACTIONS := ["strike", "shoot", "bookmark"]
# A tab with more actions than this gets smaller buttons (see _build_ui()).
const COMPACT_AFTER := 5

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
# The librarian's animated sprite inside the slot; lib_atlas picks the frame.
var lib_sprite: TextureRect
var lib_atlas: AtlasTexture
# The librarian as an animated character for _play() (see _actor()).
var lib: Dictionary = {}
# Ink is the mana for spells. It resets to GameState.start_ink each fight.
var ink: int = 0
var block: int = 0
# "Smog" damage over time from Grok's Turbine Smog move.
var burn_turns: int = 0
var burn_damage: int = 0
# True after casting Hyperbole: the next attack does double damage.
var hyperbole: bool = false
# True once a spell has been cast this fight (the Marginalia relic makes the first free).
var free_spell_used: bool = false
# Foreshadowing hits waiting for the start of the next turn: [enemy, damage, multiplier].
var foreshadow: Array = []
# Extra damage for the rest of this fight (Strong Coffee).
var fight_bonus: int = 0
# What winning gave the player, as [icon, text] pairs; main.gd shows them on the reward screen.
var rewards: Array = []
var enemy_crit_chance: float = ENEMY_CRIT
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
var coin_text: Label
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
	menus = {"attack": ATTACK_ACTIONS, "dictionary": GameState.spells, "bag": GameData.POTIONS.keys()}
	ink = GameState.start_ink
	block = GameState.armour
	if GameState.has_relic("fountain_pen"):
		ink += FOUNTAIN_PEN_INK
	if GameState.has_relic("dust_jacket"):
		block += DUST_JACKET_BLOCK
	ink = mini(ink, GameState.max_ink)
	_build_ui()
	for e in enemies:
		e.choose_intent()

	var n: int = GameState.floor_num
	_log("[color=#%s]Floor %d: %s[/color]" % [UI.GOLD.to_html(false), n, GameData.area_for_floor(n)])
	if enemies[0].is_elite:
		_log("[color=#%s]An elite agent blocks the way. Beat it for extra coins and a relic.[/color]" % enemies[0].color.lightened(0.3).to_html(false))
	if GameData.is_boss_floor(n):
		var boss: Enemy = enemies[0]
		var data: Dictionary = GameData.boss_for_floor(n)
		_log("[color=#%s][b]%s[/b]: \"%s\"[/color]" % [boss.color.to_html(false), boss.display_name, data["intro"]])
	if n == 1:
		_log("Click an enemy to target it. Pick Attack, Dictionary or Bag, then an action (Esc goes back). Hover over an action to see what it does.")
		_log("Strike only reaches the enemy at the front. Spells cost Ink, and you get %d Ink back each turn." % GameState.ink_per_turn)
		_log("Any hit, yours or theirs, can be a critical hit for x%s damage." % CRIT_MULT)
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
	# Tighter when the dictionary needs two lines (see COMPACT_AFTER), so a boss fight still fits 720 px.
	root.add_theme_constant_override("separation", 10 if GameState.spells.size() > COMPACT_AFTER else 16)
	margin.add_child(root)

	# Top bar
	var top := HBoxContainer.new()
	var title := "Floor %d / %d   %s" % [GameState.floor_num, GameData.MAX_FLOOR, GameData.area_for_floor(GameState.floor_num)]
	if enemies[0].is_elite:
		title += "   (Elite)"
	var floor_label := UI.label(title, 22, UI.GOLD)
	floor_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(floor_label)
	top.add_child(UI.relic_row())  # hover over a relic to see what it does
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
	lib = _actor(LIB, lib_sprite, lib_atlas, false)
	_play(lib, "idle")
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
		# A big dictionary gets small buttons, so it fits on two lines.
		var compact: bool = menus[m].size() > COMPACT_AFTER
		for id in menus[m]:
			var b := UI.button("", 16 if compact else 18, 0 if compact else 170)
			if GameData.POTIONS.has(id):
				b.icon = UI.tex(GameData.POTIONS[id]["icon"], 1)  # 32 px item art
			else:
				b.icon = UI.tex(GameData.SPELLS[id]["icon"] if GameData.SPELLS.has(id) else ACTION_ICONS[id], 1 if compact else UI.SCALE)
			b.pressed.connect(_on_action.bind(id))
			row.add_child(b)
			buttons[id] = b
		var back := UI.button("Back (Esc)", 16 if compact else 18, 130)
		back.icon = UI.tex("icons/back_arrow.png", 1 if compact else UI.SCALE)
		back.pressed.connect(_show_menu.bind(""))
		row.add_child(back)
		if compact:
			for b in row.get_children():
				if b is Button:
					UI.tighten(b, 7)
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
	var ink_row := _bar_row("icons/ink_drop.png", ink_bar, ink_text)
	# Coins, beside the Ink numbers.
	ink_row.add_child(UI.icon("icons/coin.png"))
	coin_text = UI.nowrap(UI.label("", 16, UI.GOLD))
	coin_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ink_row.add_child(coin_text)
	sbox.add_child(ink_row)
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


## One centred row of menu buttons, added to the screen. It wraps onto a
## second line when a full dictionary doesn't fit.
func _menu_row(parent: Control) -> HFlowContainer:
	var row := HFlowContainer.new()
	row.alignment = FlowContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("h_separation", 10)
	row.add_theme_constant_override("v_separation", 6)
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
		return "Bag (%d)" % GameState.potion_total()
	return MENU_NAMES[m]


## The text on each action button, e.g. "Palindrome (3 Ink)".
func _action_label(id: String) -> String:
	match id:
		"strike": return "Strike"
		"shoot": return "Shoot"
		"bookmark": return "Bookmark"
	if GameData.POTIONS.has(id):
		return "%s (%d)" % [GameData.POTIONS[id]["short"], int(GameState.potions.get(id, 0))]
	return "%s (%d Ink)" % [GameState.spell_name(id), _cost(id)]


## The text shown when hovering over a button: what it does, a preview of the
## damage it would deal right now (see _preview()), and for spells the
## literary device explanation (serious game element). _refresh() keeps it
## up to date as targets, block and Hyperbole change.
func _action_tooltip(id: String) -> String:
	var text: String
	match id:
		"strike": text = "Sword (melee): %d damage to the enemy at the front." % _strike_dmg()
		"shoot": text = "Bow (ranged): %d damage to your target." % (SHOOT_DMG + _dmg_bonus())
		"bookmark": text = "Defend: block %d damage this turn and regain %d Ink." % [BOOKMARK_BLOCK, BOOKMARK_INK]
		_:
			if GameData.POTIONS.has(id):
				var p: Dictionary = GameData.POTIONS[id]
				var value: int = _potion_heal() if id == "potion" else int(p["value"])
				text = "%s: %s Doesn't end your turn. Buy more in the shop." % [p["name"], str(p["desc"]) % value]
			else:
				text = GameData.SPELLS[id]["upgrade" if GameState.upgraded.has(id) else "effect"]
	var preview := _preview(id)
	if preview != "":
		text += "\n\n" + preview
	if GameData.SPELLS.has(id):
		text += "\n\n" + GameData.SPELLS[id]["device"]
	return text


## A damage preview for an action: what it would do to the enemies right now,
## after their weaknesses, resistances and block, and Hyperbole. Uses the same
## sums as _hit(), so it matches what really happens.
func _preview(id: String) -> String:
	if _all_dead():
		return ""
	var mult: float = 2.0 if hyperbole else 1.0
	var spell_dmg: int = _spell_bonus()
	var lines: Array = []
	match id:
		"strike":
			lines.append(_preview_line(enemies[_front()], [_strike_dmg()], "melee", mult))
		"shoot":
			lines.append(_preview_line(enemies[target], [SHOOT_DMG + _dmg_bonus()], "ranged", mult))
		"alliteration":
			var hits: Array = []
			hits.resize(_v(ALLITERATION_HITS, id))
			hits.fill(ALLITERATION_DMG + spell_dmg)
			lines.append(_preview_line(enemies[target], hits, "literature", mult))
		"palindrome":
			var d: int = _v(PALINDROME_DMG, id) + spell_dmg
			for e in enemies:
				if e.is_alive():
					lines.append(_preview_line(e, [d, d], "literature", mult))
		"recite":
			var best: int = int(round((_v(RECITE_DMG, id) + _dmg_bonus()) * 1.25))
			lines.append("With a perfect recital (less if you make mistakes):")
			lines.append(_preview_line(enemies[target], [best], "literature", mult))
		"onomatopoeia":
			lines.append(_preview_line(enemies[target], [_v(ONOMATOPOEIA_DMG, id) + spell_dmg], "literature", mult))
		"irony":
			lines.append(_preview_line(enemies[target], [_irony_dmg(enemies[target])], "literature", mult))
		"foreshadowing":
			lines.append("At the start of your next turn (if its block is the same then):")
			lines.append(_preview_line(enemies[target], [_v(FORESHADOW_DMG, id) + spell_dmg], "literature", mult))
		"metaphor":
			return "You gain %d block." % _v(METAPHOR_BLOCK, id)
		"personification":
			return "You heal %d HP." % _v(PERSONIFICATION_HEAL, id)
		"hyperbole":
			return "Your next attack deals double damage."
	if hyperbole and not lines.is_empty():
		lines.append("Includes Hyperbole: x2.")
	if not lines.is_empty():
		lines.append("%d%% chance of a critical hit for x%s." % [roundi(GameState.crit_chance * 100), CRIT_MULT])
	return "\n".join(PackedStringArray(lines))


## One line of a damage preview: the total damage `hits` would deal to e.
func _preview_line(e: Enemy, hits: Array, dtype: String, mult: float) -> String:
	var type_mult: float = _type_mult(e, dtype)
	var left_block: int = e.block
	var total := 0
	for base in hits:
		var dmg: int = int(round(float(base) * mult * type_mult))
		var absorbed: int = mini(left_block, dmg)
		left_block -= absorbed
		total += dmg - absorbed
	var note := ""
	if type_mult > 1.0:
		note = " (weak spot, x%s)" % type_mult
	elif type_mult < 1.0:
		note = " (resists, x%s)" % type_mult
	if e.block > 0:
		note += " (after its %d block)" % e.block
	return "%s takes %d damage%s." % [e.display_name, total, note]


## How much Ink an action costs (0 for Strike, Shoot and Bookmark, and for the
## first spell of a fight with the Marginalia relic).
func _cost(id: String) -> int:
	if not GameData.SPELLS.has(id):
		return 0
	if GameState.has_relic("marginalia") and not free_spell_used:
		return 0
	return int(GameData.SPELLS[id]["cost"])


## A spell number for its current level: pair is [normal, upgraded], e.g.
## _v(PALINDROME_DMG, "palindrome") -> 6 once Palindrome is upgraded.
func _v(pair: Array, spell_id: String) -> Variant:
	return pair[1 if GameState.upgraded.has(spell_id) else 0]


## The player's damage bonus: whetstones and treasure, plus Strong Coffee this fight.
func _dmg_bonus() -> int:
	return GameState.damage_bonus + fight_bonus


## Extra damage on spells: half the player's damage bonus.
func _spell_bonus() -> int:
	return int(_dmg_bonus() * 0.5)


func _strike_dmg() -> int:
	return STRIKE_DMG + _dmg_bonus() + (PAPERWEIGHT_DMG if GameState.has_relic("paperweight") else 0)


func _potion_heal() -> int:
	return int(GameData.POTIONS["potion"]["value"]) + (PRESSED_FLOWERS_HEAL if GameState.has_relic("pressed_flowers") else 0)


## How much a damage type is multiplied against e: its weakness or resistance,
## plus 0.5 on a weak spot with the Annotated Copy relic.
func _type_mult(e: Enemy, dtype: String) -> float:
	var m: float = e.damage_multiplier(dtype)
	if m > 1.0 and GameState.has_relic("annotated_copy"):
		m += 0.5
	return m


## Irony's damage: the attack e was about to make (all its hits), never less
## than IRONY_MIN. Moves that aren't attacks count as 0.
func _irony_dmg(e: Enemy) -> int:
	var m: Dictionary = e.intent
	var dmg := 0
	if str(m.get("kind", "")) in ["attack", "steal_ink"]:
		dmg = (int(m.get("value", 0)) + e.attack_bonus) * int(m.get("hits", 1))
	return maxi(_v(IRONY_MIN, "irony"), int(round(dmg * float(_v(IRONY_MULT, "irony")))))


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
	coin_text.text = str(GameState.coins)
	var statuses: Array = []  # [icon, text, tooltip]
	if block > 0:
		statuses.append(["icons/shield.png", "Block %d" % block,
			"Block soaks up damage before your HP. It resets to your armour (%d) at the start of each turn." % GameState.armour])
	if burn_turns > 0:
		statuses.append(["icons/smog.png", "Smog %d dmg, %d turns" % [burn_damage, burn_turns],
			"Turbine smog: you lose %d HP at the start of each of your next %d turns." % [burn_damage, burn_turns]])
	if hyperbole:
		statuses.append(["icons/hyperbole.png", "Next attack x2",
			"Hyperbole: your next attack deals double damage."])
	if not foreshadow.is_empty():
		statuses.append([GameData.SPELLS["foreshadowing"]["icon"], "Foreshadowed",
			"Foreshadowing: your marked enemy takes its hit at the start of your next turn."])
	if _dmg_bonus() > 0:
		statuses.append(["icons/sword.png", "Damage +%d" % _dmg_bonus(),
			"+%d damage on every attack (half that on spells), from whetstones, treasure and coffee." % _dmg_bonus()])
	UI.clear(status_box)
	for s in statuses:
		var row := UI.with_icon(s[0], UI.label(s[1], 15, UI.MUTED))
		row.mouse_filter = Control.MOUSE_FILTER_STOP  # so it can show its tooltip
		row.tooltip_text = s[2]
		status_box.add_child(row)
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
		b.tooltip_text = _action_tooltip(id)  # its damage preview depends on the target
		var can_afford: bool = ink >= _cost(id)
		var usable: bool = true
		if id == "hyperbole":
			usable = not hyperbole
		elif GameData.POTIONS.has(id):
			usable = int(GameState.potions.get(id, 0)) > 0
			if id == "potion":
				usable = usable and GameState.hp < GameState.max_hp
			elif id == "ink_tonic":
				usable = usable and ink < GameState.max_ink
		elif id == "personification":
			usable = GameState.hp < GameState.max_hp
		b.disabled = busy or finished_fight or not can_afford or not usable


# -------------------------------------------------------------- animations
## Tints a Control, then fades back to normal. Values above 1 brighten (a glow).
func _flash(node: Control, color: Color) -> void:
	node.modulate = color
	create_tween().tween_property(node, "modulate", Color.WHITE, 0.3)

## Text that floats up over a Control and fades out: damage numbers, "WEAK!",
## "BLOCKED". `lift` starts it higher, so several pop-ups don't overlap.
## It is parented to the screen itself, so it's drawn on top of everything.
func _damage_popup(text: String, over: Control, color: Color, font_size: int = 26, lift: float = 0.0) -> void:
	var popup := UI.nowrap(UI.label(text, font_size, color))
	add_child(popup)
	# Small random x offset so multi-hit spells don't stack numbers on one spot.
	popup.position = over.global_position - global_position + Vector2(over.size.x / 2.0 - 10 + randf_range(-24, 24), -10 - lift)
	var t := create_tween().set_parallel()
	t.tween_property(popup, "position:y", popup.position.y - 50, 0.7)
	t.tween_property(popup, "modulate:a", 0.0, 0.7)
	t.chain().tween_callback(popup.queue_free)

## Shakes the whole combat screen for a moment (big hits, killing blows).
func _shake_screen(strength: float) -> void:
	var t := create_tween()
	for _i in 4:
		t.tween_property(self, "position", Vector2(randf_range(-strength, strength), randf_range(-strength, strength)), 0.03)
	t.tween_property(self, "position", Vector2.ZERO, 0.03)

## Hit-stop: the game almost freezes for a split second, so a big hit lands
## with weight. The timer ignores the slow-down, so it always ends on time.
func _hit_stop(seconds: float) -> void:
	Engine.time_scale = 0.05
	get_tree().create_timer(seconds, true, false, true).timeout.connect(func() -> void: Engine.time_scale = 1.0)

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


## An animated character for _play() and friends: its sheets (name ->
## [sheet, frame count, fps]), the sprite on the stage, the AtlasTexture that
## picks the sprite's frame, and which way its art faces.
func _actor(sheets: Dictionary, sprite: TextureRect, atlas: AtlasTexture, faces_left: bool) -> Dictionary:
	return {"sheets": sheets, "sprite": sprite, "atlas": atlas, "faces_left": faces_left, "tween": null}


## True if a character has this animation (an enemy without sheets has none).
func _has_anim(actor: Dictionary, anim: String) -> bool:
	return actor.has("sheets") and actor["sheets"].has(anim)


## Plays one of a character's animations. idle and walk loop; the others play
## once, then it goes back to idle. Starting a new one stops the old one.
## To wait for the moment an attack lands: await _impact(actor, anim).
func _play(actor: Dictionary, anim: String) -> void:
	var sheet: Texture2D = actor["sheets"][anim][0]
	var frames: int = actor["sheets"][anim][1]
	var fps: float = actor["sheets"][anim][2]
	var size: float = sheet.get_height()  # frames are square
	var looping: bool = anim in LOOPING
	var atlas: AtlasTexture = actor["atlas"]
	atlas.atlas = sheet
	atlas.region = Rect2(0, 0, size, size)
	if actor["tween"]:
		actor["tween"].kill()
	# Bound to the sprite, so it stops when the sprite (or the screen) is gone.
	var t: Tween = actor["sprite"].create_tween().set_loops(0 if looping else 1)
	t.tween_method(func(f: float) -> void: atlas.region = Rect2(mini(int(f), frames - 1) * size, 0, size, size),
		0.0, float(frames), frames / fps)
	if not looping:
		t.finished.connect(_play.bind(actor, "idle"))
	actor["tween"] = t


## Waits from the start of an animation until its impact frame (IMPACT_FRAME).
func _impact(actor: Dictionary, anim: String) -> void:
	await get_tree().create_timer((IMPACT_FRAME - 1) / float(actor["sheets"][anim][2])).timeout


## Waits for an animation's frames after the impact frame to finish.
func _rest(actor: Dictionary, anim: String) -> void:
	var after: int = int(actor["sheets"][anim][1]) - (IMPACT_FRAME - 1)
	await get_tree().create_timer(after / float(actor["sheets"][anim][2])).timeout


## A stand-in for a character on top of the whole screen, exactly over its spot
## on the stage, showing the same frames (it shares the atlas). Used to walk it
## across the screen: the real sprite is hidden meanwhile, because the stage's
## layout would pin it in place and other characters would be drawn over it.
## End the walk with _end_stand_in().
func _stand_in(actor: Dictionary) -> TextureRect:
	var real: TextureRect = actor["sprite"]
	var s := TextureRect.new()
	s.texture = actor["atlas"]
	s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	s.stretch_mode = TextureRect.STRETCH_SCALE
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.size = real.size
	s.position = real.global_position - global_position
	s.self_modulate = real.self_modulate  # keeps a tinted enemy's colour
	add_child(s)
	real.visible = false
	return s


## Walks a stand-in to x (its left edge, in screen pixels), facing the way it goes.
func _walk(actor: Dictionary, s: TextureRect, to_x: float) -> void:
	s.flip_h = (to_x < s.position.x) != actor["faces_left"]
	_play(actor, "walk")
	var t := create_tween()
	t.tween_property(s, "position:x", to_x, absf(to_x - s.position.x) / WALK_SPEED)
	await t.finished
	s.flip_h = false


## The walk is over: removes the stand-in and shows the character in its spot.
func _end_stand_in(actor: Dictionary, s: TextureRect) -> void:
	s.queue_free()
	actor["sprite"].visible = true
	_play(actor, "idle")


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
	root.gui_input.connect(_on_card_input.bind(index))  # its tooltip is set by _update_unit()

	var marker := _sheet_rect(TARGET_MARKER, 4)
	marker.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(marker)
	_animate_frames(marker, 4, 0.6, 0)  # loops for the whole fight; _refresh() hides it

	var u := _nameplate(e.display_name, e.color.lightened(0.3), 240 if e.is_boss or e.is_elite else 200, e.max_hp, e.hp)
	# A crown for a boss (silver for an elite); a sword on the front enemy (the only one Strike reaches).
	if e.is_boss or e.is_elite:
		var crown := UI.icon("icons/boss_crown.png" if e.is_boss else "icons/boss_crown.png#c8d0e0")
		u["name_row"].add_child(crown)
		u["name_row"].move_child(crown, 0)
	var front_icon := UI.icon("icons/sword.png")
	u["name_row"].add_child(front_icon)
	# Info row: its next move as an icon and a number (Slay the Spire style),
	# then small chips for its statuses and weaknesses (see _update_unit()).
	var info := HBoxContainer.new()
	info.add_theme_constant_override("separation", 4)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var intent_icon := TextureRect.new()
	intent_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	intent_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(intent_icon)
	var intent := UI.nowrap(UI.label("", 18, UI.INK.lightened(0.25)))
	intent.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_child(intent)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(gap)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 6)
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chips.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	info.add_child(chips)
	u["col"].add_child(info)
	u["intent_icon"] = intent_icon
	u["chips"] = chips
	root.add_child(u["box"])

	var sprite: Control
	var actor := _enemy_actor(e)
	var path: String = "%senemies/%s.png" % [UI.SPRITES, e.art]
	if e.is_boss:
		path = "%sbosses/boss_%s.png" % [UI.SPRITES, e.id]
	if not actor.is_empty():
		# Animated: a slot like the librarian's, starting ENEMY_HEAD rows down
		# its frame so the nameplate sits just above its head.
		var frame: float = actor["sprite"].size.x / STAGE_PX
		var head: float = roundf(frame * ENEMY_HEAD / 64.0)
		sprite = Control.new()
		sprite.custom_minimum_size = Vector2(frame, frame - head) * STAGE_PX
		actor["sprite"].position.y = -head * STAGE_PX
		sprite.add_child(actor["sprite"])
	elif ResourceLoader.exists(path):
		var tr := TextureRect.new()
		tr.texture = load(path)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = tr.texture.get_size() * STAGE_PX
		tr.self_modulate = e.tint  # self_modulate, so hit flashes (modulate) keep the tint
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

	u["actor"] = actor  # {} for an enemy without animations
	u["root"] = root
	u["marker"] = marker
	u["front_icon"] = front_icon
	u["intent"] = intent
	u["sprite"] = sprite
	u["gone"] = false  # true once it has faded out after dying
	return u


## An enemy's animations, from whichever sheets in assets/sprites/enemy_anims/
## exist for it (<id>_<name>.png, or boss_<id>_<name>.png for a boss; see
## ENEMY_ANIMS), already playing idle. An enemy with "art" in its data uses
## that enemy's sheets, tinted. Returns {} if it has no idle sheet: it then
## keeps its still sprite.
func _enemy_actor(e: Enemy) -> Dictionary:
	var sheets := {}
	var prefix: String = "boss_" if e.is_boss else ""
	for anim in ENEMY_ANIMS:
		var path := "%senemy_anims/%s%s_%s.png" % [UI.SPRITES, prefix, e.art, anim]
		if ResourceLoader.exists(path):
			sheets[anim] = [load(path), ENEMY_ANIMS[anim][0], ENEMY_ANIMS[anim][1]]
	if not sheets.has("idle"):
		return {}
	var atlas := AtlasTexture.new()
	var s := TextureRect.new()
	s.texture = atlas
	s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	s.stretch_mode = TextureRect.STRETCH_SCALE
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame: float = sheets["idle"][0].get_height()  # frames are square
	s.size = Vector2(frame, frame) * STAGE_PX
	s.self_modulate = e.tint  # self_modulate, so hit flashes (modulate) keep the tint
	var actor := _actor(sheets, s, atlas, true)
	_play(actor, "idle")
	return actor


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
	var view: Array = _intent_view(e)
	u["intent_icon"].texture = view[0]
	u["intent"].text = view[1]
	# Chips: statuses first (block, attack buff), then weaknesses / resistances.
	UI.clear(u["chips"])
	if e.block > 0:
		u["chips"].add_child(_chip("icons/shield.png", str(e.block), UI.PAPER))
	if e.attack_bonus > 0:
		u["chips"].add_child(_chip("icons/sword.png", "+%d" % e.attack_bonus, UI.GOLD))
	for dtype in e.resist:
		var m: float = float(e.resist[dtype])
		if m != 1.0:
			u["chips"].add_child(_chip(DTYPE_ICONS[dtype], "x%s" % m, UI.GOOD if m > 1.0 else UI.MUTED))
	u["root"].tooltip_text = _enemy_tooltip(e)
	u["box"].add_theme_stylebox_override("panel", plate_target if targeted else plate_normal)
	u["marker"].modulate.a = 1.0 if targeted else 0.0  # hidden, but keeps its space
	u["front_icon"].visible = front and not e.is_boss


## An enemy's next move as [icon, short text], e.g. [sword, "3x2"], for the
## info row of its nameplate. The full description is in its tooltip.
func _intent_view(e: Enemy) -> Array:
	var m: Dictionary = e.intent
	var value: int = int(m.get("value", 0))
	match str(m.get("kind", "attack")):
		"attack":
			var hits: int = int(m.get("hits", 1))
			var text := str(value + e.attack_bonus) if hits == 1 else "%dx%d" % [value + e.attack_bonus, hits]
			if m.has("miss"):
				text += "?"  # it might miss
			return [UI.tex("icons/sword.png"), text]
		"steal_ink":
			return [UI.tex("icons/ink_drop.png"), "%d -%d" % [value + e.attack_bonus, int(m.get("ink", 1))]]
		"block":
			return [UI.tex("icons/shield.png"), str(value)]
		"heal":
			return [UI.tex("icons/heart.png"), "+%d" % value]
		"burn":
			return [UI.tex("icons/smog.png"), "%dx%d" % [value, int(m.get("turns", 1))]]
		"buff":
			return [_power_up_icon(), "+%d" % value]
		"charge":
			return [UI.tex("icons/hyperbole.png"), "!!"]
	return [null, "?"]


## The first frame of the power-up effect (red-orange up arrows), as a 32 px icon.
func _power_up_icon() -> Texture2D:
	var a := AtlasTexture.new()
	a.atlas = POWER_UP
	a.region = Rect2(0, 0, 32, 32)
	return a


## A small icon + number chip for a nameplate (1x icons, to keep it compact).
func _chip(icon_path: String, text: String, color: Color) -> HBoxContainer:
	var chip := HBoxContainer.new()
	chip.add_theme_constant_override("separation", 2)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(UI.icon(icon_path, 1))
	var label := UI.nowrap(UI.label(text, 14, color))
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.add_child(label)
	return chip


## The tooltip when hovering over an enemy: its next move in full, what its
## statuses do, its weaknesses and resistances, and its description.
func _enemy_tooltip(e: Enemy) -> String:
	var lines: Array = ["Next: " + e.intent_text()]
	if e.is_elite:
		lines.append("Elite: beat it for extra coins and a relic.")
	lines.append("Its hits have a %d%% chance to be critical (x%s)." % [roundi(enemy_crit_chance * 100), CRIT_MULT])
	if e.block > 0:
		lines.append("Block %d: soaks up that much of your next damage." % e.block)
	if e.attack_bonus > 0:
		lines.append("Powered up: its attacks deal +%d." % e.attack_bonus)
	for dtype in e.resist:
		var m: float = float(e.resist[dtype])
		if m > 1.0:
			lines.append("Weak to %s: takes x%s damage." % [dtype, m])
		elif m < 1.0:
			lines.append("Resists %s: takes x%s damage." % [dtype, m])
	if e.blurb != "":
		lines.append(e.blurb)
	return "\n".join(PackedStringArray(lines))


## Sets a bar's maximum and slides it to `value`, so HP visibly drains.
func _set_bar(bar: ProgressBar, max_value: float, value: float) -> void:
	bar.max_value = max_value
	if not is_equal_approx(bar.value, value):
		bar.create_tween().tween_property(bar, "value", value, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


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
	if GameData.POTIONS.has(id):
		_show_menu("")
		_drink(id)
		return  # free action: the turn continues
	var cost: int = _cost(id)
	if ink < cost:
		_log("[color=#%s]Not enough Ink.[/color]" % UI.MUTED.to_html(false))
		return
	ink -= cost
	if GameData.SPELLS.has(id):
		stats["spells_cast"] += 1
		free_spell_used = true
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
			var s := _stand_in(lib)
			var home_x: float = s.position.x
			# Stop left of the enemy, close enough that the blade's tip (column 60
			# of her 64 px frame) reaches about 40 px into its sprite.
			var body_left: float = _body(e).global_position.x - global_position.x
			await _walk(lib, s, body_left - s.size.x * 0.73)
			_play(lib, "sword")
			await _impact(lib, "sword")
			_hit(e, _strike_dmg(), "melee", mult, "Strike")
			await _rest(lib, "sword")
			await _walk(lib, s, home_x)
			_end_stand_in(lib, s)
		# Ranged: she draws her bow; the ink arrow leaves it on the release frame
		# and flies to whichever enemy is targeted.
		"shoot":
			var e: Enemy = enemies[target]
			_play(lib, "bow")
			await _impact(lib,"bow")
			var from := _center_of(portrait) + LIB_HAND * STAGE_PX
			var to := _center_of(_body(e))
			var arrow := _sprite(INK_ARROW, from)
			arrow.rotation = (to - from).angle()  # the art points right, so this aims it
			await _move(arrow, to, 0.25)
			arrow.queue_free()
			_hit(e, SHOOT_DMG + _dmg_bonus(), "ranged", _take_hyperbole(), "Shoot")
		# Defend: block this turn and get some Ink back. A bookmark shield shimmers.
		"bookmark":
			block += BOOKMARK_BLOCK
			ink = mini(GameState.max_ink, ink + BOOKMARK_INK)
			_log("You mark your place and brace. Block %d, +%d Ink." % [BOOKMARK_BLOCK, BOOKMARK_INK])
			_play(lib, "defend")
			_flash(portrait, Color(2, 2, 2))  # white glow: bracing
			await _burst(BOOKMARK_SHIELD, 4, _center_of(portrait), 0.5)
		# Free action: doubles the next attack, costs a little HP.
		"hyperbole":
			hyperbole = true
			var hp_cost: int = _v(HYPERBOLE_HP_COST, id)
			GameState.hp = maxi(1, GameState.hp - hp_cost)
			_log("You exaggerate wildly. Your next attack will be TWICE as strong." + (" (-%d HP)" % hp_cost if hp_cost > 0 else ""))
			_play(lib, "cast")
			await _impact(lib,"cast")
			_flash(portrait, Color(2.5, 2, 0.6))  # gold glow: powered up
			await _burst(HYPERBOLE_BURST, 6, _center_of(portrait), 0.45)
			busy = false
			_refresh()
			return  # free action: the turn continues
		# Three spinning letters fly at the target, like three words starting with the same sound.
		"alliteration":
			var e: Enemy = enemies[target]
			var mult: float = _take_hyperbole()
			var dmg: int = ALLITERATION_DMG + _spell_bonus()
			_play(lib, "cast")
			await _impact(lib,"cast")
			for _i in _v(ALLITERATION_HITS, id):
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
			var dmg: int = _v(PALINDROME_DMG, id) + _spell_bonus()
			var order: Array = []
			for i in range(enemies.size() - 1, -1, -1):
				order.append(i)
			for i in enemies.size():
				order.append(i)
			_play(lib, "cast")
			await _impact(lib,"cast")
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
		# One loud word: the book bursts open over the target with a BOOM.
		"onomatopoeia":
			var e: Enemy = enemies[target]
			var mult: float = _take_hyperbole()
			_play(lib, "cast")
			await _impact(lib, "cast")
			_burst(RECITE_BLAST, 6, _center_of(_body(e)), 0.4)
			_damage_popup("BOOM!", _body(e), UI.GOLD, 30, 70)
			_hit(e, _v(ONOMATOPOEIA_DMG, id) + _spell_bonus(), "literature", mult, "Onomatopoeia")
		# "I am a fortress": block, like Bookmark but more and with no Ink back.
		"metaphor":
			var gain: int = _v(METAPHOR_BLOCK, id)
			block += gain
			_log("'I am a fortress.' You gain %d block." % gain)
			_play(lib, "cast")
			await _impact(lib, "cast")
			_flash(portrait, Color(2, 2, 2))
			await _burst(BOOKMARK_SHIELD, 4, _center_of(portrait), 0.5)
		# The target's own attack turns on it.
		"irony":
			var e: Enemy = enemies[target]
			var mult: float = _take_hyperbole()
			var dmg: int = _irony_dmg(e)
			_play(lib, "cast")
			await _impact(lib, "cast")
			await _burst(GLITCH_HIT, 5, _center_of(_body(e)), 0.3)
			_hit(e, dmg, "literature", mult, "Irony")
		# Marks the target; the hit lands at the start of the next turn (_enemy_turn()).
		"foreshadowing":
			var e: Enemy = enemies[target]
			foreshadow.append([e, _v(FORESHADOW_DMG, id) + _spell_bonus(), _take_hyperbole()])
			_log("You hint at what is coming for %s. It will land next turn." % e.display_name)
			_play(lib, "cast")
			await _impact(lib, "cast")
			await _burst(TARGET_MARKER, 4, _center_of(_body(e)), 0.5)
		# The books reach out and mend her.
		"personification":
			var heal: int = mini(GameState.max_hp - GameState.hp, _v(PERSONIFICATION_HEAL, id))
			GameState.hp += heal
			_log("[color=#%s]Your books whisper and mend you: +%d HP.[/color]" % [UI.GOOD.to_html(false), heal])
			_play(lib, "cast")
			await _impact(lib, "cast")
			_flash(portrait, Color(1, 2.5, 1))
			_damage_popup("+%d" % heal, portrait, UI.GOOD)
			await _burst(HEAL_SPARKLE, 5, _center_of(portrait), 0.5)
	_after_player_action()


## Free action: drinks (or throws) a potion from the bag (GameState.potions).
## Each branch is one potion in GameData.POTIONS.
func _drink(id: String) -> void:
	if int(GameState.potions.get(id, 0)) <= 0 or (id == "potion" and GameState.hp >= GameState.max_hp):
		return
	GameState.potions[id] -= 1
	var value: int = int(GameData.POTIONS[id]["value"])
	var good: String = UI.GOOD.to_html(false)
	_play(lib, "drink")
	match id:
		"potion":
			var heal: int = mini(GameState.max_hp - GameState.hp, _potion_heal())
			GameState.hp += heal
			_log("[color=#%s]You drink a health potion: +%d HP.[/color]" % [good, heal])
			_flash(portrait, Color(1, 2.5, 1))  # green glow: healed
			_burst(HEAL_SPARKLE, 5, _center_of(portrait), 0.5)
			_damage_popup("+%d" % heal, portrait, UI.GOOD)
		"ink_tonic":
			var gain: int = mini(GameState.max_ink - ink, value)
			ink += gain
			_log("[color=#%s]You drink an Ink Tonic: +%d Ink.[/color]" % [good, gain])
			_flash(portrait, Color(1, 2, 2.5))  # cyan glow: Ink
			_damage_popup("+%d Ink" % gain, portrait, UI.AI)
		"iron_gall":
			block += value
			_log("[color=#%s]You drink an Iron-Gall Draught: +%d block.[/color]" % [good, value])
			_flash(portrait, Color(2, 2, 2))
			_burst(BOOKMARK_SHIELD, 4, _center_of(portrait), 0.5)
		"lamp_oil":
			_log("You throw the lamp oil. It catches.")
			for e in enemies:
				_hit(e, value, "ranged", 1.0, "Lamp Oil")
		"coffee":
			fight_bonus += value
			_log("[color=#%s]You drink a Strong Coffee: +%d damage on every attack this fight.[/color]" % [good, value])
			_flash(portrait, Color(2.5, 2, 0.6))
			_burst(POWER_UP, 5, _center_of(portrait), 0.5)
	_refresh()
	if _all_dead():  # the lamp oil finished them off
		busy = true
		_win()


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
	var type_mult: float = _type_mult(e, damage_type)
	var crit: bool = randf() < GameState.crit_chance
	var dmg: int = int(round(float(base) * mult * type_mult * (CRIT_MULT if crit else 1.0)))
	var absorbed: int = mini(e.block, dmg)
	e.block -= absorbed
	dmg -= absorbed
	e.hp = maxi(0, e.hp - dmg)
	stats["dmg_" + damage_type] += dmg

	var note: String = ""
	if crit:
		note = " [color=#%s](critical hit!)[/color]" % UI.GOLD.to_html(false)
	if type_mult < 1.0:
		note += " [color=#%s](resisted)[/color]" % UI.MUTED.to_html(false)
	elif type_mult > 1.0:
		note += " [color=#%s](weak spot!)[/color]" % UI.GOOD.to_html(false)
	if absorbed > 0:
		note += " [color=#%s](%d blocked)[/color]" % [UI.MUTED.to_html(false), absorbed]
	_log("%s hits %s for %d.%s" % [source, e.display_name, dmg, note])

	# Every player hit: an ink splatter on the enemy, a floating number, and its
	# HP bar slides down (_refresh()), hit by hit for multi-hit spells.
	var body := _body(e)
	var big: bool = dmg >= BIG_HIT or not e.is_alive() or crit
	_burst(INK_HIT, 5, _center_of(body), 0.3)
	_flash(body, Color(2.5, 2.5, 2.5))
	if crit:
		_damage_popup("%d!" % dmg, body, UI.GOLD, 42)
	else:
		_damage_popup(str(dmg), body, UI.GOOD, 38 if big else 26)
	if type_mult > 1.0:
		_damage_popup("WEAK!", body, UI.GOOD, 20, 34)
	elif type_mult < 1.0:
		_damage_popup("RESIST", body, UI.MUTED, 20, 34)
	if absorbed > 0:
		_damage_popup("BLOCKED %d" % absorbed, body, UI.MUTED, 18, 60)
	if big:  # a big hit or a killing blow lands with weight
		_hit_stop(0.07)
		_shake_screen(6.0)
	var actor: Dictionary = units[enemies.find(e)]["actor"]
	if e.is_alive() and _has_anim(actor, "hurt"):
		_play(actor, "hurt")  # a dead one breaks apart and fades instead

	if not e.is_alive():
		if e.is_boss:
			var data: Dictionary = GameData.boss_for_floor(GameState.floor_num)
			_log("[color=#%s][b]%s[/b]: \"%s\"[/color]" % [e.color.to_html(false), e.display_name, data["defeat"]])
		_log("[color=#%s]%s has been deleted.[/color]" % [UI.GOOD.to_html(false), e.display_name])
		_burst(DELETED, 6, _center_of(body), 0.6)  # it breaks apart into pixels, then fades
		if GameState.has_relic("red_pen"):
			ink = mini(GameState.max_ink, ink + RED_PEN_INK)
			_log("Red Pen: +%d Ink." % RED_PEN_INK)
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
	var dmg: float = float(_v(RECITE_DMG, "recite") + _dmg_bonus()) * accuracy
	if accuracy >= 0.98:
		dmg *= 1.25
		_log("[color=#%s]A perfect recital![/color]" % UI.GOOD.to_html(false))
	elif accuracy < 0.3:
		_log("You stumble over the words.")
	_log("[i]\"%s\"[/i]  %s. Accuracy %d%%." % [quote["line"], quote["source"], int(round(accuracy * 100.0))])
	# She casts from the dictionary, then the book bursts open over the target;
	# damage lands as the pages fly out.
	var e: Enemy = enemies[target]
	_play(lib, "cast")
	await _impact(lib,"cast")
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

	# Start of the player's next turn: Foreshadowing lands, then block resets
	# to the player's armour.
	for f in foreshadow:
		if f[0].is_alive():
			_log("What you foreshadowed comes to pass.")
			_hit(f[0], f[1], "literature", f[2], "Foreshadowing")
			await get_tree().create_timer(0.3).timeout
	foreshadow.clear()
	if _all_dead():
		_win()
		return
	block = GameState.armour
	turn += 1
	if burn_turns > 0:
		GameState.hp -= burn_damage
		burn_turns -= 1
		_log("The smog burns your lungs: -%d HP." % burn_damage)
		if GameState.hp <= 0:
			_lose()
			return
	ink = mini(GameState.max_ink, ink + GameState.ink_per_turn)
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
	var actor: Dictionary = units[enemies.find(e)]["actor"]  # {} if it has no animations
	match str(m.get("kind", "attack")):
		# Melee: if it can walk, it walks over to the librarian (like her Strike),
		# attacks, and every hit of the move lands from the impact frame on.
		"attack":
			var s: TextureRect = null
			var home_x := 0.0
			if _has_anim(actor, "walk"):
				s = _stand_in(actor)
				home_x = s.position.x
				# Stop with its reach (the lunge goes to the frame's left edge)
				# just touching her body (columns 22-41 of her 64 px frame).
				var her_right: float = lib_sprite.global_position.x - global_position.x + 42 * STAGE_PX
				await _walk(actor, s, her_right - 6)
			if _has_anim(actor, "attack"):
				_play(actor, "attack")
				await _impact(actor, "attack")
			for i in int(m.get("hits", 1)):
				if i > 0:
					await get_tree().create_timer(0.15).timeout  # quick follow-up hits
				if randf() < float(m.get("miss", 0.0)):
					_log("%s's %s misses: it confidently describes a librarian who isn't there." % [e.display_name, move_name])
				else:
					_hurt_player(value + e.attack_bonus, e, move_name)
			if _has_anim(actor, "attack"):
				await _rest(actor, "attack")
			if s:
				await _walk(actor, s, home_x)
				_end_stand_in(actor, s)
		"block":
			e.block += value
			_log("%s uses %s and gains %d block." % [e.display_name, move_name, value])
			if _has_anim(actor, "block"):
				_play(actor, "block")
			_burst(ENEMY_SHIELD, 4, at, 0.4)
		"heal":
			e.hp = mini(e.max_hp, e.hp + value)
			_log("%s uses %s and heals %d." % [e.display_name, move_name, value])
			_burst(HEAL_SPARKLE, 5, at, 0.5)
		# Steals Ink from where it stands (the Scraper's vacuum hose); the hit
		# lands on the steal animation's impact frame.
		"steal_ink":
			if _has_anim(actor, "steal"):
				_play(actor, "steal")
				await _impact(actor, "steal")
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
	var crit: bool = randf() < enemy_crit_chance
	if crit:
		amount = int(round(amount * CRIT_MULT))
	var absorbed: int = mini(block, amount)
	block -= absorbed
	var dmg: int = amount - absorbed
	GameState.hp = maxi(0, GameState.hp - dmg)
	var note: String = " (critical hit!)" if crit else ""
	if absorbed > 0:
		note += " (%d blocked)" % absorbed
	_log("[color=#%s]%s's %s hits you for %d.%s[/color]" % [UI.INK.lightened(0.3).to_html(false), e.display_name, move_name, dmg, note])

	# Enemy damage: she flinches, a red number floats up, her HP bars slide down.
	_play(lib, "hurt")
	_flash(portrait, Color(2.5, 1, 1))
	_burst(GLITCH_HIT, 5, _center_of(portrait), 0.3)
	if crit:
		_damage_popup("%d!" % dmg, portrait, UI.GOLD, 42)
	else:
		_damage_popup(str(dmg), portrait, UI.INK.lightened(0.3), 38 if dmg >= BIG_HIT else 26)
	if absorbed > 0:
		_damage_popup("BLOCKED %d" % absorbed, portrait, UI.MUTED, 18, 34)
	if dmg >= BIG_HIT or crit:
		_hit_stop(0.07)
		_shake_screen(6.0)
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
	rewards.append(["icons/coin.png", "%d coins" % coins])
	_log("[color=#%s][b]Floor cleared.[/b] +%d coins.[/color]" % [UI.GOOD.to_html(false), coins])
	if GameState.room == "elite" or boss_id != "" or randf() < GameState.POTION_DROP_CHANCE:
		GameState.potions["potion"] = int(GameState.potions.get("potion", 0)) + 1
		_log("[color=#%s]You find a health potion among the scraps.[/color]" % UI.GOOD.to_html(false))
		rewards.append([GameData.POTIONS["potion"]["icon"], "A health potion"])
	if GameState.has_relic("tea_flask"):
		var heal: int = mini(GameState.max_hp - GameState.hp, TEA_FLASK_HEAL)
		GameState.hp += heal
		_log("[color=#%s]You sip your tea: +%d HP.[/color]" % [UI.GOOD.to_html(false), heal])
		rewards.append(["icons/heart.png", "+%d HP (Tea Flask)" % heal])
	if boss_id != "" or GameState.room == "elite":
		rewards.append(["icons/boss_crown.png", "A treasure room awaits" if boss_id != "" else "The elite's cache awaits"])
		_refresh()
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
