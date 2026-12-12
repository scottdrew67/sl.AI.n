extends Node
# =============================================================================
# analytics.gd  -  PLAYTEST DATA LOGGER  (Autoload: "Analytics")
# =============================================================================
# Writes a line to a spreadsheet file (CSV) every time something worth
# measuring happens. We use this for the Playtesting / Analytics section of
# the GDD (5 marks): open the file in Google Sheets or Excel and make charts.
#
# What gets logged (search the project for "Analytics.log_event" to see where):
#   run_start  - a new run began
#   fight      - a fight ended (turns, damage by type, typing accuracy, time)
#   map        - which room the player picked on the map
#   shop_buy / shop_leave / treasure / rest / event - what the player chose there
#   fact_read  - how many seconds the player spent on a boss fact screen
#   run_won / run_lost - how the run ended
#
# EDIT THIS FILE WHEN: you want a new column. Add it to COLUMNS, then pass it
# in the dictionary when calling Analytics.log_event("event", {...}).
# =============================================================================
#
# Where the file is saved (user://slain_analytics.csv):
#   Windows: %APPDATA%\Godot\app_userdata\Slain\slain_analytics.csv
#   macOS:   ~/Library/Application Support/Godot/app_userdata/Slain/
#   Linux:   ~/.local/share/godot/app_userdata/Slain/
# The game over screen also shows the full path.

const PATH := "user://slain_analytics.csv"
# The spreadsheet's columns, in order. Any column not passed in is left blank.
const COLUMNS := [
	"session_id", "timestamp", "event", "floor", "detail", "turns", "result",
	"player_hp", "dmg_melee", "dmg_ranged", "dmg_literature", "spells_cast",
	"recite_attempts", "recite_avg_accuracy", "seconds",
]

# A random ID per game launch, so you can tell different testers apart.
var session_id: String = ""
# Set to false to stop writing rows. The tests do this so they don't put fake
# purchases into the real playtest spreadsheet.
var enabled: bool = true


func _ready() -> void:
	randomize()
	session_id = "%d-%d" % [int(Time.get_unix_time_from_system()), randi() % 10000]


## Adds one row to the CSV file.
## Example: Analytics.log_event("reward", {"floor": 2, "detail": "rest"})
## Creates the file with a header row the first time.
func log_event(event: String, values: Dictionary = {}) -> void:
	if not enabled:
		return
	var row: Dictionary = values.duplicate()
	row["session_id"] = session_id
	row["timestamp"] = Time.get_datetime_string_from_system()
	row["event"] = event
	var parts := PackedStringArray()
	for col in COLUMNS:
		# Commas would break the CSV, so swap them out.
		parts.append(str(row.get(col, "")).replace(",", ";"))

	var f: FileAccess
	if FileAccess.file_exists(PATH):
		f = FileAccess.open(PATH, FileAccess.READ_WRITE)
		if f:
			f.seek_end()
	else:
		f = FileAccess.open(PATH, FileAccess.WRITE)
		if f:
			f.store_line(",".join(PackedStringArray(COLUMNS)))
	if f == null:
		push_warning("Analytics: could not open %s" % PATH)
		return
	f.store_line(",".join(parts))
	f.close()


## The real folder path of the CSV, shown on the game over screen.
func file_path_for_display() -> String:
	return ProjectSettings.globalize_path(PATH)
