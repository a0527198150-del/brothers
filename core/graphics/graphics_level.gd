class_name GraphicsLevel
extends RefCounted
## Two graphics levels for the whole game:
##   REGULAR (key GRAPHICS_LEVEL_REGULAR) = Compatibility renderer (OpenGL 3.3) with the low-end defaults; the default level.
##   HIGH (key GRAPHICS_LEVEL_HIGH)       = Forward+ renderer (Vulkan / D3D12) with soft shadows, SSR, SSAO, SDFGI,
##                       volumetric fog and stronger glow (see WorldEnvironmentRig.apply_high_features).
## The renderer can only change at start-up. The choice is kept in user://settings.cfg and a small
## project-settings override file (OVERRIDE_PATH, loaded by the engine before anything else through
## `application/config/project_settings_override`) makes the next start use that renderer.
## If HIGH was chosen but the engine fell back to OpenGL (no Vulkan driver), the game runs normally
## at REGULAR and is_fallen_back() is true, so the settings screen can say so. Pure static helpers:
## no autoload, no nodes; paths are parameters so tests can use temporary files.

enum Level { REGULAR = 0, HIGH = 1 }

const DEFAULT_LEVEL: int = Level.REGULAR
const LEVEL_COUNT: int = 2
const LEVEL_IDS: Array[StringName] = [&"regular", &"high"]
## strings.csv keys of the level names (rows in localization/parts/look.csv until merged).
const LEVEL_NAME_KEYS: Array[String] = ["GRAPHICS_LEVEL_REGULAR", "GRAPHICS_LEVEL_HIGH"]
const METHOD_COMPATIBILITY: String = "gl_compatibility"
const METHOD_FORWARD_PLUS: String = "forward_plus"
const METHOD_MOBILE: String = "mobile"
const LEVEL_METHODS: Array[String] = [METHOD_COMPATIBILITY, METHOD_FORWARD_PLUS]
## Display names of the renderers (technical names, not translated).
const METHOD_DISPLAY_NAMES: Dictionary = {
	"gl_compatibility": "Compatibility",
	"forward_plus": "Forward+",
	"mobile": "Mobile",
}

const SETTINGS_PATH: String = "user://settings.cfg"
const SETTINGS_SECTION: String = "graphics"
const SETTINGS_KEY_LEVEL: String = "level"
## Project-settings override read by the engine at start-up. project.godot must contain
## `application/config/project_settings_override="user://graphics_override.cfg"`.
const OVERRIDE_PATH: String = "user://graphics_override.cfg"
const OVERRIDE_SETTING: String = "application/config/project_settings_override"
const RENDERING_METHOD_SETTING: String = "rendering/renderer/rendering_method"


## Returns [param level] clamped to a valid Level (unknown values become DEFAULT_LEVEL).
static func sanitize(level: int) -> int:
	if level < 0 or level >= LEVEL_COUNT:
		return DEFAULT_LEVEL
	return level


## Rendering method name ("gl_compatibility" / "forward_plus") of a level.
static func level_to_method(level: int) -> String:
	return LEVEL_METHODS[sanitize(level)]


## Level of a rendering method name: forward_plus -> HIGH, anything else -> REGULAR.
static func method_to_level(method: String) -> int:
	return Level.HIGH if method == METHOD_FORWARD_PLUS else Level.REGULAR


## Name of the rendering method the engine is really using now ("gl_compatibility", "forward_plus" or
## "mobile"). After an automatic fallback (no Vulkan / D3D12) this is "gl_compatibility" even when the
## project settings asked for forward_plus. Headless runs report the configured method.
static func get_running_method() -> String:
	return RenderingServer.get_current_rendering_method()


## Display name of a rendering method ("Compatibility", "Forward+"); unknown names are returned as is.
static func get_method_display_name(method: String) -> String:
	return METHOD_DISPLAY_NAMES.get(method, method)


## True when the engine really runs the Forward+ renderer (the HIGH-only effects are safe to use).
static func is_forward_plus_running() -> bool:
	return get_running_method() == METHOD_FORWARD_PLUS


## Level that is really running now (HIGH only when Forward+ really started).
static func get_running_level() -> int:
	return method_to_level(get_running_method())


## True when HIGH was requested but [param running_method] is not Forward+ (the engine fell back to
## OpenGL, usually because the computer has no Vulkan / D3D12 driver). Headless runs ("dummy") never
## count as a fallback.
static func is_fallen_back(requested_level: int, running_method: String) -> bool:
	if running_method == "dummy" or running_method.is_empty():
		return false
	return sanitize(requested_level) == Level.HIGH and running_method != METHOD_FORWARD_PLUS


## True when [param requested_level] needs a restart to take effect: the renderer it asks for differs
## from [param running_method] (headless "dummy" never needs one).
static func needs_restart(requested_level: int, running_method: String) -> bool:
	if running_method == "dummy" or running_method.is_empty():
		return false
	return level_to_method(requested_level) != running_method


## Reads the chosen level from the settings file ([param path], default user://settings.cfg).
## Missing file or key -> DEFAULT_LEVEL.
static func load_requested_level(path: String = SETTINGS_PATH) -> int:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(path) != OK:
		return DEFAULT_LEVEL
	var value: Variant = cfg.get_value(SETTINGS_SECTION, SETTINGS_KEY_LEVEL, DEFAULT_LEVEL)
	if value is int:
		var level_int: int = value
		return sanitize(level_int)
	if value is String or value is StringName:
		var id: StringName = StringName(str(value))
		var index: int = LEVEL_IDS.find(id)
		return sanitize(index)
	return DEFAULT_LEVEL


## Saves the chosen level into the settings file and keeps every other section and key of it.
static func save_requested_level(level: int, path: String = SETTINGS_PATH) -> Error:
	var cfg: ConfigFile = ConfigFile.new()
	var load_err: Error = cfg.load(path)
	if load_err != OK and load_err != ERR_FILE_NOT_FOUND:
		# A broken settings file is replaced only in our own section.
		cfg = ConfigFile.new()
	cfg.set_value(SETTINGS_SECTION, SETTINGS_KEY_LEVEL, sanitize(level))
	return cfg.save(path)


## Text of the override file for a level (the engine reads it at start-up).
static func build_override_text(level: int) -> String:
	return "[rendering]\n\nrenderer/rendering_method=\"%s\"\n" % level_to_method(level)


## Writes the override file that makes the next start use the renderer of [param level].
static func write_override(level: int, path: String = OVERRIDE_PATH) -> Error:
	var dir: String = path.get_base_dir()
	if not dir.is_empty() and not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)
	var tmp_path: String = path + ".tmp"
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(build_override_text(level))
	file.close()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	return DirAccess.rename_absolute(tmp_path, path)


## Reads which renderer an override file asks for ("" when there is no file or no such key).
static func read_override_method(path: String = OVERRIDE_PATH) -> String:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(path) != OK:
		return ""
	var value: Variant = cfg.get_value("rendering", "renderer/rendering_method", "")
	return str(value)


## The settings screen calls this when the player picks a level: saves it, writes the override for
## the next start and returns {"saved": bool, "override_written": bool, "restart_needed": bool}.
static func apply_choice(level: int, settings_path: String = SETTINGS_PATH,
		override_path: String = OVERRIDE_PATH) -> Dictionary:
	var clean: int = sanitize(level)
	var saved: bool = save_requested_level(clean, settings_path) == OK
	var written: bool = write_override(clean, override_path) == OK
	return {
		"saved": saved,
		"override_written": written,
		"restart_needed": needs_restart(clean, get_running_method()),
	}


## Start-up check (call once, e.g. from the settings / boot code): makes sure the override file
## matches the saved choice (a missing or stale file is rewritten) and reports the state:
## {"requested": int, "running": int, "running_method": String, "fallen_back": bool}.
static func sync_at_startup(settings_path: String = SETTINGS_PATH, override_path: String = OVERRIDE_PATH) -> Dictionary:
	var requested: int = load_requested_level(settings_path)
	if read_override_method(override_path) != level_to_method(requested):
		write_override(requested, override_path)
	var method: String = get_running_method()
	return {
		"requested": requested,
		"running": method_to_level(method),
		"running_method": method,
		"fallen_back": is_fallen_back(requested, method),
	}
