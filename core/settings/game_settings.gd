class_name GameSettings
extends RefCounted
## Player settings in user://settings.cfg, kept apart from the saves (partF §7, partG): graphics, sound,
## subtitles and accessibility, controls (incl. re-bound keys) and game (difficulty). Load, save, apply.
## The [graphics] key "level" (regular / high) belongs to GraphicsLevel: this class never writes it, and every
## save re-reads the file first, so GraphicsLevel's key and any unknown key survive.
## One shared instance: GameSettings.get_current(). GameSettings.boot(tree) once at start-up: calls
## GraphicsLevel.sync_at_startup() and applies everything.

## A setting changed (after set_value). World / HUD nodes can listen through get_current().changed.
signal changed(section: String, key: String, value: Variant)

const PATH: String = "user://settings.cfg"

const SECTION_GRAPHICS: String = "graphics"
const SECTION_AUDIO: String = "audio"
const SECTION_SUBTITLES: String = "subtitles"
const SECTION_CONTROLS: String = "controls"
const SECTION_GAME: String = "game"

## Graphics quality: -1 = automatic (the level the hardware check chose), else Constants.QUALITY_*.
const QUALITY_AUTO: int = -1
## Key the hardware check / benchmark writes with the level it recommends (read for QUALITY_AUTO).
const KEY_AUTO_LEVEL: String = "auto_level"
const RENDER_SCALE_CHOICES: Array[float] = [0.6, 0.8, 1.0]
const FPS_CAP_CHOICES: Array[int] = [30, 60]
const VOLUME_KEYS: Array[String] = ["master", "music", "sfx", "radio", "voice", "ambience"]
## Settings volume key -> buses it drives (the "sfx" slider also drives cars, sirens, monitors and UI).
const VOLUME_BUSES: Dictionary = {
	"master": [Constants.BUS_MASTER],
	"music": [Constants.BUS_MUSIC],
	"sfx": [Constants.BUS_SFX, Constants.BUS_VEHICLES, Constants.BUS_SIRENS, Constants.BUS_MONITORS, Constants.BUS_UI],
	"radio": [Constants.BUS_RADIO, Constants.BUS_PHONE],
	"voice": [Constants.BUS_VOICE],
	"ambience": [Constants.BUS_AMBIENCE],
}
enum SpeechSpeed { SLOW = 0, NORMAL = 1, FAST = 2 }
## Speech speed factor per choice (VoiceBank: speed when the WAV files are made).
const SPEECH_SPEED_FACTORS: Array[float] = [0.85, 1.0, 1.15]
## Music choice (AudioTuning.MUSIC_MODE_*): all music, only tension/chase (and the menu), no music.
enum MusicMode { ALL = 0, ACTION_ONLY = 1, OFF = 2 }
enum SubtitleSize { SMALL = 0, MEDIUM = 1, LARGE = 2, HUGE = 3 }
const SUBTITLE_FONT_SIZES: Array[int] = [22, 28, 36, 46]
enum SubtitleBackground { OFF = 0, HALF = 1, FULL = 2 }
const SUBTITLE_BACKGROUND_ALPHAS: Array[float] = [0.0, 0.55, 0.92]
enum CameraShake { FULL = 0, WEAK = 1, OFF = 2 }
const CAMERA_SHAKE_FACTORS: Array[float] = [1.0, 0.4, 0.0]
enum Difficulty { EASY = 0, NORMAL = 1, HARD = 2 }
const MOUSE_SENSITIVITY_MIN: int = 1
const MOUSE_SENSITIVITY_MAX: int = 20
const MOUSE_SENSITIVITY_DEFAULT: int = 10

## Every key this class manages, with its default (section -> key -> value).
const DEFAULTS: Dictionary = {
	"graphics": {
		"quality": QUALITY_AUTO,
		"render_scale": 0.8,
		"shadows": true,
		"fps_cap": 30,
		"vsync": true,
		"fullscreen": false,
	},
	"audio": {
		"master": 1.0,
		"music": 0.8,
		"sfx": 1.0,
		"radio": 1.0,
		"voice": 1.0,
		"ambience": 0.8,
		"speech_speed": SpeechSpeed.NORMAL,
		"voices": true,
		"music_mode": MusicMode.ALL,
	},
	"subtitles": {
		"size": SubtitleSize.MEDIUM,
		"background": SubtitleBackground.HALF,
		"reduced_flashing": false,
		"camera_shake": CameraShake.FULL,
	},
	"controls": {
		"mouse_sensitivity": MOUSE_SENSITIVITY_DEFAULT,
		"invert_y": false,
		"bindings": {},
	},
	"game": {
		"difficulty": Difficulty.NORMAL,
		"easy_full_pause": true,
	},
}

static var _current: GameSettings = null
static var _booted: bool = false
## What GraphicsLevel.sync_at_startup() returned at boot ({requested, running, running_method, fallen_back}).
static var boot_graphics_state: Dictionary = {}

## File of this instance (tests use a temporary file).
var path: String = PATH
var _values: Dictionary = {}


func _init(file_path: String = PATH) -> void:
	path = file_path
	reset_to_defaults()


## The shared settings instance (loaded from user://settings.cfg the first time).
static func get_current() -> GameSettings:
	if _current == null:
		_current = GameSettings.new()
		_current.load_file()
	return _current


## Start-up hook, call once (e.g. from GameState._ready, deferred): GraphicsLevel.sync_at_startup(), then
## loads and applies every setting. Later calls only return the boot graphics state.
static func boot(tree: SceneTree) -> Dictionary:
	if _booted:
		return boot_graphics_state
	_booted = true
	boot_graphics_state = GraphicsLevel.sync_at_startup()
	get_current().apply_all(tree)
	return boot_graphics_state


## True after boot() ran once.
static func is_booted() -> bool:
	return _booted


## Puts every managed key back to its default (does not save).
func reset_to_defaults() -> void:
	_values = DEFAULTS.duplicate(true)


## Loads the file into this instance (missing keys keep their defaults). Returns the load error.
func load_file() -> Error:
	reset_to_defaults()
	var cfg: ConfigFile = ConfigFile.new()
	var err: Error = cfg.load(path)
	if err != OK:
		return err
	for section: String in DEFAULTS.keys():
		var section_defaults: Dictionary = DEFAULTS[section]
		for key: String in section_defaults.keys():
			if cfg.has_section_key(section, key):
				_store(section, key, _clean(section, key, cfg.get_value(section, key)))
	return OK


## Writes the managed keys into the file, keeping every other section and key (GraphicsLevel's level too).
func save_file() -> Error:
	var cfg: ConfigFile = ConfigFile.new()
	var err: Error = cfg.load(path)
	if err != OK and err != ERR_FILE_NOT_FOUND:
		cfg = ConfigFile.new()
	for section: String in _values.keys():
		var section_values: Dictionary = _values[section]
		for key: String in section_values.keys():
			cfg.set_value(section, key, section_values[key])
	var dir: String = path.get_base_dir()
	if not dir.is_empty() and not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)
	return cfg.save(path)


## Value of one managed setting (its default when unknown).
func get_value(section: String, key: String) -> Variant:
	var section_values: Dictionary = _values.get(section, {})
	if section_values.has(key):
		return section_values[key]
	var section_defaults: Dictionary = DEFAULTS.get(section, {})
	return section_defaults.get(key)


## Integer value of a setting.
func get_int(section: String, key: String) -> int:
	return type_convert(get_value(section, key), TYPE_INT)


## Float value of a setting.
func get_float(section: String, key: String) -> float:
	return type_convert(get_value(section, key), TYPE_FLOAT)


## Bool value of a setting.
func get_bool(section: String, key: String) -> bool:
	return type_convert(get_value(section, key), TYPE_BOOL)


## Sets one setting (cleaned to its type and range), emits changed and, with [param save_now], saves the file.
func set_value(section: String, key: String, value: Variant, save_now: bool = true) -> void:
	var clean: Variant = _clean(section, key, value)
	_store(section, key, clean)
	changed.emit(section, key, clean)
	if save_now:
		save_file()


## Sets one setting, saves it and applies it at once ([param tree] = the running SceneTree).
func set_and_apply(tree: SceneTree, section: String, key: String, value: Variant) -> void:
	set_value(section, key, value, true)
	apply_one(tree, section, key)


# --- apply ------------------------------------------------------------------------------------------------

## Applies every setting: quality, 3D scale, shadows, fps cap, V-Sync, window, volumes, difficulty, keys.
func apply_all(tree: SceneTree) -> void:
	apply_graphics(tree)
	apply_audio()
	apply_game()
	apply_bindings()


## Applies one setting after it changed (graphics changes re-apply the whole graphics group in order).
func apply_one(tree: SceneTree, section: String, key: String) -> void:
	match section:
		SECTION_GRAPHICS:
			apply_graphics(tree)
		SECTION_AUDIO:
			apply_audio()
		SECTION_GAME:
			apply_game()
		SECTION_CONTROLS:
			if key == "bindings":
				apply_bindings()


## Quality level that QUALITY_AUTO stands for: the hardware check's recommendation, else the default.
func resolve_quality_level() -> int:
	var quality: int = get_int(SECTION_GRAPHICS, "quality")
	if quality != QUALITY_AUTO:
		return clampi(quality, Constants.QUALITY_LOW, Constants.QUALITY_HIGH)
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(path) == OK and cfg.has_section_key(SECTION_GRAPHICS, KEY_AUTO_LEVEL):
		var auto_level: int = type_convert(cfg.get_value(SECTION_GRAPHICS, KEY_AUTO_LEVEL), TYPE_INT)
		return clampi(auto_level, Constants.QUALITY_LOW, Constants.QUALITY_HIGH)
	return Constants.QUALITY_DEFAULT


## The hardware check calls this at its end: [param level] is what QUALITY_AUTO stands for from now on. A level the
## player chose himself stays. Applied by the caller (apply_graphics) when it was the automatic one.
func save_auto_level(level: int) -> Error:
	var cfg: ConfigFile = ConfigFile.new()
	var err: Error = cfg.load(path)
	if err != OK and err != ERR_FILE_NOT_FOUND:
		return err
	cfg.set_value(SECTION_GRAPHICS, KEY_AUTO_LEVEL, clampi(level, Constants.QUALITY_LOW, Constants.QUALITY_HIGH))
	var dir: String = path.get_base_dir()
	if not dir.is_empty() and not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)
	return cfg.save(path)


## Graphics group: quality preset, then the player's own 3D scale and fps cap on top, shadows, V-Sync, window.
func apply_graphics(tree: SceneTree) -> void:
	var game_state: Node = _autoload(tree, &"GameState")
	if game_state != null:
		game_state.call(&"apply_quality_level", resolve_quality_level())
		game_state.call(&"set_render_scale", get_float(SECTION_GRAPHICS, "render_scale"))
	Engine.max_fps = get_int(SECTION_GRAPHICS, "fps_cap")
	apply_shadows(tree)
	if DisplayServer.get_name() == "headless":
		return
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if get_bool(SECTION_GRAPHICS, "vsync")
			else DisplayServer.VSYNC_DISABLED)
	var want_fullscreen: bool = get_bool(SECTION_GRAPHICS, "fullscreen")
	var mode: DisplayServer.WindowMode = DisplayServer.window_get_mode()
	var is_fullscreen: bool = mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if want_fullscreen != is_fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if want_fullscreen
				else DisplayServer.WINDOW_MODE_WINDOWED)


## Turns the sun shadow of every DirectionalLight3D in the running scene on or off (shadows setting).
func apply_shadows(tree: SceneTree) -> void:
	if tree == null or tree.root == null:
		return
	var enabled: bool = get_bool(SECTION_GRAPHICS, "shadows")
	for node: Node in tree.root.find_children("*", "DirectionalLight3D", true, false):
		var light: DirectionalLight3D = node as DirectionalLight3D
		if light != null:
			light.shadow_enabled = enabled


## Volumes of every settings slider on its buses (AudioDirector keeps the music ducking on top).
func apply_audio() -> void:
	var audio: Node = _autoload(null, &"AudioDirector")
	for key: String in VOLUME_KEYS:
		var linear: float = clampf(get_float(SECTION_AUDIO, key), 0.0, 1.0)
		var buses: Array = VOLUME_BUSES[key]
		for bus: StringName in buses:
			if audio != null:
				audio.call(&"set_bus_volume_linear", bus, linear)
			else:
				_set_bus_volume_direct(bus, linear)


## Difficulty for GameState (only when GameState has a `difficulty` property; see the menus hand-off).
func apply_game() -> void:
	var game_state: Node = _autoload(null, &"GameState")
	if game_state != null and &"difficulty" in game_state:
		game_state.set(&"difficulty", get_int(SECTION_GAME, "difficulty"))


## Re-bound keyboard keys: each stored action gets its keyboard events replaced by the chosen physical key.
func apply_bindings() -> void:
	var bindings: Dictionary = get_value(SECTION_CONTROLS, "bindings")
	for action_name: String in bindings.keys():
		var action: StringName = StringName(action_name)
		if not InputMap.has_action(action):
			continue
		var keycode: int = type_convert(bindings[action_name], TYPE_INT)
		if keycode <= 0:
			continue
		for event: InputEvent in InputMap.action_get_events(action):
			if event is InputEventKey:
				InputMap.action_erase_event(action, event)
		var key_event: InputEventKey = InputEventKey.new()
		key_event.physical_keycode = keycode as Key
		key_event.device = Constants.INPUT_ALL_DEVICES
		InputMap.action_add_event(action, key_event)


## Stores a new keyboard key for [param action] (a physical keycode) and applies it.
func bind_key(action: StringName, physical_keycode: int) -> void:
	var current: Dictionary = get_value(SECTION_CONTROLS, "bindings")
	var bindings: Dictionary = current.duplicate()
	bindings[String(action)] = physical_keycode
	set_value(SECTION_CONTROLS, "bindings", bindings, true)
	apply_bindings()


## Forgets every re-bound key (the defaults come back after the next start or rebuild of the Input Map).
func clear_bindings() -> void:
	set_value(SECTION_CONTROLS, "bindings", {}, true)


# --- getters for other systems ---------------------------------------------------------------------------

## Subtitle font size in pixels for the chosen size.
func get_subtitle_font_size() -> int:
	return SUBTITLE_FONT_SIZES[clampi(get_int(SECTION_SUBTITLES, "size"), 0, SUBTITLE_FONT_SIZES.size() - 1)]


## Alpha of the dark box behind subtitles (0 = none).
func get_subtitle_background_alpha() -> float:
	var index: int = clampi(get_int(SECTION_SUBTITLES, "background"), 0, SUBTITLE_BACKGROUND_ALPHAS.size() - 1)
	return SUBTITLE_BACKGROUND_ALPHAS[index]


## Camera shake multiplier (1 full, 0.4 weak, 0 off).
func get_camera_shake_factor() -> float:
	var index: int = clampi(get_int(SECTION_SUBTITLES, "camera_shake"), 0, CAMERA_SHAKE_FACTORS.size() - 1)
	return CAMERA_SHAKE_FACTORS[index]


## Speech speed factor for the VoiceBank (0.85 / 1.0 / 1.15).
func get_speech_speed_factor() -> float:
	var index: int = clampi(get_int(SECTION_AUDIO, "speech_speed"), 0, SPEECH_SPEED_FACTORS.size() - 1)
	return SPEECH_SPEED_FACTORS[index]


## Mouse sensitivity multiplier: 1.0 at the default 10, 0.1 at 1, 2.0 at 20.
func get_mouse_sensitivity_factor() -> float:
	return float(get_int(SECTION_CONTROLS, "mouse_sensitivity")) / float(MOUSE_SENSITIVITY_DEFAULT)


## True when the radio wheel should stop the game completely (difficulty easy and the option on).
func is_radio_full_pause() -> bool:
	return get_int(SECTION_GAME, "difficulty") == Difficulty.EASY and get_bool(SECTION_GAME, "easy_full_pause")


# --- internals --------------------------------------------------------------------------------------------

func _store(section: String, key: String, value: Variant) -> void:
	if not _values.has(section):
		_values[section] = {}
	var section_values: Dictionary = _values[section]
	section_values[key] = value


## Brings a loaded or chosen value to the type and range of its default.
func _clean(section: String, key: String, value: Variant) -> Variant:
	var section_defaults: Dictionary = DEFAULTS.get(section, {})
	if not section_defaults.has(key):
		return value
	var default_value: Variant = section_defaults[key]
	match typeof(default_value):
		TYPE_BOOL:
			return type_convert(value, TYPE_BOOL)
		TYPE_INT:
			var number: int = type_convert(value, TYPE_INT)
			return _clamp_int(section, key, number)
		TYPE_FLOAT:
			var real: float = type_convert(value, TYPE_FLOAT)
			if section == SECTION_GRAPHICS and key == "render_scale":
				return clampf(snappedf(real, Constants.RENDER_SCALE_STEP), Constants.RENDER_SCALE_MIN, Constants.RENDER_SCALE_MAX)
			return clampf(real, 0.0, 1.0)
		TYPE_DICTIONARY:
			return value if value is Dictionary else {}
	return value


func _clamp_int(section: String, key: String, number: int) -> int:
	match section + "/" + key:
		"graphics/quality":
			return clampi(number, QUALITY_AUTO, Constants.QUALITY_HIGH)
		"graphics/fps_cap":
			return number if FPS_CAP_CHOICES.has(number) else FPS_CAP_CHOICES[0]
		"audio/speech_speed":
			return clampi(number, SpeechSpeed.SLOW, SpeechSpeed.FAST)
		"audio/music_mode":
			return clampi(number, MusicMode.ALL, MusicMode.OFF)
		"subtitles/size":
			return clampi(number, SubtitleSize.SMALL, SubtitleSize.HUGE)
		"subtitles/background":
			return clampi(number, SubtitleBackground.OFF, SubtitleBackground.FULL)
		"subtitles/camera_shake":
			return clampi(number, CameraShake.FULL, CameraShake.OFF)
		"controls/mouse_sensitivity":
			return clampi(number, MOUSE_SENSITIVITY_MIN, MOUSE_SENSITIVITY_MAX)
		"game/difficulty":
			return clampi(number, Difficulty.EASY, Difficulty.HARD)
	return number


static func _autoload(tree: SceneTree, autoload_name: StringName) -> Node:
	var scene_tree: SceneTree = tree
	if scene_tree == null:
		scene_tree = Engine.get_main_loop() as SceneTree
	if scene_tree == null or scene_tree.root == null:
		return null
	return scene_tree.root.get_node_or_null(NodePath(String(autoload_name)))


static func _set_bus_volume_direct(bus: StringName, linear: float) -> void:
	var index: int = AudioServer.get_bus_index(bus)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, linear <= 0.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(linear, 0.0001)))
