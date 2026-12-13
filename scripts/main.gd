extends Control
# =============================================================================
# main.gd  -  THE GAME'S "DIRECTOR"
# =============================================================================
# This is the script on the only scene in the game (scenes/main.tscn).
# It doesn't play the game itself. It decides WHICH SCREEN is showing and
# moves to the next one when a screen says it's finished.
#
# The order of screens is:
#   Title -> Intro cutscene -> Map -> (the room picked) -> Map -> ...
#   Rooms: Fight, Elite (-> its cache of relics), Shop, Reading room (rest),
#   Event. Every 3rd floor is the boss: Combat -> Boss fact -> Treasure room.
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
const IntroScreen := preload("res://scripts/ui/intro_screen.gd")
const CombatScreen := preload("res://scripts/ui/combat_screen.gd")
const ShopScreen := preload("res://scripts/ui/shop_screen.gd")
const TreasureScreen := preload("res://scripts/ui/treasure_screen.gd")
const FactScreen := preload("res://scripts/ui/fact_screen.gd")
const GameOverScreen := preload("res://scripts/ui/game_over_screen.gd")
const MapScreen := preload("res://scripts/ui/map_screen.gd")
const RestScreen := preload("res://scripts/ui/rest_screen.gd")
const EventScreen := preload("res://scripts/ui/event_screen.gd")
const RewardScreen := preload("res://scripts/ui/reward_screen.gd")

# The screen that is showing right now, so we can remove it when swapping.
var current: Control
# The pixel-art backdrop behind every screen. Each _swap() picks its image.
var backdrop: TextureRect


## Runs once when the game starts: applies the pixel-art look (UI.make_theme())
## to the whole game, sets up the backdrop, then shows the title.
func _ready() -> void:
	# On the root window, so pop-ups like tooltips get the look too.
	get_tree().root.theme = UI.make_theme()
	var fill := ColorRect.new()  # dark fill, seen around the backdrop on very wide windows
	fill.color = UI.BG
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fill)
	fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop = TextureRect.new()
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	show_title()


## Removes the current screen and puts a new one in its place, filling the
## window. background is an image in assets/sprites/backgrounds/ (no .png).
func _swap(screen: Control, background: String) -> void:
	if current:
		current.queue_free()
	current = screen
	backdrop.texture = load("%sbackgrounds/%s.png" % [UI.SPRITES, background])
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## Shows the title screen. "Begin" calls _on_start().
func show_title() -> void:
	var s = TitleScreen.new()
	s.start_pressed.connect(_on_start)
	_swap(s, "title_tower")


## Starts a fresh run: resets the player (GameState), then shows the intro story.
## Also used by "Climb again" on the game over screen.
func _on_start() -> void:
	GameState.new_run()
	Analytics.log_event("run_start")
	var s = IntroScreen.new()  # the story pages with an animated scene behind each
	s.setup("The Librarian", GameData.INTRO_PAGES, "Enter the Tower")
	s.finished.connect(show_map)
	_swap(s, "title_tower")


## Shows the map of the Tower; picking a room calls _enter_room().
func show_map() -> void:
	var s = MapScreen.new()
	s.chosen.connect(_enter_room)
	_swap(s, GameData.background_for_floor(GameState.next_floor()))


## The player picked room i on the next floor: open it. Every room except a
## fight comes back to the map when it's done.
func _enter_room(i: int) -> void:
	GameState.enter_room(i)
	Analytics.log_event("map", {"floor": GameState.floor_num, "detail": GameState.room, "player_hp": GameState.hp})
	match GameState.room:
		"shop":
			var shop = ShopScreen.new()
			shop.finished.connect(show_map)
			_swap(shop, "shop_stall")
		"rest":
			var rest = RestScreen.new()
			rest.finished.connect(show_map)
			_swap(rest, GameData.background_for_floor(GameState.floor_num))
		"event":
			var event = EventScreen.new()
			event.finished.connect(show_map)
			_swap(event, GameData.background_for_floor(GameState.floor_num))
		_:  # fight, elite, boss
			show_combat()


## Starts a fight on the current floor (GameState.floor_num).
func show_combat() -> void:
	var s = CombatScreen.new()
	s.won.connect(_on_combat_won)
	s.lost.connect(_on_combat_lost)
	_swap(s, GameData.background_for_floor(GameState.floor_num))


## Called when every enemy on the floor is dead.
## boss_id is "" for normal floors, or e.g. "llama" after a boss, which first
## shows that boss's fact screen (the serious game element).
func _on_combat_won(boss_id: String) -> void:
	var r = RewardScreen.new()
	r.setup(current.get("rewards") if current and current.get("rewards") != null else [])
	r.finished.connect(_after_rewards.bind(boss_id))
	_swap(r, GameData.background_for_floor(GameState.floor_num))


## After the reward screen: a boss first shows its fact screen.
func _after_rewards(boss_id: String) -> void:
	if boss_id != "":
		var f = FactScreen.new()
		f.setup(boss_id)
		f.finished.connect(_after_floor)
		_swap(f, "archive_record")
	else:
		_after_floor()


## After a fight (and any boss fact): show the ending if this was the last
## floor, the treasure room after a boss or an elite, otherwise the map.
func _after_floor() -> void:
	if GameState.floor_num >= GameData.MAX_FLOOR:
		Analytics.log_event("run_won", {"floor": GameState.floor_num, "player_hp": GameState.hp})
		var s = StoryScreen.new()
		s.setup("The Top of the Tower", GameData.ENDING_PAGES, "Back to the title")
		s.finished.connect(show_title)
		_swap(s, "ending_library")
		return
	if GameData.is_boss_floor(GameState.floor_num) or GameState.room == "elite":
		var t = TreasureScreen.new()
		t.finished.connect(show_map)
		_swap(t, "treasure_room")
	else:
		show_map()


## The player's HP hit 0: log it for playtesting and show the game over screen.
func _on_combat_lost() -> void:
	Analytics.log_event("run_lost", {"floor": GameState.floor_num})
	var s = GameOverScreen.new()
	s.retry.connect(_on_start)
	s.quit_to_title.connect(show_title)
	_swap(s, "game_over")
