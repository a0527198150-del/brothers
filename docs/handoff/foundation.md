# Hand-off: foundation (stage 0)

Author: foundation agent, 2026-12-12. Godot 4.7.2 stable, Compatibility renderer.
The foundation created the shared files (`project.godot`, `autoload/*`, `core/constants.gd`,
`localization/strings.csv`). From now on they belong to the lead: other agents ask for changes in their own
hand-off note and put new strings in `localization/parts/<area>.csv` (see "Localization" below).

## What was built

| Area | Files |
|---|---|
| Project | `project.godot`, `export_presets.cfg`, `icon.svg`, `.gitignore`, `CLAUDE.md`, `CREDITS.md`, `docs/STATUS.md` |
| Folders | the CLAUDE.md §5 skeleton (`.gitkeep` in empty folders); `docs/.gdignore` and `localization/parts/.gdignore` keep those folders out of the import and the export |
| Autoloads | `autoload/game_state.gd`, `time_weather.gd`, `audio_director.gd`, `ui_manager.gd` (working); `mission_manager.gd`, `crime_system.gd`, `economy_system.gd`, `rank_system.gd`, `radio_system.gd`, `save_system.gd`, `camera_system.gd` (typed stubs with signals) |
| Core | `core/constants.gd` (`class_name Constants`), `core/input_bindings.gd` (`class_name InputBindings`) |
| Text | `localization/strings.csv` (141 keys, `keys,he`), `localization/parts/` (empty), `tools/merge_strings.py` |
| Content check | `tools/content_check.py` |
| Menu | `ui/menus/stage0_menu.tscn` + `.gd` (main scene; placeholder for the menu agent) |
| Tests | `tests/run_tests.gd` (runner), `tests/test_case.gd` (`class_name TestCase`), `tests/unit/test_*.gd` (7 files, 36 tests), `tests/smoke/hebrew_text_test.tscn` + `.gd` |
| Screenshot | `docs/screenshots/foundation_hebrew.png` |

## How to run and see it

```bash
cd /home/user/brothers-game
godot --headless --path . --import                       # first time and after new assets / strings
godot --headless --path . -s res://tests/run_tests.gd    # all unit tests (exit code 0 / 1)
godot --headless --path . -s res://tests/run_tests.gd -- time_weather   # only names containing this
godot --headless --path . --quit-after 120               # main menu, 120 frames
python3 tools/content_check.py                           # content rules (exit 1 on findings)
python3 tools/content_check.py --self-test               # the checker's own matcher tests
python3 tools/merge_strings.py --check                   # parts/*.csv already merged?
# real rendering + screenshot (about 5 fps on this machine):
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy \
    res://tests/smoke/hebrew_text_test.tscn -- --capture [--out=/tmp/<you>/shot.png]
# exports
godot --headless --path . --export-release "Windows Desktop" /tmp/<you>/win/TrumdorPolice.exe
godot --headless --path . --export-release "Web" /tmp/<you>/web/index.html
```

Use `--audio-driver Dummy` under xvfb, or ALSA prints errors (no sound card). The V-Sync warning under
xvfb ("Could not set V-Sync mode") is the virtual display, not the project.

## What was verified (commands and results)

| Check | Result |
|---|---|
| `godot --headless --path . --import` | exit 0, no errors, no warnings |
| `godot --headless --path . -s res://tests/run_tests.gd` | 36 passed, 0 failed. One expected warning: `AudioDirector: WAV not found: user://test_tmp/missing.wav` (a negative test) |
| Runner self-check (temporary failing tests, removed) | sync and awaited failures reported, exit code 1 |
| Strict GDScript check: a copy of the project with every `debug/gdscript/warnings/*` (unsafe_* and inferred_declaration included) set to error, then import + all tests | clean |
| `godot --headless --path . --quit-after 120` (main menu) | exit 0, no output besides the banner |
| Hebrew screenshot under xvfb (`docs/screenshots/foundation_hebrew.png`) | right-to-left lines; "רחוב 4 – בדיקה 123" with digits in order; Latin, digits, en dash, gershayim, `?`, `.`, `,` and brackets inside Hebrew are correct (BiDi brackets mirrored); title in Rubik, body in Heebo; button rows start on the right; no missing glyphs |
| Main menu screenshot under xvfb (not committed) | Rubik title with outline, subtitle, three buttons, focus ring on the first, version line |
| Windows export | `TrumdorPolice.exe` 114,265,976 bytes (109.0 MiB), PCK embedded, version info with the Hebrew product name, "Using text server data from export templates", no errors |
| Web export | 44,923,267 bytes in all: `index.wasm` 39,514,754, `index.pck` 5,051,244, `index.js` 279,815, `index.html` 5,459 (+ icons, worklets); no errors |
| Exported PCK run headless (`--main-pack`) | menu runs; `tr("GAME_TITLE")` is Hebrew; locale `he`; `res://tests` not exported; 11 buses; actions present |
| `python3 tools/content_check.py` | 34 files, 0 findings, 0 warnings |
| `python3 tools/content_check.py --self-test` | 74 cases pass |
| `python3 tools/merge_strings.py` | tested on copies: adds new keys in order, ignores identical duplicates, fails on a conflicting duplicate, a bad key or a different header; `--check` / `--dry-run` work |

## Project settings that matter

- Main scene `res://ui/menus/stage0_menu.tscn`. Window 1280×720, resizable, stretch `canvas_items` / `expand`.
- Renderer `gl_compatibility` for desktop, mobile and web. Physics engine Jolt.
- `internationalization/locale/translations = ["res://localization/strings.he.translation"]`, fallback `he`,
  `include_text_server_data = true`, `rendering/root_node_layout_direction = 2` (RTL for every Control).
  GameState also calls `TranslationServer.set_locale("he")` at startup.
- `rendering/occlusion_culling/use_occlusion_culling = true` (the stage-0 "Occlusion" toggle then only needs
  OccluderInstance3D nodes), `scaling_3d/mode = 0` (bilinear; GameState sets the scale),
  `lights_and_shadows/directional_shadow/size = 2048`.
- `user://` is `.../TrumdorPolice/` (custom user dir). Boot splash: dark navy, no image.
- `debug/gdscript/warnings/untyped_declaration = 1` (warn).

### Physics layers (`Constants.PHYSICS_LAYER_*`)

| Layer | Name | Constant (bit value) |
|---|---|---|
| 1 | world | `PHYSICS_LAYER_WORLD` = 1 |
| 2 | vehicles | `PHYSICS_LAYER_VEHICLES` = 2 |
| 3 | characters | `PHYSICS_LAYER_CHARACTERS` = 4 |
| 4 | triggers | `PHYSICS_LAYER_TRIGGERS` = 8 |
| 5 | camera_bubble | `PHYSICS_LAYER_CAMERA_BUBBLE` = 16 |

### 3D render layers (added by the foundation, `Constants.RENDER_LAYER_*`)

| Layer | Name | Use |
|---|---|---|
| 1 | world | everything normal |
| 2 | hlod | far city blocks (player camera only) |
| 3 | camera_bubble | extras that only security cameras draw |
| 4 | small_details | small props (player camera only) |

`Constants.PLAYER_CAMERA_CULL_MASK` = world + hlod + small_details; `Constants.SECURITY_CAMERA_CULL_MASK` = world + camera_bubble.

### Global shader parameters (`project.godot [shader_globals]`, all `float`, default 0.0)

| Name | Meaning | Written by |
|---|---|---|
| `wetness` | road wetness 0..1 (rises in ~20 s of rain, dries in ~240 s) | TimeWeather |
| `night_factor` | 0 = day, 1 = night, smooth over dawn and dusk | TimeWeather |
| `rain_intensity` | rain amount 0..1 (fades in 4 s) | TimeWeather |
| `wind_strength` | 0..1, reserved (stays 0 in stage 0) | TimeWeather |

Use them in a shader with `global uniform float wetness;`. TimeWeather pushes changed values every 0.1 s.
Headless runs use a dummy renderer: the parameters exist but read back as null.

## Autoloads (exact names, order as in project.godot)

| Name | Script | State |
|---|---|---|
| `GameState` | `res://autoload/game_state.gd` | working: Input Map, input device, quality level, render scale, story flags |
| `MissionManager` | `res://autoload/mission_manager.gd` | stub |
| `CrimeSystem` | `res://autoload/crime_system.gd` | stub |
| `EconomySystem` | `res://autoload/economy_system.gd` | stub |
| `RankSystem` | `res://autoload/rank_system.gd` | stub |
| `RadioSystem` | `res://autoload/radio_system.gd` | stub |
| `TimeWeather` | `res://autoload/time_weather.gd` | working |
| `SaveSystem` | `res://autoload/save_system.gd` | stub |
| `AudioDirector` | `res://autoload/audio_director.gd` | working |
| `UIManager` | `res://autoload/ui_manager.gd` | working |
| `CameraSystem` | `res://autoload/camera_system.gd` | stub |

No `class_name` on autoloads. They hold data and ids only, never world nodes. In a `-s` SceneTree script the
autoloads exist but run `_ready()` only after the first frame: wait one `process_frame` before using them.

### Stub signals and data

- MissionManager: `mission_started(mission_id: StringName)`, `step_completed(mission_id: StringName, step_index: int)`, `mission_completed(mission_id: StringName)`, `mission_failed(mission_id: StringName, reason_key: String)`; vars `active_mission_id`, `step_index`, `completed_missions`; `has_active_mission() -> bool`.
- CrimeSystem: `crime_changed(district: int, value: float)`, `trust_changed(district: int, value: float)`, `district_cleaned(district: int)`; vars `crime`, `trust` (`Array[float]`), `boss_free` (`Array[bool]`), each `Constants.DISTRICT_COUNT` long.
- EconomySystem: `funds_changed(station_funds: int, personal_funds: int)`, `purchase_made(item_id: StringName, cost: int)`; vars `station_funds`, `personal_funds`.
- RankSystem: `xp_gained(amount: int, total: int)`, `rank_up(new_rank: int)`, `unlock_granted(unlock_id: StringName)`; vars `xp`, `rank` (starts at `FIRST_RANK` = 1), `unlocks`; `is_unlocked(unlock_id) -> bool`.
- RadioSystem: `radio_message(speaker_id: StringName, text_key: String)`, `unit_status_changed(unit_id: StringName, status: StringName)`, `request_opened(request_id: int)`, `request_answered(request_id: int, accepted: bool)`, `mark_placed(mark_index: int, world_position: Vector3)`; `MARK_SLOTS` = 3; vars `units`, `message_queue`, `marks`.
- SaveSystem: `saved(slot: int)`, `loaded(slot: int)`; `AUTOSAVE_SLOT` = 0; var `slot`.
- CameraSystem: `camera_alert(camera_id: StringName, event_id: StringName)`, `camera_broken(camera_id: StringName)`, `plate_spotted(camera_id: StringName, plate: String)`, `live_camera_changed(camera_id: StringName)`; vars `installed`, `broken`, `live_camera`, `event_log`.

The stub signals are wrapped in `@warning_ignore_start("unused_signal")` / `@warning_ignore_restore`, because
the logic that emits them comes later.

## Input (GameState builds the Input Map from `core/input_bindings.gd`)

- Built at startup by `GameState.build_input_map()`; an action that already exists (for example one set in
  `project.godot`) is left alone. Keys are **physical** keycodes (same keys with a Hebrew layout). Every event
  has `device = Constants.INPUT_ALL_DEVICES` (-1, all devices; GDScript has no `InputMap.ALL_DEVICES`).
- Dead zones: 0.2 for actions with a stick or trigger, 0.5 for buttons.
- Shared keys are on purpose (F = takedown/cuff on foot and siren in the car, and so on): only the controller of
  the active mode reads its own actions. Context column: `foot`, `look`, `vehicle`, `wall` (monitor wall).
- Mouse-wheel actions (`weapon_next`, `weapon_prev`, `wall_zoom_in`, `wall_zoom_out`) arrive only as events:
  read them in `_unhandled_input`, not with `Input.is_action_pressed`.
- `GameState.last_input_device` is `"kb"` or `"pad"`; `input_device_changed(device)` fires on a switch.
  `GameState.get_action_prompt(action)` returns the label for the current device ("F", "B", "RT", or a
  Hebrew word such as the Space key from strings.csv). Use it with `tr("PROMPT_FORMAT")`
  (`"{key} – {action}"`) and the `ACTION_*` keys.
- `InputBindings.PLAN_ACTIONS` = the 67 actions of CLAUDE.md §8.3; `InputBindings.EXTRA_ACTIONS` = 6 more
  added by the foundation: `look_left`, `look_right`, `look_up`, `look_down` (right stick) and
  `weapon_next`, `weapon_prev` (mouse wheel / D-pad). 73 actions in all:

| Action | Context | Keyboard / mouse | Xbox pad |
|---|---|---|---|
| `move_forward` | foot | W | Left stick up |
| `move_back` | foot | S | Left stick down |
| `move_left` | foot | A | Left stick left |
| `move_right` | foot | D | Left stick right |
| `sprint` | foot | Shift | L3 |
| `jump` | foot | Space | A |
| `crouch` | foot | Ctrl | R3 |
| `cover` | foot | C | RB |
| `aim` | foot | RMB | LT |
| `fire` | foot | LMB | RT |
| `reload` | foot | R | X |
| `weapon_1` | foot | 1 | – |
| `weapon_2` | foot | 2 | – |
| `weapon_3` | foot | 3 | – |
| `weapon_4` | foot | 4 | – |
| `weapon_next` | foot | Wheel down | D-pad right |
| `weapon_prev` | foot | Wheel up | – |
| `gear_wheel` | foot | MMB | D-pad right |
| `interact` | foot | E | X |
| `takedown_cuff` | foot | F | B |
| `shout` | foot | G | Y |
| `radio_wheel` | foot | Q | LB |
| `mark` | foot | T | D-pad up |
| `radio_yes` | foot | Y | A |
| `radio_no` | foot | N | B |
| `radio_log` | foot | J | View |
| `tablet` | foot | Tab | View |
| `map` | foot | M | – |
| `evidence_camera` | foot | Z | D-pad down |
| `forensic` | foot | X | – |
| `binoculars` | foot | B | – |
| `flashlight` | foot | L | D-pad left |
| `shoulder_swap` | foot | V | R3 |
| `show_hud` | foot | Alt | – |
| `free_text` | foot | Enter, Kp Enter | – |
| `pause` | foot | Escape | Menu |
| `photo_mode` | foot | F10 | – |
| `look_left` | look | – | Right stick left |
| `look_right` | look | – | Right stick right |
| `look_up` | look | – | Right stick up |
| `look_down` | look | – | Right stick down |
| `throttle` | vehicle | W | RT |
| `brake` | vehicle | S | LT |
| `steer_left` | vehicle | A | Left stick left |
| `steer_right` | vehicle | D | Left stick right |
| `handbrake` | vehicle | Space | A |
| `siren_toggle` | vehicle | F | B |
| `siren_tone` | vehicle | R | Y |
| `horn` | vehicle | H | L3 |
| `plate_check` | vehicle | Z | D-pad down |
| `vehicle_camera` | vehicle | C | RB |
| `look_back` | vehicle | MMB | R3 |
| `exit_vehicle` | vehicle | E | X |
| `wall_select_1` | wall | 1 | – |
| `wall_select_2` | wall | 2 | – |
| `wall_select_3` | wall | 3 | – |
| `wall_select_4` | wall | 4 | – |
| `wall_select_5` | wall | 5 | – |
| `wall_select_6` | wall | 6 | – |
| `wall_select_7` | wall | 7 | – |
| `wall_select_8` | wall | 8 | – |
| `wall_select_9` | wall | 9 | – |
| `wall_page_prev` | wall | A | LT |
| `wall_page_next` | wall | D | RT |
| `wall_zoom_in` | wall | Wheel up | RT |
| `wall_zoom_out` | wall | Wheel down | LT |
| `wall_pause` | wall | Space | X |
| `wall_frame_prev` | wall | Left | D-pad left |
| `wall_frame_next` | wall | Right | D-pad right |
| `wall_rewind` | wall | R | RB |
| `wall_forward` | wall | F | Y |
| `wall_save_clip` | wall | Z | D-pad down |
| `wall_stand` | wall | Escape | B |

## Audio (AudioDirector)

Buses, created at startup if missing (all send to Master), exact names = `Constants.AUDIO_BUS_NAMES`:

| Bus | Constant | Effects added by AudioDirector |
|---|---|---|
| `Master` | `BUS_MASTER` | HardLimiter, ceiling -0.5 dB |
| `Music` | `BUS_MUSIC` | – (ducked -8 dB while speech plays: attack 0.15 s, release 0.8 s, hold 0.35 s) |
| `SFX` | `BUS_SFX` | – |
| `Vehicles` | `BUS_VEHICLES` | – |
| `Sirens` | `BUS_SIRENS` | – |
| `Ambience` | `BUS_AMBIENCE` | – |
| `Radio` | `BUS_RADIO` | HighPass 300 Hz, LowPass 3000 Hz (12 dB), Distortion overdrive (drive 0.25, post gain -2 dB), Compressor (threshold -18 dB, ratio 4, gain 3 dB) |
| `Phone` | `BUS_PHONE` | HighPass 450 Hz, LowPass 2600 Hz, Compressor |
| `Voice` | `BUS_VOICE` | – |
| `Monitors` | `BUS_MONITORS` | – |
| `UI` | `BUS_UI` | – |

- Effects are added only to a bus that has no effects yet, so a `default_bus_layout.tres` made later wins.
- Ducking: Music goes down while the radio player plays or any of Radio / Phone / Voice peaks above -50 dB.
- Settings volume groups (`Constants.VOLUME_GROUP_BUSES`): `master`, `music`, `effects` (SFX, Vehicles,
  Monitors, UI), `sirens`, `radio_voice` (Radio, Phone, Voice), `ambience`. Volume 0 mutes the bus.
- Radio lines: `AudioDirector.play_radio_wav(path)` loads a WAV **from disk at runtime**
  (`AudioStreamWAV.load_from_file`, verified with `user://` and absolute paths) and queues it on the Radio bus.
  If `res://audio/radio/radio_open.wav` and `res://audio/radio/radio_close.wav` exist (imported resources,
  for the audio agent), every line is wrapped in click ... kshhh automatically.
- VoiceBank hook (the voice / menu agent writes it, not the foundation): at startup AudioDirector instances
  `Constants.VOICE_BANK_SCRIPT_PATH` = `res://tools/voice/voice_bank.gd` as child node `VoiceBank` if that
  file exists (it must extend Node), or call `AudioDirector.attach_voice_bank(node)`. Contract:
  - `func get_wav_path(line_id: StringName) -> String` – path of the WAV for a line, `""` if none yet;
  - optional `signal progress_changed(done: int, total: int)` – re-emitted as `AudioDirector.voice_progress`;
  - optional `signal status_changed(status: StringName)` – re-emitted as `voice_status_changed`.
  Status values used so far: `&"unknown"`, `&"no_bank"` (no VoiceBank script), `&"preparing"`, `&"ready"`,
  `&"no_hebrew_voice"`, `&"failed"`, `&"not_windows"`. Then `AudioDirector.play_voice_line(line_id)` plays it.
  Stage-0 test line: id `Constants.VOICE_TEST_LINE_ID` (`&"stage0_dispatch_test"`), text key
  `VOICE_LINE_DISPATCH_TEST` ("כאן שלום מהמוקד. ניידת אחת, קיבלת?"), WAV folder `Constants.VOICE_DIR`
  (`user://voice`), sample rate `Constants.VOICE_SAMPLE_RATE_HZ` (16000).

### AudioDirector API (exact)

- `signal radio_playback_started(path: String)`
- `signal radio_playback_finished(path: String)`
- `signal voice_progress(done: int, total: int)`
- `signal voice_status_changed(status: StringName)`
- `signal voice_bank_attached`
- `signal volume_changed(group: StringName, linear: float)` – Volume of one settings group changed (0..1 linear).
- `func ensure_buses() -> int` – Creates every bus of Constants.AUDIO_BUS_NAMES that does not exist yet (with its effects). Returns the number of buses created.
- `func play_radio_wav(path: String, pitch_scale: float = 1.0) -> bool` – Plays a WAV file from disk (user://, res:// raw file or absolute path) on the Radio bus. Queued after any line already playing. Returns false if the file is missing or not a valid WAV.
- `func play_radio_stream(stream: AudioStream, pitch_scale: float = 1.0) -> void` – Plays an already loaded stream on the Radio bus (no click/kshhh), queued like play_radio_wav.
- `func play_wav_on_bus(path: String, bus: StringName, pitch_scale: float = 1.0) -> bool` – Plays a WAV file from disk on another bus (Phone, Voice, Monitors...). Not queued: replaces what that bus player was playing. Returns false if the file is missing or not a valid WAV.
- `func play_voice_line(line_id: StringName, bus: StringName = Constants.BUS_RADIO, pitch_scale: float = 1.0) -> bool` – Plays a voice line from the VoiceBank (subtitles are the caller's job). Returns false when there is no VoiceBank or no WAV for this line yet – then show the subtitle with radio sounds only.
- `func stop_radio() -> void` – Stops the radio line that is playing and clears the queue.
- `func is_radio_busy() -> bool` – True while a radio line (or its click/kshhh) is playing or queued.
- `func load_wav(path: String) -> AudioStreamWAV` – Loads a WAV from disk at runtime. Returns null (with a warning) if it is missing or invalid.
- `func set_bus_volume_linear(bus: StringName, linear: float) -> void` – Sets the volume (0..1 linear) of one bus as chosen in the settings. Music keeps its ducking on top.
- `func get_bus_volume_linear(bus: StringName) -> float` – Returns the settings volume (0..1 linear) of one bus.
- `func set_volume_group(group: StringName, linear: float) -> void` – Sets a settings volume group (see Constants.VOLUME_GROUP_BUSES: master, music, effects, sirens, radio_voice, ambience) to [param linear] 0..1.
- `func attach_voice_bank(bank: Node) -> void` – Attaches a VoiceBank node (adds it as child "VoiceBank" if it has no parent) and connects its signals.
- `func set_voice_status(status: StringName) -> void` – Sets voice_status and emits voice_status_changed (also used by the VoiceBank through its signal).

## Time and weather (TimeWeather)

- `hour` is a float 0..24, `day` starts at 1. One game hour = `Constants.REAL_SECONDS_PER_GAME_HOUR`
  (120 real seconds; a day is 48 real minutes). `time_scale` (default 1.0) speeds the clock up;
  `set_clock_paused(true)` freezes it. Start: day 1, 12:00.
- Stage-0 toggle: `set_night(true)` jumps to 22:00, `set_night(false)` to 12:00 (`toggle_night()` flips).
- `set_rain(on)` / `set_fog(on)`: `rain_intensity` and `fog_amount` ease 0..1 (4 s / 3 s), `wetness` rises
  over 20 s of rain and dries over 240 s. `immediate = true` jumps the rain or fog amount at once;
  `set_wetness_immediate(v)` sets the road wetness at once (for the benchmark).
- Never touches world nodes: the world reads `night_factor`, `get_sun_elevation_degrees()`, `fog_amount` and
  the signals, and moves its own sun, lights and fog.

### TimeWeather API (exact)

- `signal hour_changed(hour: int)`
- `signal time_changed(hour: float)` – Emitted once per game minute while the clock runs, and after every jump (set_hour / set_night).
- `signal day_changed(day: int)`
- `signal night_started`
- `signal day_started`
- `signal weather_changed(rain_enabled: bool, fog_enabled: bool)`
- `signal clock_paused_changed(paused: bool)`
- `func advance_time(real_seconds: float) -> void` – Moves the clock forward by [param real_seconds] of real time (120 real seconds = one game hour).
- `func set_hour(new_hour: float) -> void` – Jumps the clock to [param new_hour] (wrapped into 0..24). Emits time_changed and hour_changed.
- `func set_night(enabled: bool) -> void` – Stage-0 toggle: night jumps to 22:00, day to 12:00 (Constants.NIGHT_TOGGLE_HOUR / DAY_TOGGLE_HOUR).
- `func toggle_night() -> bool` – Flips between day and night and returns true if it is night now.
- `func set_clock_paused(paused: bool) -> void` – Freezes or resumes the game clock.
- `func set_rain(enabled: bool, immediate: bool = false) -> void` – Turns rain on or off. With [param immediate] the rain amount (not the road wetness) jumps at once.
- `func set_fog(enabled: bool, immediate: bool = false) -> void` – Turns fog on or off. With [param immediate] fog_amount jumps at once.
- `func set_wetness_immediate(value: float) -> void` – Sets road wetness directly (0..1), e.g. for a benchmark that starts on a wet road.
- `func update_weather(delta: float) -> void` – Eases rain_intensity, fog_amount and wetness toward their targets. Called every frame by _process.
- `func push_shader_globals(force: bool) -> void` – Sends the shader globals to the RenderingServer. Without [param force] only values that changed.
- `static func compute_night_factor(at_hour: float) -> float` – 0.0 = full day, 1.0 = full night for any [param at_hour], smooth over dawn and dusk.
- `func get_daylight() -> float` – 1.0 = full daylight, 0.0 = night.
- `func get_sun_elevation_degrees() -> float` – Sun elevation in degrees: 0 at sunrise/sunset (middle of dawn/dusk), max at midday, negative at night.
- `func are_kids_outside() -> bool` – True while kids may be outside (between Constants.KIDS_FIRST_HOUR and KIDS_CURFEW_HOUR).
- `func get_minute_of_day() -> int` – Minutes since midnight (0..1439), as stored in saves.
- `func get_time_string() -> String` – Clock text "HH:MM" with Latin digits (for camera overlays and reports).
- `func get_weather_id() -> StringName` – &"clear", &"rain", &"fog" or &"rain_fog" (save files and reports).
- `func get_state() -> Dictionary` – Clock and weather state for SaveSystem.
- `func apply_state(state: Dictionary) -> void` – Restores what get_state() returned.

## GameState and quality levels

- `signal chapter_changed(chapter: int)`
- `signal flag_changed(flag: StringName, value: Variant)`
- `signal input_device_changed(device: String)` – Emitted when the player switches between keyboard/mouse ("kb") and gamepad ("pad").
- `signal quality_level_changed(level: int)`
- `signal render_scale_changed(render_scale_value: float)`
- `func build_input_map() -> int` – Adds every action of InputBindings.get_rows() that is not in the Input Map yet. Returns how many were added.
- `func get_action_prompt(action: StringName) -> String` – Short label of the key/button that triggers [param action] on the last used device, e.g. "F" or "B". Hebrew labels (Space, arrows, mouse buttons, d-pad) come from strings.csv. Empty if nothing is bound.
- `func set_chapter(new_chapter: int) -> void` – Sets the story chapter and emits chapter_changed.
- `func set_flag(flag: StringName, value: Variant) -> void` – Sets a story flag and emits flag_changed.
- `func get_flag(flag: StringName, default_value: Variant = null) -> Variant` – Returns a story flag, or [param default_value] if it was never set.
- `func apply_quality_level(level: int) -> void` – Applies a quality level (Constants.QUALITY_LOW/MEDIUM/HIGH): 3D scale, MSAA, fps cap and shadow atlas on the root viewport, then emits quality_level_changed so world nodes apply shadow/view distances and caps.
- `func set_render_scale(value: float) -> void` – Sets the 3D render scale of the root viewport (bilinear, 50%–100% in 5% steps). The UI stays full size.

- At startup GameState applies `Constants.QUALITY_DEFAULT` (medium): 3D scale 0.8, fps cap 30, MSAA off,
  shadow atlas 2048. `apply_quality_level(level)` sets the root viewport (scale, MSAA, fps cap, shadow atlas)
  and emits `quality_level_changed(level)`; world nodes apply shadow distance, view distance, caps and rain
  density from `Constants.get_quality_preset(level)` themselves. `set_render_scale(v)` is the 60% / 80%
  toggle (bilinear, 0.5..1.0 in 0.05 steps).
- FXAA is **not available** in the Compatibility renderer of 4.7.2 (the engine warns "Screen-space AA is only
  available when using the Forward+ or Mobile renderer"), so presets use MSAA only (high = MSAA 2x).

## UI (UIManager)

- Builds one `Theme` at startup, sets it on `get_tree().root.theme` and `ThemeDB.fallback_font`
  (so every Control, Label3D aside, uses Heebo with Hebrew + Latin glyphs).
- Fonts: `UIManager.get_font(kind)` with kinds `&"ui"` (Heebo 400), `&"ui_bold"` (Heebo 700),
  `&"ui_black"` (Heebo 900), `&"title"` (Rubik 700), `&"title_black"` (Rubik 900), `&"title_regular"`
  (Rubik 400). Each is a FontVariation: Hebrew subset first, then the Latin subset of the same family, then a
  backup family. The Hebrew subsets have no digits or punctuation – those come from the Latin fallback, so
  always use these fonts, never a bare `.woff2`.
- **Label3D and SubViewport sign textures do not read the Theme**: set `label.font = UIManager.get_font(&"ui_bold")`.
- Theme type variations: `TitleLabel` (Rubik 64, silver, black outline), `HeaderLabel` (Rubik 40),
  `SmallLabel` (18, dim), `BigButton` (Button, 32). Buttons, panels, check boxes are styled
  (colors and sizes are `Constants.UI_*`).
- Layout is right-to-left from the project setting: containers put their first child on the right, and
  anchors mirror too (checked: a Control anchored top-left is placed from the right edge). If a HUD piece
  must keep its physical side (for example the camera picture in one corner), set its
  `layout_direction` to `LAYOUT_DIRECTION_LTR`. Text with digits and Latin words renders correctly
  (see the screenshot).
- Screen stack: `push_screen(name)`, `pop_screen()`, `get_top_screen()`; signals `screen_opened`,
  `screen_closed`, `theme_ready`.


## Constants (`core/constants.gd`, `class_name Constants`) – complete list

Read the file for the comments (sources and which values are proposals). Shared numbers only; new ones go
through the lead.

**Version / locale**
```gdscript
GAME_VERSION: String = "0.1.0"
BUILD_STAGE: int = 0
GAME_LOCALE: String = "he"
```
**Scene paths (stage 0). The menu, world and tool agents may move these; keep the constant names.**
```gdscript
MAIN_MENU_SCENE_PATH: String = "res://ui/menus/stage0_menu.tscn"
STAGE0_STREET_SCENE_PATH: String = "res://world/test/stage0_street.tscn"
BENCHMARK_SCENE_PATH: String = "res://tools/benchmark/benchmark.tscn"
VOICE_TEST_SCENE_PATH: String = "res://tools/voice/voice_test.tscn"
HEBREW_TEST_SCENE_PATH: String = "res://tests/smoke/hebrew_text_test.tscn"
```
**Quality presets (CLAUDE.md §9). Index every QUALITY_* array with QUALITY_LOW/MEDIUM/HIGH.**
```gdscript
QUALITY_LOW: int = 0
QUALITY_MEDIUM: int = 1
QUALITY_HIGH: int = 2
QUALITY_LEVEL_COUNT: int = 3
QUALITY_DEFAULT: int = QUALITY_MEDIUM
QUALITY_IDS: Array[StringName] = [&"low", &"medium", &"high"]
QUALITY_NAME_KEYS: Array[String] = ["QUALITY_LOW", "QUALITY_MEDIUM", "QUALITY_HIGH"]
QUALITY_SCALE_3D: Array[float] = [0.6, 0.8, 1.0]
QUALITY_SHADOW_DISTANCE_M: Array[float] = [40.0, 60.0, 100.0]
QUALITY_SHADOW_ATLAS_SIZE: Array[int] = [2048, 2048, 4096]
QUALITY_VIEW_DISTANCE_M: Array[float] = [300.0, 500.0, 700.0]
QUALITY_SMALL_DETAIL_DISTANCE_M: Array[float] = [20.0, 40.0, 70.0]
QUALITY_FPS_CAP: Array[int] = [30, 30, 60]
QUALITY_MSAA_3D: Array[int] = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X]
QUALITY_PEDESTRIAN_CAP: Array[int] = [25, 40, 40]
QUALITY_TRAFFIC_CAP: Array[int] = [15, 25, 25]
QUALITY_OFFICER_FULL_SIM_CAP: Array[int] = [8, 12, 12]
QUALITY_DRAW_CALL_BUDGET: Array[int] = [500, 900, 1400]
QUALITY_TRIANGLE_BUDGET: Array[int] = [250000, 500000, 900000]
QUALITY_RAM_BUDGET_MB: Array[int] = [2560, 3072, 3072]
QUALITY_RAIN_DENSITY: Array[float] = [0.4, 0.7, 1.0]
RENDER_SCALE_MIN: float = 0.5
RENDER_SCALE_MAX: float = 1.0
RENDER_SCALE_STEP: float = 0.05
RENDER_SCALE_TOGGLE_STEPS: Array[float] = [0.6, 0.8]
```
**Streets, traffic, AI (CLAUDE.md §7.2, §9)**
```gdscript
TRAFFIC_RADIUS_M: float = 400.0
CRIMINAL_CARS_MAX_FRACTION: float = 0.5
TRAFFIC_PHYSICS_RADIUS_M: float = 60.0
AI_NEAR_RADIUS_M: float = 40.0
AI_MID_RADIUS_M: float = 120.0
AI_NEAR_TICK_S: float = 0.1
AI_MID_TICK_S: float = 0.5
MAX_NEAR_POINT_LIGHTS: int = 8
RAIN_BOX_SIZE_M: float = 30.0
DISTRICT_COUNT: int = 7
```
**Stage 0 test street (CLAUDE.md §8.1)**
```gdscript
STAGE0_STREET_LENGTH_M: float = 300.0
STAGE0_BUILDING_COUNT: int = 20
STAGE0_TRAFFIC_CAR_COUNT: int = 10
STAGE0_PEDESTRIAN_COUNT: int = 15
```
**Benchmark (CLAUDE.md §8.1, partG built-in benchmark section)**
```gdscript
BENCHMARK_RUN_SECONDS: float = 60.0
BENCHMARK_FIRST_RUN_SECONDS: float = 40.0
BENCHMARK_RUN_LEVELS: Array[int] = [QUALITY_LOW, QUALITY_MEDIUM, QUALITY_HIGH]
BENCHMARK_LOW_PERCENTILE: float = 0.01
BENCHMARK_WARMUP_SECONDS: float = 3.0
BENCHMARK_REPORT_PATH: String = "user://benchmark.txt"
AUTO_QUALITY_TARGET_FPS: float = 30.0
AUTO_QUALITY_TRY_HIGH_FPS: float = 50.0
```
**Time and weather (CLAUDE.md §7.2: one game day = 48 real minutes)**
```gdscript
DAY_LENGTH_REAL_MINUTES: float = 48.0
HOURS_PER_DAY: float = 24.0
MINUTES_PER_HOUR: float = 60.0
REAL_SECONDS_PER_GAME_HOUR: float = DAY_LENGTH_REAL_MINUTES * 60.0 / HOURS_PER_DAY
START_DAY: int = 1
START_HOUR: float = 12.0
DAY_TOGGLE_HOUR: float = 12.0
NIGHT_TOGGLE_HOUR: float = 22.0
DAWN_START_HOUR: float = 5.5
DAWN_END_HOUR: float = 7.0
DUSK_START_HOUR: float = 18.5
DUSK_END_HOUR: float = 20.0
KIDS_FIRST_HOUR: float = 7.0
KIDS_CURFEW_HOUR: float = 19.5
SUN_MAX_ELEVATION_DEG: float = 65.0
WETNESS_WET_SECONDS: float = 20.0
WETNESS_DRY_SECONDS: float = 240.0
RAIN_FADE_SECONDS: float = 4.0
FOG_FADE_SECONDS: float = 3.0
SHADER_GLOBALS_UPDATE_INTERVAL_S: float = 0.1
SHADER_GLOBAL_EPSILON: float = 0.001
```
**Security cameras (CLAUDE.md §7.11, §9)**
```gdscript
CAMERA_LIVE_SIZE: Vector2i = Vector2i(320, 180)
CAMERA_LIVE_FPS: float = 10.0
CAMERA_LIVE_INTERVAL_S: float = 1.0 / CAMERA_LIVE_FPS
CAMERA_LIVE_FPS_FALLBACK: float = 5.0
CAMERA_SNAPSHOT_INTERVAL_S: float = 2.0
CAMERA_SNAPSHOT_INTERVAL_FALLBACK_S: float = 4.0
CAMERA_MAX_RENDERS_PER_FRAME: int = 1
CAMERA_FAR_M: float = 180.0
CAMERA_BUBBLE_RADIUS_M: float = 150.0
CAMERA_MAX_YAW_DEG: float = 90.0
CAMERA_MAX_ZOOM: float = 4.0
CAMERA_CRIME_RANGE_M: float = 40.0
CAMERA_PLATE_RANGE_M: float = 25.0
CAMERA_DATA_CHECK_INTERVAL_S: float = 1.0
CAMERA_CLIP_SECONDS: float = 20.0
CAMERA_WALL_SCREENS: int = 9
CAMERA_DRAW_CALL_BUDGET: int = 150
CAMERA_RENDER_BUDGET_MS: float = 3.0
CAMERA_BUBBLE_MOVING_PEDESTRIANS: int = 8
CAMERA_BUBBLE_MOVING_CARS: int = 6
```
**Physics layers (bit values; names in project.godot [layer_names])**
```gdscript
PHYSICS_LAYER_WORLD: int = 1 << 0
PHYSICS_LAYER_VEHICLES: int = 1 << 1
PHYSICS_LAYER_CHARACTERS: int = 1 << 2
PHYSICS_LAYER_TRIGGERS: int = 1 << 3
PHYSICS_LAYER_CAMERA_BUBBLE: int = 1 << 4
```
**3D render layers (bit values)**
```gdscript
RENDER_LAYER_WORLD: int = 1 << 0
RENDER_LAYER_HLOD: int = 1 << 1
RENDER_LAYER_CAMERA_BUBBLE: int = 1 << 2
RENDER_LAYER_SMALL_DETAILS: int = 1 << 3
PLAYER_CAMERA_CULL_MASK: int = RENDER_LAYER_WORLD | RENDER_LAYER_HLOD | RENDER_LAYER_SMALL_DETAILS
SECURITY_CAMERA_CULL_MASK: int = RENDER_LAYER_WORLD | RENDER_LAYER_CAMERA_BUBBLE
```
**Audio (CLAUDE.md §8.3, partG audio section)**
```gdscript
BUS_MASTER: StringName = &"Master"
BUS_MUSIC: StringName = &"Music"
BUS_SFX: StringName = &"SFX"
BUS_VEHICLES: StringName = &"Vehicles"
BUS_SIRENS: StringName = &"Sirens"
BUS_AMBIENCE: StringName = &"Ambience"
BUS_RADIO: StringName = &"Radio"
BUS_PHONE: StringName = &"Phone"
BUS_VOICE: StringName = &"Voice"
BUS_MONITORS: StringName = &"Monitors"
BUS_UI: StringName = &"UI"
AUDIO_BUS_NAMES: Array[StringName] = [BUS_MASTER, BUS_MUSIC, BUS_SFX, BUS_VEHICLES, BUS_SIRENS, BUS_AMBIENCE, BUS_RADIO, BUS_PHONE, BUS_VOICE, BUS_MONITORS, BUS_UI,]
SPEECH_BUSES: Array[StringName] = [BUS_RADIO, BUS_PHONE, BUS_VOICE]
VOLUME_GROUP_BUSES: Dictionary = {&"master": [BUS_MASTER], &"music": [BUS_MUSIC], &"effects": [BUS_SFX, BUS_VEHICLES, BUS_MONITORS, BUS_UI], &"sirens": [BUS_SIRENS], &"radio_voice": [BUS_RADIO, BUS_PHONE, BUS_VOICE], &"ambience": [BUS_AMBIENCE],}
MUSIC_DUCK_DB: float = -8.0
MUSIC_DUCK_ATTACK_S: float = 0.15
MUSIC_DUCK_RELEASE_S: float = 0.8
MUSIC_DUCK_HOLD_S: float = 0.35
SPEECH_DETECT_THRESHOLD_DB: float = -50.0
RADIO_HIGHPASS_HZ: float = 300.0
RADIO_LOWPASS_HZ: float = 3000.0
RADIO_DISTORTION_DRIVE: float = 0.25
RADIO_DISTORTION_POST_GAIN_DB: float = -2.0
RADIO_COMPRESSOR_THRESHOLD_DB: float = -18.0
RADIO_COMPRESSOR_RATIO: float = 4.0
RADIO_COMPRESSOR_GAIN_DB: float = 3.0
PHONE_HIGHPASS_HZ: float = 450.0
PHONE_LOWPASS_HZ: float = 2600.0
MASTER_LIMITER_CEILING_DB: float = -0.5
MAX_SIMULTANEOUS_SOUNDS: int = 32
RADIO_OPEN_SFX_PATH: String = "res://audio/radio/radio_open.wav"
RADIO_CLOSE_SFX_PATH: String = "res://audio/radio/radio_close.wav"
```
**Voice lines (CLAUDE.md §7.10)**
```gdscript
VOICE_DIR: String = "user://voice"
VOICE_SAMPLE_RATE_HZ: int = 16000
VOICE_BANK_SCRIPT_PATH: String = "res://tools/voice/voice_bank.gd"
VOICE_TEST_LINE_ID: StringName = &"stage0_dispatch_test"
VOICE_TEST_LINE_KEY: String = "VOICE_LINE_DISPATCH_TEST"
VOICE_PART_GAP_S: float = 0.07
```
**Input (CLAUDE.md §7.12, partG input section)**
```gdscript
INPUT_HOLD_THRESHOLD_S: float = 0.25
INPUT_DEADZONE_ANALOG: float = 0.2
INPUT_DEADZONE_BUTTON: float = 0.5
INPUT_PAD_ACTIVITY_THRESHOLD: float = 0.35
INPUT_MOUSE_ACTIVITY_PX: float = 2.0
INPUT_DEVICE_KEYBOARD: String = "kb"
INPUT_DEVICE_PAD: String = "pad"
INPUT_ALL_DEVICES: int = -1
HOLD_SEARCH_S: float = 2.0
HOLD_FIRST_AID_S: float = 4.0
HOLD_CAMERA_INSTALL_S: float = 10.0
HOLD_CAMERA_REPAIR_S: float = 20.0
HOLD_CUFF_S: float = 1.5
```
**UI**
```gdscript
UI_FONT_SIZE_SMALL: int = 18
UI_FONT_SIZE_DEFAULT: int = 24
UI_FONT_SIZE_LARGE: int = 32
UI_FONT_SIZE_BUTTON: int = 28
UI_FONT_SIZE_HEADER: int = 40
UI_FONT_SIZE_TITLE: int = 64
UI_COLOR_TEXT: Color = Color(0.93, 0.95, 0.97)
UI_COLOR_TEXT_DIM: Color = Color(0.68, 0.73, 0.8)
UI_COLOR_ACCENT: Color = Color(0.36, 0.6, 0.98)
UI_COLOR_PANEL: Color = Color(0.07, 0.1, 0.17, 0.92)
UI_COLOR_BUTTON: Color = Color(0.13, 0.19, 0.31)
UI_COLOR_BUTTON_HOVER: Color = Color(0.18, 0.27, 0.45)
UI_COLOR_BUTTON_PRESSED: Color = Color(0.1, 0.15, 0.25)
UI_COLOR_SILVER: Color = Color(0.82, 0.85, 0.89)
UI_CORNER_RADIUS: int = 8
UI_BUTTON_PADDING: int = 14
UI_OUTLINE_SIZE_TITLE: int = 6
```
**Saves and settings (CLAUDE.md §7.9)**
```gdscript
SAVE_DIR: String = "user://saves"
SAVE_FORMAT_VERSION: int = 1
SETTINGS_PATH: String = "user://settings.cfg"
INPUT_CONFIG_PATH: String = "user://input.cfg"
MANUAL_SAVE_SLOTS: int = 3
AUTOSAVE_INTERVAL_S: float = 600.0
```
**Static functions**
```gdscript
static func is_valid_quality_level(level: int) -> bool
static func get_quality_preset(level: int) -> Dictionary
```

## Localization

- `localization/strings.csv`, columns `keys,he`, UTF-8 without BOM, 141 keys for stage 0 (menu, toggles,
  scale, report, signs "רחוב 4" and "המכולת של שאול", the voice line, benchmark results, voice screen, key and
  pad names, HUD, camera screen, quality names, test lines). Godot imports it to
  `localization/strings.he.translation`. Commit that generated file together with `strings.csv`:
  `project.godot` points to it, and a checkout without it prints "Cannot open file" errors on the
  first import (checked on a fresh copy).
- In scenes put the KEY as the text (auto-translate does the rest) or set `tr("KEY")` from code. Never put
  Hebrew in `.gd` / `.tscn` / `.tres` (content_check warns about it).
- Placeholders use `String.format`: `tr("BENCH_RUN_X_OF_Y").format({"index": 1, "count": 3})`.
- Quote marks inside Hebrew: use ״ (gershayim) and ׳ (geresh), not ASCII quotes.
- New strings from other agents: write `localization/parts/<area>.csv` with the same header `keys,he`, keys
  in UPPER_SNAKE with an area prefix (for example `WORLD_`, `CAR_`, `BENCH_`). The lead runs
  `python3 tools/merge_strings.py` (keeps order, drops identical duplicates, stops on a key with two
  different texts) and then `godot --headless --path . --import`. The `parts/` folder has a `.gdignore`,
  so Godot does not import the part files.

## Tests

- `tests/run_tests.gd` runs every `res://tests/unit/test_*.gd`. A test file `extends TestCase` and has
  methods `test_*()`; they may `await`. Helpers: `assert_true`, `assert_false`, `assert_eq`,
  `assert_near`, `assert_not_null`, `fail`, `TestCase.has_hebrew_letter(text)`; optional
  `before_each()` / `after_each()`. The suite node is added under the root, so `get_tree()` works.
- Current tests: input map (all 67 + 6 actions, spot checks for F / Q / T / E / W / Esc / LMB and pad
  B / LB / Menu / RT / LT, device -1, prompts), localization (locale, every CSV row loaded, keys used in code
  exist), constants (preset sizes and order, time scale, physics layer names, bus names), TimeWeather,
  AudioDirector (buses, radio effects, WAV written to `user://test_tmp/` and played), UIManager (glyph
  coverage of every font kind, theme, RTL, screen stack), scenes (menu and Hebrew test scene load; menu
  shows Hebrew).
- `export_presets.cfg` excludes `tests/*` from both exports.

## Content check (`tools/content_check.py`)

- Scans `.csv .json .tres .tscn .gd .gdshader .md .txt .cfg .svg .ps1 .py` and `project.godot`, whole-word,
  for the word lists of CLAUDE.md §2 (Hebrew and English, first names included). Hebrew words are
  matched behind the one-letter prefixes ו ה ב כ ל מ ש; names only behind ו and ל. Niqqud is ignored.
  Godot ids, uids and binary blobs in scenes are stripped first.
- Not scanned: `docs/plan/`, `docs/AGENT_BRIEF.md`, `CLAUDE.md` (rule texts), `CREDITS.md` and license
  files, `addons/`, the checker itself. Everything else (including `docs/handoff/*.md`) is scanned, so
  describe rules in hand-off notes by section number instead of quoting banned words.
- Exceptions (words that only look like banned words) live in the lists inside the script, with a reason.
  Exit code 1 on any finding; `--strict` also fails on Hebrew text inside code or scenes.

## Export presets

- "Windows Desktop": x86_64, PCK embedded (one `.exe`), release template, product name "משטרת טרומדוור",
  file and product version 0.1.0.0, icon = the project `icon.svg` (converted by the export; not looked at
  on Windows), text server data from the templates, S3TC/BPTC textures,
  `export_path = build/windows/TrumdorPolice.exe` (git-ignored).
- "Web": no threads (`variant/thread_support = false`), Compatibility, `export_path = build/web/index.html`.
- Both exclude `tests/*`. `docs/` and `localization/parts/` are not exported (`.gdignore`).

## Known problems and notes

- The Windows `.exe` was not run on Windows (no Windows here); the Web build was not opened in a browser.
- No FXAA in Compatibility (see quality levels).
- Medium / high quality numbers (shadow distance, view distance, budgets) are a proposal until the family's
  stage-0 report.
- No licenses screen yet (Godot MIT notice + font licenses): needed before the game is shipped widely.
- Godot 4.4+ writes a `.uid` file next to every script; commit them with the scripts.
- Scene paths for the next agents are constants: `Constants.STAGE0_STREET_SCENE_PATH`
  (`res://world/test/stage0_street.tscn`), `BENCHMARK_SCENE_PATH` (`res://tools/benchmark/benchmark.tscn`),
  `VOICE_TEST_SCENE_PATH` (`res://tools/voice/voice_test.tscn`). The menu opens the first two and shows
  `MENU_NOT_READY` while they do not exist. If you choose another path, ask the lead to change the constant.

## For the lead to merge

Nothing pending: the foundation wrote the shared files directly. Not committed (as instructed).
