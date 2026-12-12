# Slain

A turn-based roguelite for SOFT8009 Game Development. You play a librarian who has scanned herself into the machine to climb a tower of datacentres, fighting AI agents on every floor and a model boss on every third floor.

Built with Godot 4.3 or later, using the Compatibility renderer.

## Running it

1. Open Godot, click **Import**, and pick `project.godot`.
2. Press **F5** (Run Project).

## How to play

- **Click an enemy** to target it. The gold arrow and gold nameplate show your target; a sword icon marks the front enemy.
- You start with a sword, a bow, 3 health potions and a dictionary (your spellbook) holding one spell, **Alliteration**.
- Each turn, pick a tab from the menu, Pokémon style: **Attack**, **Dictionary** or **Bag**. Then pick an action, or **Back** (Esc) to return. The number keys match the numbers on the buttons.
  - **Attack → Strike** (sword, melee) only reaches the enemy at the **front** (leftmost).
  - **Attack → Shoot** (bow, ranged) hits your target.
  - **Attack → Bookmark** blocks damage and gives back Ink.
  - **Bag → Potion** heals you and doesn't end your turn. Buy more in the shop.
- **Dictionary** spells cost Ink and are named after literary devices. Hover over one to learn the device.
  - **Hyperbole** is free and doesn't end your turn: it doubles your next attack.
  - **Recite** opens a typing challenge with a public-domain line. Accuracy sets the damage.
- Everyone stands on the floor with a nameplate above them: name, HP bar (it drains with every hit) and, for enemies, what they'll do next. Hover over an enemy for its resistances and weaknesses. Your HP, Ink and statuses are in the bottom-right corner.
- Winning a fight earns coins (double for a boss). After every normal floor, the **shop** sells potions, ink wells, armour and whetstones. Armour gives you block at the start of every turn.
- After every boss, an archive record gives real facts about the company behind that model. This is the serious game element.
- Then the boss's **treasure room** offers three chests: a new spell for your dictionary (while there are any left to learn) and two strong buffs. You take one.

## Project layout

| Path | What's in it |
|---|---|
| `scenes/main.tscn` | The only scene. It swaps screens in and out. |
| `scripts/main.gd` | Screen flow: title, intro, combat, shop, boss fact, treasure room, ending |
| `scripts/game_state.gd` | Autoload `GameState`: HP, floor, coins, potions, armour, known spells and upgrades for the current run |
| `scripts/analytics.gd` | Autoload `Analytics`: writes playtest data to CSV |
| `scripts/data/game_data.gd` | **All content**: enemies, bosses, spells, quotes, story text, boss facts |
| `scripts/combat/enemy.gd` | One enemy's stats, moves and intent |
| `scripts/ui/*.gd` | One script per screen, plus `ui.gd` helpers for colours and widgets |
| `assets/sprites/` | All the pixel art: action and spell effects at the top level, the librarian's animation sheets in `librarian/`, plus `enemies/`, `bosses/`, `backgrounds/`, `ui/` (frames, buttons, bars), `icons/`, `items/`, `fx/` and `title/` |
| `tests/smoke_combat.gd` | Headless check that every action and its animation runs |
| `tests/smoke_shop.gd` | Headless check of the shop, the treasure rooms and the screen order |

The UI is built in code, and every piece of it is pixel art from `assets/sprites/`, drawn at 2x with hard pixels:
- **Look of every button, panel, tooltip, bar and text box:** `UI.make_theme()` in `ui.gd` builds it from the frames in `ui/`, and `main.gd` applies it to the whole game. Frames are 9-slice: the corners keep their shape and the middle stretches. Each `FRAME_` constant in `ui.gd` gives the image and its border width.
- **Backgrounds:** `main.gd` picks one per screen. Combat uses the area's `"background"` in `GameData.BOSSES`.
- **Enemies:** `enemies/<id>.png` (48x48, facing left). **Bosses:** `bosses/boss_<id>.png` (true pixel art, at most 64x64), e.g. `bosses/boss_llama.png`. They are picked up automatically; a boss without a sprite shows as a box in its colour. The original downloaded pictures they were made from are kept in `bosses/source/` (Godot ignores that folder).
- **Icons:** spells, shop items and treasures name theirs with an `"icon"` key in `game_data.gd`.
- **Animated effects:** horizontal sprite sheets of equal-sized frames. The frame count is noted next to each one at the top of `combat_screen.gd`.
- **The librarian:** `librarian/` holds her animations (idle, walk, sword, bow, cast, defend, hurt, drink): 64x64 frames, facing right, feet on the same spot in every frame. `LIB` at the top of `combat_screen.gd` lists each sheet's frame count and speed. Attacks land on frame 4 (`LIB_IMPACT_FRAME`). To strike, she walks to the front enemy and back.
- **Intro cutscene:** `intro_screen.gd` shows the intro pages over animated scenes from `intro/`: 320x180 backgrounds drawn 4x, the floor on row 150, with her sheets (including the intro-only ones in `intro/`) placed on it. Esc skips it.

## Testing

```
godot --headless --path . --script res://tests/smoke_combat.gd
godot --headless --path . --script res://tests/smoke_shop.gd
```

Each prints `SMOKE OK` when it passes. `smoke_combat` checks that every action plays its animation, deals its damage and cleans up after itself. `smoke_shop` checks buying, the treasure rooms and which screen follows which floor. Tests don't write to the playtest CSV. With the Flatpak build, use `flatpak run org.godotengine.Godot` instead of `godot`.

## Changing the game

Most changes only need `scripts/data/game_data.gd`:
- **Balance:** enemy `hp`, move `value`, `resist` multipliers (0.5 = resists, 1.5 = weak).
- **New enemy:** copy an entry in `MINIONS`.
- **Boss order:** the order of `BOSSES` decides which boss guards floors 3, 6, 9, 12 and 15.
- **Story:** `INTRO_PAGES`, `FLOOR_NOTES`, `ENDING_PAGES`. Each intro page has its own animated scene in `scripts/ui/intro_screen.gd` → `_build_scene()`, so adding or removing an intro page also needs a scene added or removed there.
- **Boss facts:** `BOSS_FACTS`. Keep them factual, say "alleged" for anything not decided in court, and list your sources.
- **Starting spells:** `STARTING_SPELLS`.
- **Shop:** prices and effects in `SHOP_ITEMS`. A new item also needs a branch in `shop_screen.gd` → `_buy()`.
- **Treasure rooms:** buffs in `TREASURES`. A new one also needs a branch in `treasure_screen.gd` → `_take()`.

Player numbers (damage, Ink, HP) are at the top of `scripts/ui/combat_screen.gd` and `scripts/game_state.gd`. Coins per floor are in `GameState.coins_for_floor()`.

## Playtest data

Every fight, shop purchase (`shop_buy`), shop exit with coins left (`shop_leave`), treasure choice (`treasure`) and boss fact screen adds a row to `slain_analytics.csv`:
- Windows: `%APPDATA%\Godot\app_userdata\Slain\`
- macOS: `~/Library/Application Support/Godot/app_userdata/Slain/`
- Linux: `~/.local/share/godot/app_userdata/Slain/`
- Linux with the Flatpak Godot: `~/.var/app/org.godotengine.Godot/data/godot/app_userdata/Slain/`

The game-over screen also shows the full path. Open the file in Google Sheets or Excel to chart turns per fight, damage by type, typing accuracy and time spent reading the boss facts.

## Asset credits

List every downloaded asset here and in the GDD. The game uses Godot's default font.

| Asset | Source |
|---|---|
| `assets/sprites/*.png` (ink arrow, quill blade, bookmark shield, hyperbole burst, alliteration glyph, palindrome wave, recite blast, ink hit, glitch hit) | AI-generated pixel art, December 2026. Tool: TODO (name the tool used). The quill blade is no longer used in game (the sword is in her animations) but is kept as reference art for prompts. |
| `assets/sprites/librarian/` (her animation sheets) | AI-generated pixel art, December 2026. Tool: TODO (name the tool used) |
| `assets/sprites/intro/` (the intro cutscene's scenes and sprites) | AI-generated pixel art, December 2026. Tool: TODO (name the tool used) |
| `assets/sprites/enemies/`, `backgrounds/`, `ui/`, `icons/`, `items/`, `fx/`, `title/` | AI-generated pixel art, December 2026. Tool: TODO (name the tool used) |
| `assets/sprites/bosses/` | Pixel-art versions of the AI companies' logos, converted for the game (shrunk to one pixel per bead; Grok recoloured; DeepSeek's background removed; the llama filled in) from the originals in `bosses/source/`: the ChatGPT logo from zonalogo.com, the others as bead patterns made with makebead.com. The logos are trademarks of their owners and are used here for commentary in a non-commercial coursework project. |
