extends Control
# =============================================================================
# main.gd  -  THE GAME'S "DIRECTOR"
# =============================================================================
# This is the script on the only scene in the game (scenes/main.tscn).
# It doesn't play the game itself. It decides WHICH SCREEN is showing and
# moves to the next one when a screen says it's finished.
#
# The order of screens is:
#   Title -> Intro story -> Combat -> Shop -> Combat -> ...
#   After a boss floor: Combat -> Boss fact -> Treasure room -> Combat -> ...
#   After the floor 15 boss: Boss fact -> Ending
#   If the player dies in combat -> Game Over -> Title or a new run
#
# How it works: every screen is a script that builds itself in code.
# main.gd creates the screen with .new(), listens for its signal
# (e.g. "finished", "won", "lost"), and swaps in the next screen.
#
# EDIT THIS FILE WHEN: you want to add a new screen (e.g. a shop or a map),
# or change the order screens appear in.
# =============================================================================

# Each screen's script, loaded once when the game starts.
# To add a new screen: make a script in scripts/ui/, preload it here,
# then create it with .new() in a function below.
const TitleScreen := preload("res://scripts/ui/title_screen.gd")
const StoryScreen := preload("res://scripts/ui/story_screen.gd")
const CombatScreen := preload("res://scripts/ui/combat_screen.gd")
const ShopScreen := preload("res://scripts/ui/shop_screen.gd")
const TreasureScreen := preload("res://scripts/ui/treasure_screen.gd")
const FactScreen := preload("res://scripts/ui/fact_screen.gd")
const GameOverScreen := preload("res://scripts/ui/game_over_screen.gd")

# The screen that is showing right now, so we can remove it when swapping.
var current: Control


## Runs once when the game starts: draws the dark background, then shows the title.
func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = UI.BG
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	show_title()


## Removes the current screen and puts a new one in its place, filling the window.
func _swap(screen: Control) -> void:
	if current:
		current.queue_free()
	current = screen
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Shows the title screen. "Begin" calls _on_start().
func show_title() -> void:
	var s = TitleScreen.new()
	s.start_pressed.connect(_on_start)
	_swap(s)


## Starts a fresh run: resets the player (GameState), then shows the intro story.
## Also used by "Climb again" on the game over screen.
func _on_start() -> void:
	GameState.new_run()
	Analytics.log_event("run_start")
	var s = StoryScreen.new()
	s.setup("The Librarian", GameData.INTRO_PAGES, "Enter the Tower")
	s.finished.connect(show_combat)
	_swap(s)


## Starts a fight on the current floor (GameState.floor_num).
func show_combat() -> void:
	var s = CombatScreen.new()
	s.won.connect(_on_combat_won)
	s.lost.connect(_on_combat_lost)
	_swap(s)


## Called when every enemy on the floor is dead.
## boss_id is "" for normal floors, or e.g. "llama" after a boss, which first
## shows that boss's fact screen (the serious game element).
func _on_combat_won(boss_id: String) -> void:
	if boss_id != "":
		var f = FactScreen.new()
		f.setup(boss_id)
		f.finished.connect(_after_floor)
		_swap(f)
	else:
		_after_floor()


## After a floor (and any boss fact): show the ending if this was the last
## floor, the treasure room after a boss, otherwise the shop.
func _after_floor() -> void:
	if GameState.floor_num >= GameData.MAX_FLOOR:
		Analytics.log_event("run_won", {"floor": GameState.floor_num, "player_hp": GameState.hp})
		var s = StoryScreen.new()
		s.setup("The Top of the Tower", GameData.ENDING_PAGES, "Back to the title")
		s.finished.connect(show_title)
		_swap(s)
		return
	var r
	if GameData.is_boss_floor(GameState.floor_num):
		r = TreasureScreen.new()
	else:
		r = ShopScreen.new()
	r.finished.connect(_on_reward_done)
	_swap(r)


## The player left the shop or took a treasure: go up one floor and fight.
func _on_reward_done() -> void:
	GameState.floor_num += 1
	show_combat()


## The player's HP hit 0: log it for playtesting and show the game over screen.
func _on_combat_lost() -> void:
	Analytics.log_event("run_lost", {"floor": GameState.floor_num})
	var s = GameOverScreen.new()
	s.retry.connect(_on_start)
	s.quit_to_title.connect(show_title)
	_swap(s)
