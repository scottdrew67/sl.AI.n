extends Node
# =============================================================================
# game_state.gd  -  THE PLAYER'S CURRENT RUN  (Autoload: "GameState")
# =============================================================================
# An "autoload" is a script Godot keeps alive the whole time the game runs.
# Any script can reach it by name, e.g. GameState.hp or GameState.floor_num.
# (Autoloads are set up in Project > Project Settings > Globals > Autoload.)
#
# Screens get deleted when you move on, so anything that must SURVIVE between
# screens lives here: HP, the floor you're on, upgrades, bosses beaten.
#
# EDIT THIS FILE WHEN: you want to change the player's starting stats, or how
# many enemies appear on each floor.
# =============================================================================

# ---- Starting stats (change these to balance the game) ----
const START_HP := 80
const START_MAX_INK := 10
const START_INK := 5
const INK_PER_TURN := 2

# ---- Current run (these change while playing) ----
var floor_num: int = 1
var max_hp: int = START_HP
var hp: int = START_HP
var max_ink: int = START_MAX_INK
var damage_bonus: int = 0
var bosses_defeated: Array = []
var spells_seen: Dictionary = {}  # spell id -> true once its device has been explained


## Resets everything for a brand new run. Called when the player presses Begin
## or Climb again.
func new_run() -> void:
	floor_num = 1
	max_hp = START_HP
	hp = START_HP
	max_ink = START_MAX_INK
	damage_bonus = 0
	bosses_defeated.clear()
	spells_seen.clear()


## Builds the enemies for a floor. Every third floor is a boss.
## Example: build_enemies(4) might return [Spam Bot, Summariser].
## Normal enemies get 12% more HP for every floor climbed (hp_scale).
func build_enemies(n: int) -> Array:
	var result: Array = []
	var hp_scale: float = 1.0 + 0.12 * float(n - 1)
	if GameData.is_boss_floor(n):
		result.append(Enemy.from_data(GameData.boss_for_floor(n), 1.0, true))
		return result
	# Floor 1 is a one-on-one tutorial fight; later floors bring more agents.
	var count: int = 1
	if n > 1:
		count = 2
	if n >= 7 and n % 3 == 2:
		count = 3
	var pool: Array = GameData.MINIONS.duplicate()
	if n == 1:
		pool = [GameData.MINIONS[0]]
	for i in count:
		var data: Dictionary = pool[randi() % pool.size()]
		result.append(Enemy.from_data(data, hp_scale, false))
	return result
