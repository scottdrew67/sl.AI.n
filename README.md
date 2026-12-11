# Slain

A turn-based roguelite for SOFT8009 Game Development. You play a librarian who has scanned herself into the machine to climb a tower of datacentres, fighting AI agents on every floor and a model boss on every third floor.

Built with Godot 4.3 or later, using the Compatibility renderer.

## Running it

1. Open Godot, click **Import**, and pick `project.godot`.
2. Press **F5** (Run Project).

## How to play

- **Click an enemy** to target it. The gold border shows your target.
- Each turn, pick one action. Keys **1 to 7** work too.
  - **Strike** (melee) only reaches the enemy at the **front** (leftmost).
  - **Shoot** (ranged) hits your target.
  - **Bookmark** blocks damage and gives back Ink.
- **Spells** cost Ink and are named after literary devices. Hover over one to learn the device.
  - **Hyperbole** is free and doesn't end your turn: it doubles your next attack.
  - **Recite** opens a typing challenge with a public-domain line. Accuracy sets the damage.
- Each enemy card shows what it will do next, plus its resistances and weaknesses.
- After every boss, an archive record gives real facts about the company behind that model. This is the serious game element.

## Project layout

| Path | What's in it |
|---|---|
| `scenes/main.tscn` | The only scene. It swaps screens in and out. |
| `scripts/main.gd` | Screen flow: title, intro, combat, boss fact, reward, ending |
| `scripts/game_state.gd` | Autoload `GameState`: HP, floor, upgrades for the current run |
| `scripts/analytics.gd` | Autoload `Analytics`: writes playtest data to CSV |
| `scripts/data/game_data.gd` | **All content**: enemies, bosses, spells, quotes, story text, boss facts |
| `scripts/combat/enemy.gd` | One enemy's stats, moves and intent |
| `scripts/ui/*.gd` | One script per screen, plus `ui.gd` helpers for colours and widgets |

The UI is built in code with grey-box shapes so it runs without any art. To add sprites, replace the `ColorRect` placeholders in `combat_screen.gd` (look for "grey-box placeholder").

## Changing the game

Most changes only need `scripts/data/game_data.gd`:
- **Balance:** enemy `hp`, move `value`, `resist` multipliers (0.5 = resists, 1.5 = weak).
- **New enemy:** copy an entry in `MINIONS`.
- **Boss order:** the order of `BOSSES` decides which boss guards floors 3, 6, 9, 12 and 15.
- **Story:** `INTRO_PAGES`, `FLOOR_NOTES`, `ENDING_PAGES`.
- **Boss facts:** `BOSS_FACTS`. Keep them factual, say "alleged" for anything not decided in court, and list your sources.

Player numbers (damage, Ink, HP) are at the top of `scripts/ui/combat_screen.gd` and `scripts/game_state.gd`.

## Playtest data

Every fight, reward choice and boss fact screen adds a row to `slain_analytics.csv`:
- Windows: `%APPDATA%\Godot\app_userdata\Slain\`
- macOS: `~/Library/Application Support/Godot/app_userdata/Slain/`
- Linux: `~/.local/share/godot/app_userdata/Slain/`

The game-over screen also shows the full path. Open the file in Google Sheets or Excel to chart turns per fight, damage by type, typing accuracy and time spent reading the boss facts.

## Asset credits

No external assets yet. The game uses Godot's default font and placeholder shapes. List every downloaded asset here and in the GDD.
