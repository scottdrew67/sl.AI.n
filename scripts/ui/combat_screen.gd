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
#   2. PLAYER TURN: the player clicks an action button (or presses 1-7).
#      _on_action() does it. Every action ends the turn EXCEPT Hyperbole.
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
#   - Block soaks up damage before HP, and resets every turn.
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

# Every button, in order. The number keys 1-7 follow this order.
# A new spell needs its id added here AND a branch in _on_action().
const ACTIONS := ["strike", "shoot", "bookmark", "hyperbole", "alliteration", "palindrome", "recite"]

# ---- Fight state: reset for every new floor ----
# The enemies in this fight (Enemy objects). Index 0 is the FRONT (leftmost).
var enemies: Array = []
# Which enemy the player has clicked (an index into enemies).
var target: int = 0
var turn: int = 1
# True while enemies are acting or the typing pop-up is open. Buttons are
# disabled while busy so the player can't act twice.
var busy: bool = false
var finished_fight: bool = false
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
var status_text: Label
var turn_label: Label
var buttons: Dictionary = {}


# ------------------------------------------------------------------ setup

## Runs when the fight starts: loads enemies, builds the screen, picks the
## enemies' first moves and writes the opening lines in the combat log.
func _ready() -> void:
	start_msec = Time.get_ticks_msec()
	enemies = GameState.build_enemies(GameState.floor_num)
	ink = GameState.START_INK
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
		_log("Click an enemy to target it. Hover over an action to see what it does.")
		_log("Strike only reaches the enemy at the front. Spells cost Ink, and you get %d Ink back each turn." % GameState.INK_PER_TURN)
	_refresh()


## Builds the whole screen in code. Layout, top to bottom:
##   top bar (floor + turn) / player panel + enemy cards / action buttons / combat log
## To use real art, replace the two ColorRects marked "grey-box placeholder".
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

	var player := UI.panel(UI.PANEL, UI.INK, 2)
	player.custom_minimum_size.x = 280
	var pbox := VBoxContainer.new()
	pbox.add_theme_constant_override("separation", 8)
	player.add_child(pbox)
	pbox.add_child(UI.label("THE LIBRARIAN", 22, UI.PAPER))
	var portrait := ColorRect.new()  # grey-box placeholder for the player sprite
	portrait.color = UI.INK.darkened(0.3)
	portrait.custom_minimum_size = Vector2(96, 96)
	pbox.add_child(UI.centered(portrait))
	hp_text = UI.label("", 18)
	pbox.add_child(hp_text)
	hp_bar = UI.bar(GameState.max_hp, GameState.hp, UI.INK)
	pbox.add_child(hp_bar)
	ink_text = UI.label("", 18)
	pbox.add_child(ink_text)
	ink_bar = UI.bar(GameState.max_ink, ink, UI.AI)
	pbox.add_child(ink_bar)
	status_text = UI.label("", 16, UI.MUTED)
	pbox.add_child(status_text)
	middle.add_child(player)

	enemy_row = HBoxContainer.new()
	enemy_row.alignment = BoxContainer.ALIGNMENT_CENTER
	enemy_row.add_theme_constant_override("separation", 18)
	enemy_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_child(enemy_row)

	# Actions: basic moves on one row, spells on the next
	var basic_row := HBoxContainer.new()
	var spell_row := HBoxContainer.new()
	for row in [basic_row, spell_row]:
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 10)
		root.add_child(row)
	basic_row.add_child(UI.nowrap(UI.label("Actions", 16, UI.MUTED)))
	spell_row.add_child(UI.nowrap(UI.label("Spells ", 16, UI.MUTED)))
	for i in ACTIONS.size():
		var id: String = ACTIONS[i]
		var b := UI.button("%d  %s" % [i + 1, _action_label(id)], 18, 170)
		b.tooltip_text = _action_tooltip(id)
		b.pressed.connect(_on_action.bind(id))
		if GameData.SPELLS.has(id):
			spell_row.add_child(b)
		else:
			basic_row.add_child(b)
		buttons[id] = b

	# Combat log
	var log_panel := UI.panel(Color(0, 0, 0, 0.35))
	log_panel.custom_minimum_size.y = 170
	log_box = RichTextLabel.new()
	log_box.bbcode_enabled = true
	log_box.scroll_following = true
	log_box.add_theme_font_size_override("normal_font_size", 17)
	log_box.add_theme_font_size_override("bold_font_size", 17)
	log_box.add_theme_color_override("default_color", UI.PAPER)
	log_panel.add_child(log_box)
	root.add_child(log_panel)


## The text on each action button, e.g. "Palindrome (3 Ink)".
func _action_label(id: String) -> String:
	match id:
		"strike": return "Strike"
		"shoot": return "Shoot"
		"bookmark": return "Bookmark"
	var spell: Dictionary = GameData.SPELLS[id]
	return "%s (%d Ink)" % [spell["name"], int(spell["cost"])]


## The text shown when hovering over a button. For spells this includes the
## literary device explanation (serious game element).
func _action_tooltip(id: String) -> String:
	match id:
		"strike": return "Melee: %d damage to the enemy at the front." % STRIKE_DMG
		"shoot": return "Ranged: %d damage to your target." % SHOOT_DMG
		"bookmark": return "Defend: block %d damage this turn and regain %d Ink." % [BOOKMARK_BLOCK, BOOKMARK_INK]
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
	hp_text.text = "HP %d / %d" % [GameState.hp, GameState.max_hp]
	ink_bar.max_value = GameState.max_ink
	ink_bar.value = ink
	ink_text.text = "Ink %d / %d" % [ink, GameState.max_ink]
	var statuses: Array = []
	if block > 0:
		statuses.append("Block %d" % block)
	if burn_turns > 0:
		statuses.append("Smog: %d dmg, %d turns" % [burn_damage, burn_turns])
	if hyperbole:
		statuses.append("Hyperbole ready (x2)")
	if GameState.damage_bonus > 0:
		statuses.append("Sharpened quill +%d" % GameState.damage_bonus)
	status_text.text = "\n".join(PackedStringArray(statuses))

	_fix_target()
	UI.clear(enemy_row)
	var front: int = _front()
	for i in enemies.size():
		enemy_row.add_child(_enemy_card(enemies[i], i, i == front))

	for id in buttons:
		var b: Button = buttons[id]
		var can_afford: bool = ink >= _cost(id)
		b.disabled = busy or finished_fight or not can_afford or (id == "hyperbole" and hyperbole)


## Builds one enemy's card: name, placeholder box, HP bar, resistances,
## next move and description. The gold border marks the current target.
func _enemy_card(e: Enemy, index: int, is_front: bool) -> Control:
	var selected: bool = index == target and e.is_alive()
	var border: Color = UI.GOLD if selected else e.color.darkened(0.2)
	var card := UI.panel(UI.PANEL, border, 4 if selected else 2)
	card.custom_minimum_size.x = 300 if e.is_boss else 220
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.gui_input.connect(_on_card_input.bind(index))
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)

	var tag: String = ""
	if e.is_boss:
		tag = "BOSS  "
	elif is_front:
		tag = "FRONT  "
	box.add_child(UI.label(tag + e.display_name, 22 if e.is_boss else 19, e.color.lightened(0.3)))

	var sprite := ColorRect.new()  # grey-box placeholder for the enemy sprite
	sprite.color = e.color
	sprite.custom_minimum_size = Vector2(120, 120) if e.is_boss else Vector2(72, 72)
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


## Keyboard shortcuts: 1-7 press the action buttons in order.
func _unhandled_key_input(event: InputEvent) -> void:
	if busy or finished_fight:
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		var n: int = key.keycode - KEY_1
		if n >= 0 and n < ACTIONS.size():
			_on_action(ACTIONS[n])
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

## THE PLAYER'S TURN. Called when an action button (or key 1-7) is pressed.
## Pays the Ink cost, explains the spell the first time, then does the action.
## Each branch of "match id" is one action. To add a spell, copy a branch.
func _on_action(id: String) -> void:
	if busy or finished_fight:
		return
	var cost: int = _cost(id)
	if ink < cost:
		_log("[color=#%s]Not enough Ink.[/color]" % UI.MUTED.to_html(false))
		return
	ink -= cost
	if GameData.SPELLS.has(id):
		stats["spells_cast"] += 1
		_explain_spell(id)

	match id:
		# Melee: always the front enemy.
		"strike":
			_hit(enemies[_front()], STRIKE_DMG + GameState.damage_bonus, "melee", _take_hyperbole(), "Strike")
		# Ranged: whichever enemy is targeted.
		"shoot":
			_hit(enemies[target], SHOOT_DMG + GameState.damage_bonus, "ranged", _take_hyperbole(), "Shoot")
		# Defend: block this turn and get some Ink back.
		"bookmark":
			block += BOOKMARK_BLOCK
			ink = mini(GameState.max_ink, ink + BOOKMARK_INK)
			_log("You mark your place and brace. Block %d, +%d Ink." % [BOOKMARK_BLOCK, BOOKMARK_INK])
		# Free action: doubles the next attack, costs a little HP.
		"hyperbole":
			hyperbole = true
			GameState.hp = maxi(1, GameState.hp - HYPERBOLE_HP_COST)
			_log("You exaggerate wildly. Your next attack will be TWICE as strong. (-%d HP)" % HYPERBOLE_HP_COST)
			_refresh()
			return  # free action: the turn continues
		# Three hits on the target, like three words starting with the same sound.
		"alliteration":
			var mult: float = _take_hyperbole()
			var dmg: int = ALLITERATION_DMG + int(GameState.damage_bonus * 0.5)
			for _i in 3:
				_hit(enemies[target], dmg, "literature", mult, "Alliteration")
		# Hits back-to-front, then front-to-back: the same both ways, like a palindrome.
		"palindrome":
			var mult: float = _take_hyperbole()
			var dmg: int = PALINDROME_DMG + int(GameState.damage_bonus * 0.5)
			var order: Array = []
			for i in range(enemies.size() - 1, -1, -1):
				order.append(i)
			for i in enemies.size():
				order.append(i)
			for i in order:
				_hit(enemies[i], dmg, "literature", mult, "Palindrome")
		# Opens the typing challenge; the turn ends when it closes.
		"recite":
			_start_recite()
			return  # the typing challenge ends the turn when it closes
	_after_player_action()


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

	if not e.is_alive():
		if e.is_boss:
			var data: Dictionary = GameData.boss_for_floor(GameState.floor_num)
			_log("[color=#%s][b]%s[/b]: \"%s\"[/color]" % [e.color.to_html(false), e.display_name, data["defeat"]])
		_log("[color=#%s]%s has been deleted.[/color]" % [UI.GOOD.to_html(false), e.display_name])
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
	busy = false
	stats["recite_attempts"] += 1
	stats["recite_total"] += accuracy
	var dmg: float = float(RECITE_DMG + GameState.damage_bonus) * accuracy
	if accuracy >= 0.98:
		dmg *= 1.25
		_log("[color=#%s]A perfect recital![/color]" % UI.GOOD.to_html(false))
	elif accuracy < 0.3:
		_log("You stumble over the words.")
	_log("[i]\"%s\"[/i]  %s. Accuracy %d%%." % [quote["line"], quote["source"], int(round(accuracy * 100.0))])
	_hit(enemies[target], int(round(dmg)), "literature", _take_hyperbole(), "Recite")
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

	# Start of the player's next turn
	block = 0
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
		"heal":
			e.hp = mini(e.max_hp, e.hp + value)
			_log("%s uses %s and heals %d." % [e.display_name, move_name, value])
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
		"charge":
			_log("%s uses %s. Something enormous is powering up..." % [e.display_name, move_name])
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
	_log("[color=#%s][b]Floor cleared.[/b][/color]" % UI.GOOD.to_html(false))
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
