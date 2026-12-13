# Hand-off: menus (settings, pause, save / load)

Author: menus agent, 13.12.2026 (01:00–01:40 UTC). Godot 4.7.2, worked in `/tmp/menus/proj`.

## What was built

| Piece | Files | What it does |
|---|---|---|
| Settings helper | `core/settings/game_settings.gd` (`class_name GameSettings`) | Loads / saves `user://settings.cfg` (separate from saves), cleans every value to its type and range, applies settings (quality preset, own 3D scale and fps cap on top, sun shadows, V-Sync, window mode, bus volumes, difficulty, re-bound keys). `GameSettings.boot(tree)` = one call at start-up: `GraphicsLevel.sync_at_startup()` + load + apply. Never writes `[graphics] level` (GraphicsLevel's key); every save re-reads the file first, so that key and unknown keys survive. |
| Settings screen | `ui/menus/settings_menu.tscn` + `.gd` (`class_name SettingsMenu`) | 6 tabs: גרפיקה, שמע, כתוביות ונגישות, שליטה, משחק, קול הקשר. Changes apply at once and are saved. Standalone (own scene, Back → main menu) or over the game (`over_game = true`, from the pause menu). |
| Pause menu | `ui/menus/pause_menu.tscn` + `.gd` (`class_name PauseMenu`, CanvasLayer 50, `PROCESS_MODE_ALWAYS`) | המשך / שמירה (only when `SaveSystem.can_manual_save()` and the scene allows) / טעינה / הגדרות / יציאה לתפריט (asks first). Opening pauses the tree and shows the mouse; closing restores both. Takes a 320×180 picture of the game for the save slot before it shows. |
| Save / load screen | `ui/menus/save_load_screen.tscn` + `.gd` (`class_name SaveLoadScreen`) | LOAD: autosave + slots 1–3; SAVE: slots 1–3. Row: picture (`slot_N.png`), name, date and clock of the save, rank, game day and clock (or play time if the save has it), district; "ריק" / "השמירה פגומה ואי אפשר לטעון אותה". Overwrite asks first; loading over a running game asks first (`confirm_load`). |
| Shared look | `ui/menus/settings_kit.gd` (`class_name SettingsKit`) | Main-menu background (navy shader + siren bars) or a dim overlay over the game, framed panel, header, buttons, notes, slider / option-button / tab styles. |
| Strings | `localization/parts/menus.csv` | 158 keys (`MENUS_*`). Also uses keys already in `strings.csv`: `COMMON_*`, `INPUT_*`, `RANK_NAME_*`, `DISTRICT_*`, `GRAPHICS_LEVEL_*`. |
| Tests | `tests/unit/test_menus_settings.gd` (6), `test_menus_pause.gd` (3), `test_menus_saves.gd` (4) | 13 tests. |
| Screenshots | `docs/screenshots/menus_settings.png`, `menus_pause.png`, `menus_saves.png` (+ `menus_settings_audio.png`, `menus_settings_subtitles.png`, `menus_settings_controls.png`, `menus_settings_voice.png`, `menus_saves_overwrite.png`) | xvfb, llvmpipe. |

## settings.cfg (sections and keys this class manages)

| Section | Key | Default | Values / used by |
|---|---|---|---|
| graphics | `level` | – | **GraphicsLevel's** (0 רגילה / 1 גבוהה); the screen calls `GraphicsLevel.apply_choice()` |
| graphics | `quality` | -1 | -1 = automatic, else `Constants.QUALITY_LOW/MEDIUM/HIGH`; applied with `GameState.apply_quality_level()` |
| graphics | `auto_level` | – | **not written by anyone yet**: the level the hardware check recommends; `quality = -1` uses it, else `QUALITY_DEFAULT` |
| graphics | `render_scale` | 0.8 | 0.5–1.0 (screen offers 60 / 80 / 100 %); `GameState.set_render_scale()` after the preset |
| graphics | `shadows` | true | sun shadow on every `DirectionalLight3D` in the tree at apply time |
| graphics | `fps_cap` | 30 | 30 / 60 → `Engine.max_fps` |
| graphics | `vsync`, `fullscreen` | true, false | DisplayServer (skipped headless) |
| audio | `master`, `music`, `sfx`, `radio`, `voice`, `ambience` | 1, 0.8, 1, 1, 1, 0.8 | 0..1 → `AudioDirector.set_bus_volume_linear`; `sfx` also drives Vehicles, Sirens, Monitors, UI; `radio` also Phone |
| audio | `speech_speed` | 1 | 0 slow / 1 normal / 2 fast → `get_speech_speed_factor()` (0.85 / 1 / 1.15) for the VoiceBank |
| subtitles | `size`, `background` | 1, 1 | `get_subtitle_font_size()` (22/28/36/46 px), `get_subtitle_background_alpha()` (0 / 0.55 / 0.92) |
| subtitles | `reduced_flashing`, `camera_shake` | false, 0 | light bars / lightning; `get_camera_shake_factor()` (1 / 0.4 / 0) |
| controls | `mouse_sensitivity`, `invert_y` | 10, false | 1..20 → `get_mouse_sensitivity_factor()` (1.0 at 10) |
| controls | `bindings` | {} | action name → physical keycode (keyboard re-binding) |
| game | `difficulty`, `easy_full_pause` | 1, true | 0 קל / 1 רגיל / 2 קשה; `is_radio_full_pause()` = easy and on |

Read anywhere with `GameSettings.get_current().get_int("game", "difficulty")` etc.; listen to
`GameSettings.get_current().changed(section, key, value)`.

## For the lead to merge / hook

1. `python3 tools/merge_strings.py` for `localization/parts/menus.csv` (158 keys, no conflicts in my copy).
2. **Boot hook (once):** in `GameState._ready()`, after it applies `QUALITY_DEFAULT`:
   `GameSettings.boot.call_deferred(get_tree())` – runs `GraphicsLevel.sync_at_startup()` (repairs the override
   file, `GameSettings.boot_graphics_state.fallen_back` feeds the "fell back" note) and applies the saved settings.
   Verified with a throw-away script: `BOOT {requested 0, running 0, gl_compatibility, fallen_back false}`, quality 1,
   scale 0.8, fps 30; a second call returns the same state and does nothing.
3. Optional `var difficulty: int = 1` in GameState: `GameSettings.apply_game()` sets it when the property exists.
4. Proposed constants (scene paths are local consts now): `SETTINGS_SCENE_PATH = "res://ui/menus/settings_menu.tscn"`,
   `PAUSE_MENU_SCENE_PATH = "res://ui/menus/pause_menu.tscn"`, `SAVE_LOAD_SCENE_PATH = "res://ui/menus/save_load_screen.tscn"`.
5. No new autoloads, input actions or project settings.

### How the slice / station puts the pause menu in (owner of `world/slice/slice_main.gd`)

```gdscript
const PAUSE_MENU_SCENE: String = "res://ui/menus/pause_menu.tscn"
var pause_menu: PauseMenu

# in _build_ui():
pause_menu = (load(PAUSE_MENU_SCENE) as PackedScene).instantiate() as PauseMenu
pause_menu.handle_pause_action = false          # the slice decides when Esc opens it (mouse capture rule)
add_child(pause_menu)
pause_menu.quit_to_menu_requested.connect(leave_to_menu)   # abandons a running mission, quiets the radio

# in _input(): replace `leave_to_menu()` with
pause_menu.open()
# and ignore Esc while pause_menu.is_open() (the menu closes itself on Esc / B / המשך).
```

- Saving: the button follows `SaveSystem.can_manual_save()` (no mission running). Extra blocks from the scene
  (a cuffed suspect not delivered yet, a chase): `pause_menu.save_allowed_by_scene = false` then
  `pause_menu.refresh_save_state()`.
- Loading from the pause menu: after `SaveSystem.load_from_slot()` succeeds the menu closes (tree running) and,
  when nothing is connected to `save_loaded(slot)`, calls `get_tree().reload_current_scene()` – the same path as
  "המשך" in the main menu (load, then open the slice). Connect `save_loaded` to do something else.
- Quitting: the tree is un-paused before `quit_to_menu_requested`; with nothing connected the menu goes to
  `res://ui/menus/main_menu.tscn` itself.
- The mouse mode in force when the menu opened comes back when it closes.
- Checked end-to-end in the real slice (throw-away script): open → paused, save to slot 1 from the menu, load
  slot 1 (asks first) → slice reloaded and running, quit (asks first) → MainMenu, tree running; no errors.

### Main menu (owner of `ui/menus/main_menu.gd`)

- "הגדרות": `get_tree().change_scene_to_file("res://ui/menus/settings_menu.tscn")` – its Back returns to the main menu.
- "טעינה": instance `save_load_screen.tscn` with `mode = SaveLoadScreen.Mode.LOAD`, add it over the menu, connect
  `closed` → free it, `slot_loaded` → `change_scene_to_file(SLICE_SCENE_PATH)` (the save is already loaded).

## How to run / see

```bash
godot --headless --path . -s res://tests/run_tests.gd -- test_menus      # 13 tests
godot --path . res://ui/menus/settings_menu.tscn                         # settings alone
```

## Verified (in `/tmp/menus/proj`, a copy of the repo at 00:55 UTC + `menus.csv` merged)

| Check | Result |
|---|---|
| `godot --headless --path . --import` | no errors, no warnings |
| `... -s res://tests/run_tests.gd` (all) | **237 passed, 0 failed** (224 + 13 menus), no ERROR lines from menus files |
| `... -- test_menus` | 13 passed: round trip of every group through settings.cfg with GraphicsLevel's `level` kept; clamping and defaults; graphics choice writes the override (forward_plus, back to gl_compatibility) through `GraphicsLevel.apply_choice`; apply sets music / effects buses, quality, own scale over the preset, fps cap; key re-binding replaces the keyboard event; screen builds 6 translated tabs and the key list (G / Y / רווח); pause open → tree paused + mouse visible, close / toggle back; save button follows SaveSystem and the scene flag; settings and load sub-screens open and close while paused; load screen lists autosave + 3 slots (saved / broken / empty, rank, date), buttons disabled for empty and broken; save screen: 3 slots, overwrite asks, empty saves at once; load through SaveSystem; date / play-time format |
| Strict copy (`untyped_declaration`, `inferred_declaration`, `unsafe_*`, `unused_*`, `shadowed_*`, `integer_division`, `narrowing_conversion` = error) | my 4 scripts and 3 test files load clean, 13 pass (other areas' scripts do not pass that setting – not mine) |
| Headless `--quit-after 90` of settings and save/load scenes | no output besides the banner |
| Fresh copy of the repo at 01:13 UTC (my files copied back, all `parts/*.csv` merged: 158 keys added, no conflicts) | import clean; all tests **237 passed, 0 failed**; content_check 262 files, 0 findings, 0 warnings |
| `python3 tools/content_check.py` | 263 files, 0 findings, 0 warnings (one word in two strings was flagged by the checker and rephrased) |
| Screenshots (xvfb, looked at) | settings: RTL tabs, rows label-right / control-left, notes, Back + Defaults; audio: gold sliders with "80%" labels; controls: key list W / סטיק שמאלי; voice: status + install help; pause over the slice; load: 4 rows with picture, "13.12.2026" and "01:07" as separate labels, "שוטר בכיר · יום 4 · 12:02 · הרובע הדרומי", broken slot in orange, empty slot. No bidi problems (every number its own label, or after a colon). |

## Known limits / not done

- **Save summary** has no play time and no district (`SaveSystem._collect_summary`: rank, xp, day, minute_of_day,
  money, chapter). The row shows game day + clock, and the district falls back to הרובע הדרומי. Proposal for the
  systems owner: add `"play_time_s"` and `"district"` to the summary – the screen already shows them when present.
- Only the newer autosave is listed (SaveSystem slot 0 = newest valid of auto_a / auto_b; the older is its backup).
- **Consumers still to read the settings:** subtitle size / background (radio HUD), reduced flashing (light bars,
  lightning), camera shake, mouse sensitivity and invert Y (`PlayerController` multiplies
  `tuning.mouse_sensitivity` by `get_mouse_sensitivity_factor()`), speech speed (VoiceBank), difficulty (systems),
  radio-wheel full pause on easy (`is_radio_full_pause()`). Stored, saved and exposed; not wired into those systems.
- Shadows: applied to the `DirectionalLight3D` nodes present when settings apply; a world built later should call
  `GameSettings.get_current().apply_shadows(get_tree())` after it adds its sun (or read the key), and a world rig
  that sets `shadow_enabled` on `quality_level_changed` must respect the key.
- `auto_level` is not written yet: the benchmark / first-run check should write its recommendation to
  `[graphics] auto_level` in `user://settings.cfg` (keep other keys: load → set → save).
- Re-binding: keyboard only (pad layout fixed, shown read-only); a clash is warned about, not swapped; "ברירת מחדל"
  keeps re-bound keys (they have their own reset button, which rebuilds the default Input Map).
- V-Sync / fullscreen were not toggled under xvfb (code path only); the window mode change is for the family PC.
- Buttons use the theme's Button boxes; the pause menu's enabled and disabled buttons look alike in this theme
  except the text (UIManager's disabled style is close to normal) – a theme tweak, not mine.
