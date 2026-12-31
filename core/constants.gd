class_name Constants
extends RefCounted
## Game-wide numbers for "Trumdor Police" (stage 0 set). No player-facing text here – text lives in
## localization/strings.csv. Owned by the lead: other agents request new constants in their hand-off note.
## Sources: CLAUDE.md §7.2, §7.10, §7.11, §8.1, §8.3, §9 and docs/plan/partG-tech-build.md.
## Values marked "proposal" are ours (not decided in the plan) and are tuned after the family's stage-0 report.

# --- Version / locale -------------------------------------------------------------------------------
const GAME_VERSION: String = "0.2.0"
const BUILD_STAGE: int = 1
const GAME_LOCALE: String = "he"

# --- Scene paths (stage 0). The menu, world and tool agents may move these; keep the constant names. ------
const MAIN_MENU_SCENE_PATH: String = "res://ui/menus/stage0_menu.tscn"
## The stage-0 street (CLAUDE.md §8.1). Used by "free drive".
const STAGE0_STREET_SCENE_PATH: String = "res://world/test/stage0_street.tscn"
const BENCHMARK_SCENE_PATH: String = "res://tools/benchmark/benchmark.tscn"
const VOICE_TEST_SCENE_PATH: String = "res://tools/voice/voice_test.tscn"
## Hebrew text test screen (fonts, RTL, digits); writes a screenshot when run with a display.
const HEBREW_TEST_SCENE_PATH: String = "res://tests/smoke/hebrew_text_test.tscn"

# --- Quality presets (CLAUDE.md §9). Index every QUALITY_* array with QUALITY_LOW/MEDIUM/HIGH. -------
const QUALITY_LOW: int = 0
const QUALITY_MEDIUM: int = 1
const QUALITY_HIGH: int = 2
const QUALITY_LEVEL_COUNT: int = 3
## The game starts on medium; the automatic benchmark moves it (partF §4).
const QUALITY_DEFAULT: int = QUALITY_MEDIUM
const QUALITY_IDS: Array[StringName] = [&"low", &"medium", &"high"]
const QUALITY_NAME_KEYS: Array[String] = ["QUALITY_LOW", "QUALITY_MEDIUM", "QUALITY_HIGH"]
## 3D render scale of the screen resolution (UI stays sharp). Compatibility supports bilinear only.
const QUALITY_SCALE_3D: Array[float] = [0.6, 0.8, 1.0]
## Sun shadow max distance in metres (2 PSSM splits, sun only).
const QUALITY_SHADOW_DISTANCE_M: Array[float] = [40.0, 60.0, 100.0]
## Directional shadow atlas size. Low = 2048 per partG; medium/high values are a proposal.
const QUALITY_SHADOW_ATLAS_SIZE: Array[int] = [2048, 2048, 4096]
## Full-detail view distance in metres (beyond it: HLOD).
const QUALITY_VIEW_DISTANCE_M: Array[float] = [300.0, 500.0, 700.0]
## Visibility range of small props (bins, papers, leaves) in metres.
const QUALITY_SMALL_DETAIL_DISTANCE_M: Array[float] = [20.0, 40.0, 70.0]
## Engine.max_fps per level.
const QUALITY_FPS_CAP: Array[int] = [30, 30, 60]
## 3D MSAA per level (off / off / 2x). FXAA is NOT available in Compatibility on 4.7.2 (verified).
const QUALITY_MSAA_3D: Array[int] = [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_2X]
## Pedestrians around the player.
const QUALITY_PEDESTRIAN_CAP: Array[int] = [25, 40, 40]
## Moving traffic cars around the player (criminal cars included, at most half of it).
const QUALITY_TRAFFIC_CAP: Array[int] = [15, 25, 25]
## Officers in full simulation (the rest are abstract, without Nodes).
const QUALITY_OFFICER_FULL_SIM_CAP: Array[int] = [8, 12, 12]
## Budgets the benchmark report compares against.
const QUALITY_DRAW_CALL_BUDGET: Array[int] = [500, 900, 1400]
const QUALITY_TRIANGLE_BUDGET: Array[int] = [250000, 500000, 900000]
const QUALITY_RAM_BUDGET_MB: Array[int] = [2560, 3072, 3072]
## Rain particle amount factor (few / normal / many in partF §4) – proposal.
const QUALITY_RAIN_DENSITY: Array[float] = [0.4, 0.7, 1.0]

## Manual 3D scale (settings slider, partF §4): 50%–100% in 5% steps. Stage-0 toggle uses 60% / 80%.
const RENDER_SCALE_MIN: float = 0.5
const RENDER_SCALE_MAX: float = 1.0
const RENDER_SCALE_STEP: float = 0.05
const RENDER_SCALE_TOGGLE_STEPS: Array[float] = [0.6, 0.8]

# --- Streets, traffic, AI (CLAUDE.md §7.2, §9) ---------------------------------------------------------
const TRAFFIC_RADIUS_M: float = 400.0
const CRIMINAL_CARS_MAX_FRACTION: float = 0.5
## Traffic car nearer than this (or hit) is a physics body; farther cars follow a curve.
const TRAFFIC_PHYSICS_RADIUS_M: float = 60.0
const AI_NEAR_RADIUS_M: float = 40.0
const AI_MID_RADIUS_M: float = 120.0
const AI_NEAR_TICK_S: float = 0.1
const AI_MID_TICK_S: float = 0.5
## At most this many point lights near the camera at night (pooled, no shadows).
const MAX_NEAR_POINT_LIGHTS: int = 8
## Rain CPUParticles3D box that follows the camera (metres).
const RAIN_BOX_SIZE_M: float = 30.0
const DISTRICT_COUNT: int = 7

# --- Stage 0 test street (CLAUDE.md §8.1) ----------------------------------------------------------------
const STAGE0_STREET_LENGTH_M: float = 300.0
const STAGE0_BUILDING_COUNT: int = 20
const STAGE0_TRAFFIC_CAR_COUNT: int = 10
const STAGE0_PEDESTRIAN_COUNT: int = 15

# --- Benchmark (CLAUDE.md §8.1, partG built-in benchmark section) -------------------------------------------
const BENCHMARK_RUN_SECONDS: float = 60.0
const BENCHMARK_FIRST_RUN_SECONDS: float = 40.0
const BENCHMARK_RUN_LEVELS: Array[int] = [QUALITY_LOW, QUALITY_MEDIUM, QUALITY_HIGH]
## "1% low" = average fps of the slowest 1% of frames.
const BENCHMARK_LOW_PERCENTILE: float = 0.01
## Frames ignored at the start of each run (proposal).
const BENCHMARK_WARMUP_SECONDS: float = 3.0
const BENCHMARK_REPORT_PATH: String = "user://benchmark.txt"
## Auto-quality rules (partF §4): below 30 → low, above 50 → try high.
const AUTO_QUALITY_TARGET_FPS: float = 30.0
const AUTO_QUALITY_TRY_HIGH_FPS: float = 50.0

# --- Time and weather (CLAUDE.md §7.2: one game day = 48 real minutes) ----------------------------------
const DAY_LENGTH_REAL_MINUTES: float = 48.0
const HOURS_PER_DAY: float = 24.0
const MINUTES_PER_HOUR: float = 60.0
## 120 real seconds per game hour.
const REAL_SECONDS_PER_GAME_HOUR: float = DAY_LENGTH_REAL_MINUTES * 60.0 / HOURS_PER_DAY
const START_DAY: int = 1
const START_HOUR: float = 12.0
## Stage-0 day/night toggle jumps to these hours.
const DAY_TOGGLE_HOUR: float = 12.0
const NIGHT_TOGGLE_HOUR: float = 22.0
## Dawn/dusk ramps for night_factor (proposal).
const DAWN_START_HOUR: float = 5.5
const DAWN_END_HOUR: float = 7.0
const DUSK_START_HOUR: float = 18.5
const DUSK_END_HOUR: float = 20.0
## Kids are on the street only between these hours (plan: no boys on the street after 19:30; the morning hour is a proposal).
const KIDS_FIRST_HOUR: float = 7.0
const KIDS_CURFEW_HOUR: float = 19.5
const SUN_MAX_ELEVATION_DEG: float = 65.0
## Road wetness easing (partA): wet in ~20 s of rain, dry again after one game hour (2 real minutes).
const WETNESS_WET_SECONDS: float = 20.0
const WETNESS_DRY_SECONDS: float = 120.0
const RAIN_FADE_SECONDS: float = 4.0
const FOG_FADE_SECONDS: float = 3.0
## Shader globals are pushed at most this often, and only when they change by more than the epsilon.
const SHADER_GLOBALS_UPDATE_INTERVAL_S: float = 0.1
const SHADER_GLOBAL_EPSILON: float = 0.001

# --- Security cameras (CLAUDE.md §7.11, §9) -------------------------------------------------------------
const CAMERA_LIVE_SIZE: Vector2i = Vector2i(320, 180)
const CAMERA_LIVE_FPS: float = 10.0
const CAMERA_LIVE_INTERVAL_S: float = 1.0 / CAMERA_LIVE_FPS
## Fallback only if the family's PC drops below 30 fps with the wall: 5 fps live, 4 s per snapshot.
const CAMERA_LIVE_FPS_FALLBACK: float = 5.0
const CAMERA_SNAPSHOT_INTERVAL_S: float = 2.0
const CAMERA_SNAPSHOT_INTERVAL_FALLBACK_S: float = 4.0
const CAMERA_MAX_RENDERS_PER_FRAME: int = 1
const CAMERA_FAR_M: float = 180.0
const CAMERA_BUBBLE_RADIUS_M: float = 150.0
const CAMERA_MAX_YAW_DEG: float = 90.0
const CAMERA_MAX_ZOOM: float = 4.0
const CAMERA_CRIME_RANGE_M: float = 40.0
const CAMERA_PLATE_RANGE_M: float = 25.0
const CAMERA_DATA_CHECK_INTERVAL_S: float = 1.0
const CAMERA_CLIP_SECONDS: float = 20.0
const CAMERA_WALL_SCREENS: int = 9
const CAMERA_DRAW_CALL_BUDGET: int = 150
const CAMERA_RENDER_BUDGET_MS: float = 3.0
const CAMERA_BUBBLE_MOVING_PEDESTRIANS: int = 8
const CAMERA_BUBBLE_MOVING_CARS: int = 6

# --- Physics layers (bit values; names in project.godot [layer_names]) ---------------------------------
const PHYSICS_LAYER_WORLD: int = 1 << 0
const PHYSICS_LAYER_VEHICLES: int = 1 << 1
const PHYSICS_LAYER_CHARACTERS: int = 1 << 2
const PHYSICS_LAYER_TRIGGERS: int = 1 << 3
const PHYSICS_LAYER_CAMERA_BUBBLE: int = 1 << 4

# --- 3D render layers (bit values) --------------------------------------------------------------------
## Normal world geometry: seen by the player camera and by security cameras.
const RENDER_LAYER_WORLD: int = 1 << 0
## Simplified far blocks: player camera only (security cameras never draw HLOD).
const RENDER_LAYER_HLOD: int = 1 << 1
## Low-detail bubble around a far security camera: security cameras only.
const RENDER_LAYER_CAMERA_BUBBLE: int = 1 << 2
## Small props hidden from security cameras.
const RENDER_LAYER_SMALL_DETAILS: int = 1 << 3
## Names over heads: the game's cameras only, no cut-scenes and no security cameras.
const RENDER_LAYER_NAMES: int = 1 << 4
const PLAYER_CAMERA_CULL_MASK: int = RENDER_LAYER_WORLD | RENDER_LAYER_HLOD | RENDER_LAYER_SMALL_DETAILS | RENDER_LAYER_NAMES
const SECURITY_CAMERA_CULL_MASK: int = RENDER_LAYER_WORLD | RENDER_LAYER_CAMERA_BUBBLE

# --- Audio (CLAUDE.md §8.3, partG audio section) ------------------------------------------------------------------
const BUS_MASTER: StringName = &"Master"
const BUS_MUSIC: StringName = &"Music"
const BUS_SFX: StringName = &"SFX"
const BUS_VEHICLES: StringName = &"Vehicles"
const BUS_SIRENS: StringName = &"Sirens"
const BUS_AMBIENCE: StringName = &"Ambience"
const BUS_RADIO: StringName = &"Radio"
const BUS_PHONE: StringName = &"Phone"
const BUS_VOICE: StringName = &"Voice"
const BUS_MONITORS: StringName = &"Monitors"
const BUS_UI: StringName = &"UI"
const AUDIO_BUS_NAMES: Array[StringName] = [
	BUS_MASTER, BUS_MUSIC, BUS_SFX, BUS_VEHICLES, BUS_SIRENS, BUS_AMBIENCE,
	BUS_RADIO, BUS_PHONE, BUS_VOICE, BUS_MONITORS, BUS_UI,
]
## Any sound on these buses ducks the Music bus.
const SPEECH_BUSES: Array[StringName] = [BUS_RADIO, BUS_PHONE, BUS_VOICE]
## Settings volume groups (partG audio section): group id -> buses it controls.
const VOLUME_GROUP_BUSES: Dictionary = {
	&"master": [BUS_MASTER],
	&"music": [BUS_MUSIC],
	&"effects": [BUS_SFX, BUS_VEHICLES, BUS_MONITORS, BUS_UI],
	&"sirens": [BUS_SIRENS],
	&"radio_voice": [BUS_RADIO, BUS_PHONE, BUS_VOICE],
	&"ambience": [BUS_AMBIENCE],
}
const MUSIC_DUCK_DB: float = -8.0
const MUSIC_DUCK_ATTACK_S: float = 0.15
const MUSIC_DUCK_RELEASE_S: float = 0.8
const MUSIC_DUCK_HOLD_S: float = 0.35
const SPEECH_DETECT_THRESHOLD_DB: float = -50.0
const RADIO_HIGHPASS_HZ: float = 300.0
const RADIO_LOWPASS_HZ: float = 3000.0
const RADIO_DISTORTION_DRIVE: float = 0.25
const RADIO_DISTORTION_POST_GAIN_DB: float = -2.0
const RADIO_COMPRESSOR_THRESHOLD_DB: float = -18.0
const RADIO_COMPRESSOR_RATIO: float = 4.0
const RADIO_COMPRESSOR_GAIN_DB: float = 3.0
const PHONE_HIGHPASS_HZ: float = 450.0
const PHONE_LOWPASS_HZ: float = 2600.0
const MASTER_LIMITER_CEILING_DB: float = -0.5
const MAX_SIMULTANEOUS_SOUNDS: int = 32
## Optional radio "click" before and "kshhh" after every radio line (made by the audio-synthesis agent).
const RADIO_OPEN_SFX_PATH: String = "res://audio/radio/radio_open.wav"
const RADIO_CLOSE_SFX_PATH: String = "res://audio/radio/radio_close.wav"

# --- Voice lines (CLAUDE.md §7.10) -----------------------------------------------------------------------
const VOICE_DIR: String = "user://voice"
const VOICE_SAMPLE_RATE_HZ: int = 16000
## AudioDirector attaches the VoiceBank (written by the voice agent) from this script if it exists.
const VOICE_BANK_SCRIPT_PATH: String = "res://tools/voice/voice_bank.gd"
const VOICE_TEST_LINE_ID: StringName = &"stage0_dispatch_test"
const VOICE_TEST_LINE_KEY: String = "VOICE_LINE_DISPATCH_TEST"
## Gap between parts of a composed radio sentence (proposal, partG: 60–80 ms).
const VOICE_PART_GAP_S: float = 0.07

# --- Input (CLAUDE.md §7.12, partG input section) ----------------------------------------------------------
## Hold vs. tap boundary for Q, T, E, R and View.
const INPUT_HOLD_THRESHOLD_S: float = 0.25
const INPUT_DEADZONE_ANALOG: float = 0.2
const INPUT_DEADZONE_BUTTON: float = 0.5
## A pad axis must move this far before the on-screen prompts switch to the pad.
const INPUT_PAD_ACTIVITY_THRESHOLD: float = 0.35
## Mouse must move this many pixels before prompts switch back to keyboard/mouse.
const INPUT_MOUSE_ACTIVITY_PX: float = 2.0
const INPUT_DEVICE_KEYBOARD: String = "kb"
const INPUT_DEVICE_PAD: String = "pad"
## Device id that makes an Input Map event match every keyboard, mouse and pad (C++ InputMap::ALL_DEVICES,
## not exposed to GDScript). The editor stores actions the same way ("All Devices").
const INPUT_ALL_DEVICES: int = -1
const HOLD_SEARCH_S: float = 2.0
const HOLD_FIRST_AID_S: float = 4.0
const HOLD_CAMERA_INSTALL_S: float = 10.0
const HOLD_CAMERA_REPAIR_S: float = 20.0
const HOLD_CUFF_S: float = 1.5

# --- UI ----------------------------------------------------------------------------------------------------
const UI_FONT_SIZE_SMALL: int = 18
const UI_FONT_SIZE_DEFAULT: int = 24
const UI_FONT_SIZE_LARGE: int = 32
const UI_FONT_SIZE_BUTTON: int = 28
const UI_FONT_SIZE_HEADER: int = 40
const UI_FONT_SIZE_TITLE: int = 64
const UI_COLOR_TEXT: Color = Color(0.93, 0.95, 0.97)
const UI_COLOR_TEXT_DIM: Color = Color(0.68, 0.73, 0.8)
const UI_COLOR_ACCENT: Color = Color(0.36, 0.6, 0.98)
const UI_COLOR_PANEL: Color = Color(0.07, 0.1, 0.17, 0.92)
const UI_COLOR_BUTTON: Color = Color(0.13, 0.19, 0.31)
const UI_COLOR_BUTTON_HOVER: Color = Color(0.18, 0.27, 0.45)
const UI_COLOR_BUTTON_PRESSED: Color = Color(0.1, 0.15, 0.25)
const UI_COLOR_SILVER: Color = Color(0.82, 0.85, 0.89)
const UI_CORNER_RADIUS: int = 8
const UI_BUTTON_PADDING: int = 14
const UI_OUTLINE_SIZE_TITLE: int = 6

# --- Saves and settings (CLAUDE.md §7.9) ------------------------------------------------------------------
const SAVE_DIR: String = "user://saves"
const SAVE_FORMAT_VERSION: int = 1
const SETTINGS_PATH: String = "user://settings.cfg"
const INPUT_CONFIG_PATH: String = "user://input.cfg"
const MANUAL_SAVE_SLOTS: int = 3
const AUTOSAVE_INTERVAL_S: float = 600.0


## Returns true if [param level] is a valid quality index.
static func is_valid_quality_level(level: int) -> bool:
	return level >= QUALITY_LOW and level <= QUALITY_HIGH


## Returns every number of one quality level as a Dictionary (keys are the array names without QUALITY_).
static func get_quality_preset(level: int) -> Dictionary:
	var i: int = clampi(level, QUALITY_LOW, QUALITY_HIGH)
	return {
		"id": QUALITY_IDS[i],
		"name_key": QUALITY_NAME_KEYS[i],
		"scale_3d": QUALITY_SCALE_3D[i],
		"shadow_distance_m": QUALITY_SHADOW_DISTANCE_M[i],
		"shadow_atlas_size": QUALITY_SHADOW_ATLAS_SIZE[i],
		"view_distance_m": QUALITY_VIEW_DISTANCE_M[i],
		"small_detail_distance_m": QUALITY_SMALL_DETAIL_DISTANCE_M[i],
		"fps_cap": QUALITY_FPS_CAP[i],
		"msaa_3d": QUALITY_MSAA_3D[i],
		"pedestrian_cap": QUALITY_PEDESTRIAN_CAP[i],
		"traffic_cap": QUALITY_TRAFFIC_CAP[i],
		"officer_full_sim_cap": QUALITY_OFFICER_FULL_SIM_CAP[i],
		"draw_call_budget": QUALITY_DRAW_CALL_BUDGET[i],
		"triangle_budget": QUALITY_TRIANGLE_BUDGET[i],
		"ram_budget_mb": QUALITY_RAM_BUDGET_MB[i],
		"rain_density": QUALITY_RAIN_DENSITY[i],
	}
