# Slain

A turn-based roguelite for SOFT8009 Game Development. You play a librarian who has scanned herself into the machine to climb a tower of datacentres, fighting AI agents across five areas of five floors each, with a model boss at the top of every area (25 floors in all).

Built with Godot 4.3 or later, using the Compatibility renderer.

## Running it

1. Open Godot, click **Import**, and pick `project.godot`.
2. Press **F5** (Run Project).

## How to play

- **The map.** Before every floor you pick a room on the map of the Tower, Slay the Spire style. Each room leads to the one above it and one beside it, so plan your route. Rooms: **Fight**, **Elite** (one tough agent from the second area up: extra coins and a choice of relics), **Shop**, **Reading room** (rest to heal 30% of your max HP, or study to upgrade a spell) and **Event** (a short scene with choices, e.g. a shelf of pirated books: read one, burn them or post them back). Each area has exactly one **shop**, so two shops never connect. In every area you pick rooms on the first floors, then come **two compulsory fights** nobody can route around, then the boss (floors 5, 10, 15, 20 and 25). Hover over a room to see what it is.
- **Click an enemy** to target it. The gold arrow and gold nameplate show your target; a sword icon marks the front enemy.
- You start with a sword, a bow, 3 health potions and a dictionary (your spellbook) holding one spell, **Alliteration**.
- Each turn, pick a tab from the menu, Pokémon style: **Attack**, **Dictionary** or **Bag**. Then pick an action, or **Back** (Esc) to return. The number keys match the numbers on the buttons.
  - **Attack → Strike** (sword, melee) only reaches the enemy at the **front** (leftmost).
  - **Attack → Shoot** (bow, ranged) hits your target.
  - **Attack → Bookmark** blocks damage and gives back Ink.
  - **Bag** holds your potions. Drinking one never ends your turn: **Health** (heal 25), **Ink Tonic** (+5 Ink), **Iron-Gall Draught** (+12 block), **Lamp Oil** (thrown: 10 damage to every enemy) and **Strong Coffee** (+4 damage for the rest of the fight). Buy them in the shop.
  - **Critical hits:** any hit can be critical for x1.5 damage. Yours land 10% of the time to start (Reading Spectacles raise that); enemies' 8%. A critical hit shows as a big gold number with a "!".
- **Dictionary** spells cost Ink and are named after literary devices. Hover over one to learn the device.
  - **Hyperbole** is free and doesn't end your turn: it doubles your next attack.
  - **Recite** opens a typing challenge with a public-domain line. Accuracy sets the damage.
- Everyone stands on the floor with a nameplate above them: name, HP bar (it drains with every hit) and, for enemies, what they'll do next. Hover over an enemy for its resistances and weaknesses. Your HP, Ink, coins and statuses are in the bottom-right corner.
- After every won fight a screen lists what you received. Winning a fight earns coins (half as much again for an elite, double for a boss), and has a 40% chance to drop a health potion (elites and bosses always drop one; `POTION_DROP_CHANCE` in `game_state.gd`). The **shop** sells potions and **passive items** that raise a base stat for the rest of the run and stack: Ink Well (max Ink), Leather-bound Armour (block every turn), Whetstone (damage), Bookbinder's Thread (max HP), Reading Spectacles (critical chance), Blotting Pad (Ink per turn) and Prepared Notes (starting Ink). Items also turn up in treasure rooms and events. Your items show beside your relics.
- **Relics** are passive items with a trigger, like *Marginalia* (the first spell in each fight is free). They show in the top bar; hover over one to see what it does.
- **Upgraded spells** get a + on their name (e.g. *Alliteration+* hits four times). The tooltip shows the upgraded effect.
- After every boss, an archive record gives real facts about the company behind that model. This is the serious game element.
- Then the boss's **treasure room** offers three chests: a new spell for your dictionary (while there are any left to learn) and two strong buffs or a relic. You take one.
- There are nine spells, each named after a literary device: Alliteration, Palindrome, Hyperbole, Recite, Onomatopoeia, Metaphor, Irony, Foreshadowing and Personification. You start with one and find the rest in treasure rooms and events.

## Project layout

| Path | What's in it |
|---|---|
| `scenes/main.tscn` | The only scene. It swaps screens in and out. |
| `scripts/main.gd` | Screen flow: title, intro, map, the room picked (combat, shop, rest, event), boss fact, treasure room, ending |
| `scripts/game_state.gd` | Autoload `GameState`: HP, floor, coins, potions, armour, known and upgraded spells, relics and the map for the current run; `apply_effects()` for event choices |
| `scripts/analytics.gd` | Autoload `Analytics`: writes playtest data to CSV |
| `scripts/data/game_data.gd` | **All content**: enemies, elites, bosses, spells, relics, rooms, events, quotes, story text, boss facts |
| `scripts/combat/enemy.gd` | One enemy's stats, moves and intent |
| `scripts/ui/*.gd` | One script per screen, plus `ui.gd` helpers for colours and widgets |
| `assets/sprites/` | All the pixel art: action and spell effects at the top level, the librarian's animation sheets in `librarian/`, plus `enemies/`, `bosses/`, `backgrounds/`, `ui/` (frames, buttons, bars), `icons/`, `items/`, `fx/` and `title/` |
| `tests/smoke_combat.gd` | Headless check that every action and its animation runs |
| `tests/smoke_shop.gd` | Headless check of the shop, treasure rooms, elite caches, the map, rest sites, events and the screen order |

The UI is built in code, and every piece of it is pixel art from `assets/sprites/`, drawn at 2x with hard pixels:
- **Look of every button, panel, tooltip, bar and text box:** `UI.make_theme()` in `ui.gd` builds it from the frames in `ui/`, and `main.gd` applies it to the whole game. Frames are 9-slice: the corners keep their shape and the middle stretches. Each `FRAME_` constant in `ui.gd` gives the image and its border width.
- **Backgrounds:** `main.gd` picks one per screen. Combat uses the area's `"background"` in `GameData.BOSSES`.
- **Enemy animations:** `enemy_anims/<id>_<name>.png`: idle, walk, attack, hurt, plus steal (Scraper) and block (Summariser). 64x64 frames, facing left, base on the same row in every frame; `ENEMY_ANIMS` in `combat_screen.gd` lists frame counts and speeds. An enemy with these sheets walks over to the librarian for melee attacks, and its blow lands on frame 4. Boss sheets (`boss_<id>_<name>.png`, same names) are picked up automatically if added; until then bosses use their still sprite.
- **Borrowed art:** an enemy with `"art"` in its data (e.g. `"art": "spam_bot", "tint": "a8ff8a"`) uses that enemy's sheets, tinted. The new minions and the elites do this until they get their own art. Likewise, an icon path ending in `#rrggbb` (e.g. `"icons/shield.png#c98fe0"`) is a one-colour copy of that icon, used for the new spells and the relics.
- **Enemies:** `enemies/<id>.png` (48x48, facing left; used if an enemy has no animation sheets). **Bosses:** `bosses/boss_<id>.png` (true pixel art, at most 64x64), e.g. `bosses/boss_llama.png`. They are picked up automatically; a boss without a sprite shows as a box in its colour. The original downloaded pictures they were made from are kept in `bosses/source/` (Godot ignores that folder).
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
- **New enemy:** copy an entry in `MINIONS` (or `ELITES` for elite rooms).
- **Map:** how often each room appears is `ROOM_WEIGHTS`; how much resting heals is `REST_HEAL`. The map's shape is in `GameState.make_map()`.
- **Events:** add an entry to `EVENTS`. Choices use the effect keys listed above it; no code needed.
- **Relics:** an entry in `RELICS`, plus its effect in `combat_screen.gd` (search for an existing relic's id to see where they hook in).
- **Spells:** an entry in `SPELLS` (with its `"upgrade"` text), plus a branch in `combat_screen.gd` → `_on_action()` and its `[normal, upgraded]` numbers at the top of that file.
- **Boss order:** the order of `BOSSES` decides which boss guards floors 5, 10, 15, 20 and 25.
- **Floors:** `FLOORS_PER_AREA` (floors in each area, boss included) and `COMPULSORY_FIGHTS` (fights just before each boss). Keep `MAX_FLOOR` equal to `BOSSES.size() * FLOORS_PER_AREA` and `FLOOR_NOTES` one note per floor; `tests/smoke_shop.gd` checks both.
- **Potions:** `POTIONS` (price, strength). A new potion also needs a branch in `combat_screen.gd` → `_drink()`.
- **Passive items:** `ITEMS`. Each one's `"effects"` use the event effect keys, so a new item needs no code.
- **Critical hits:** `CRIT_MULT` and `ENEMY_CRIT` at the top of `combat_screen.gd`; the player's starting chance is `START_CRIT` in `game_state.gd`.
- **Story:** `INTRO_PAGES`, `FLOOR_NOTES`, `ENDING_PAGES`. Each intro page has its own animated scene in `scripts/ui/intro_screen.gd` → `_build_scene()`, so adding or removing an intro page also needs a scene added or removed there.
- **Boss facts:** `BOSS_FACTS`. Keep them factual, say "alleged" for anything not decided in court, and list your sources.
- **Starting spells:** `STARTING_SPELLS`.
- **Treasure rooms:** buffs in `TREASURES`. A new one also needs a branch in `treasure_screen.gd` → `_take()`.

Player numbers (damage, Ink, HP) are at the top of `scripts/ui/combat_screen.gd` and `scripts/game_state.gd`. Coins per floor are in `GameState.coins_for_floor()`.

## Playtest data

Every fight, map choice (`map`), shop purchase (`shop_buy`), shop exit with coins left (`shop_leave`), rest choice (`rest`), event choice (`event`), treasure choice (`treasure`) and boss fact screen adds a row to `slain_analytics.csv`:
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
| `assets/sprites/enemy_anims/` (the enemies' animation sheets) | AI-generated pixel art, December 2026. Tool: TODO (name the tool used) |
| `assets/sprites/enemies/`, `backgrounds/`, `ui/`, `icons/`, `items/`, `fx/`, `title/` | AI-generated pixel art, December 2026. Tool: TODO (name the tool used) |
| `assets/sprites/bosses/` | Pixel-art versions of the AI companies' logos, converted for the game (shrunk to one pixel per bead; Grok recoloured; DeepSeek's background removed; the llama filled in) from the originals in `bosses/source/`: the ChatGPT logo from zonalogo.com, the others as bead patterns made with makebead.com. The logos are trademarks of their owners and are used here for commentary in a non-commercial coursework project. |
