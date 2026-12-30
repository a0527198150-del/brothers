extends Node
## SaveSystem (autoload): save and load, format versions, autosave (CLAUDE.md §7.9, partG save format).
## Files: <save_dir>/slot_1.json .. slot_3.json (manual) and auto_a.json / auto_b.json (slot 0, two
## autosaves that take turns). JSON, "version" first. Every write goes to <file>.tmp first, the old
## file becomes <file>.bak, then the .tmp is renamed into place; a file that does not parse falls back
## to its .bak (and slot 0 to the other autosave).
##
## Save contract: every participating autoload has
##   func get_save_state() -> Dictionary      # JSON-safe values only (no StringName keys, no Objects)
##   func apply_save_state(state: Dictionary) -> void   # numbers may come back as float
## and is listed in SECTIONS (section name in the file -> autoload name). TimeWeather's get_state() /
## apply_state() are accepted too. GameState and MissionManager have small built-in adapters until they
## implement the contract themselves.

@warning_ignore_start("unused_signal")
signal saved(slot: int)
signal loaded(slot: int)
@warning_ignore_restore("unused_signal")
## Saving failed ([param reason]: &"bad_slot", &"write_failed", &"rename_failed", &"dir_failed").
signal save_failed(slot: int, reason: StringName)
## Loading failed ([param reason]: &"bad_slot", &"missing", &"corrupt", &"newer_version",
## &"migration_failed").
signal load_failed(slot: int, reason: StringName)
## A file was broken and its backup (or the other autosave) was used.
signal backup_used(slot: int, path: String)

## Slot used for autosave.
const AUTOSAVE_SLOT: int = 0
## Section name in the save file -> autoload name. Applied in this order on load.
const SECTIONS: Array[Array] = [
	["game_state", "GameState"],
	["missions", "MissionManager"],
	["time", "TimeWeather"],
	["crime", "CrimeSystem"],
	["rank", "RankSystem"],
	["economy", "EconomySystem"],
	["radio", "RadioSystem"],
	["cameras", "CameraSystem"],
	["station", "StationOps"],
	["cases", "CaseFiles"],
]
## Sections of shared data objects that are no autoloads: section name -> script with a static shared() that has the
## save contract. A save without the section applies {} (the object starts fresh).
const SHARED_SECTIONS: Array[Array] = [
	["officers", "res://core/officers/officer_force.gd"],
	["partners", "res://core/officers/partner_bond.gd"],
]
const MANUAL_FILE_FORMAT: String = "slot_%d.json"
const AUTOSAVE_FILES: Array[String] = ["auto_a.json", "auto_b.json"]
const THUMBNAIL_FORMAT: String = "slot_%d.png"
const TMP_SUFFIX: String = ".tmp"
const BACKUP_SUFFIX: String = ".bak"
## Autosave reasons that may save while a mission runs: its end, its checkpoints and leaving the game in the middle
## (the file then holds the mission's last checkpoint, MissionManager.get_save_state "active").
const MISSION_AUTOSAVE_REASONS: Array[StringName] = [&"mission_end", &"checkpoint", &"quit_mission"]
const THUMBNAIL_SIZE: Vector2i = Vector2i(320, 180)

## Slot of the last save or load.
var slot: int = AUTOSAVE_SLOT
## Folder of the save files (tests point it to a temporary folder).
var save_dir: String = Constants.SAVE_DIR
## Autosave on its triggers (end of mission, rank up, station, every 10 real minutes of free patrol).
## Off until gameplay starts; the game scene turns it on.
var autosave_enabled: bool = false
## Reasons that block autosave right now (e.g. &"chase", &"shooting"); see block_autosave().
var autosave_blockers: Array[StringName] = []
## Real seconds of free patrol since the last autosave.
var autosave_timer: float = 0.0
## Migration steps: from-version (int) -> Callable(data: Dictionary) -> Dictionary.
var migrations: Dictionary = {}


func _ready() -> void:
	var rank_system: Node = get_node_or_null(^"/root/RankSystem")
	if rank_system != null and rank_system.has_signal(&"rank_up"):
		rank_system.connect(&"rank_up", _on_rank_up)
	var mission_manager: Node = get_node_or_null(^"/root/MissionManager")
	if mission_manager != null and mission_manager.has_signal(&"mission_completed"):
		mission_manager.connect(&"mission_completed", _on_mission_completed)


func _process(delta: float) -> void:
	if not autosave_enabled:
		return
	if not can_autosave():
		return
	autosave_timer += delta
	if autosave_timer >= Constants.AUTOSAVE_INTERVAL_S:
		autosave_timer = 0.0
		save_to_slot(AUTOSAVE_SLOT)


# --- paths ---------------------------------------------------------------------------------------

## True for 0 (autosave) and 1 .. Constants.MANUAL_SAVE_SLOTS.
func is_valid_slot(slot_number: int) -> bool:
	return slot_number >= AUTOSAVE_SLOT and slot_number <= Constants.MANUAL_SAVE_SLOTS


## Path of a manual slot's file.
func get_slot_path(slot_number: int) -> String:
	return save_dir.path_join(MANUAL_FILE_FORMAT % slot_number)


## Paths of the two autosave files.
func get_autosave_paths() -> Array[String]:
	var paths: Array[String] = []
	for file_name: String in AUTOSAVE_FILES:
		paths.append(save_dir.path_join(file_name))
	return paths


# --- autosave rules ------------------------------------------------------------------------------

## Manual saves are allowed only in free patrol (no mission running).
func can_manual_save() -> bool:
	var mission_manager: Node = get_node_or_null(^"/root/MissionManager")
	if mission_manager != null and mission_manager.has_method(&"has_active_mission"):
		return not _to_bool(mission_manager.call(&"has_active_mission"))
	return true


## Autosave by the timer is allowed in free patrol only, with no blocker (chase, shooting...).
func can_autosave() -> bool:
	return autosave_blockers.is_empty() and can_manual_save()


## Blocks autosave while [param reason] lasts (e.g. &"chase").
func block_autosave(reason: StringName) -> void:
	if not autosave_blockers.has(reason):
		autosave_blockers.append(reason)


## Ends a block started with block_autosave().
func unblock_autosave(reason: StringName) -> void:
	autosave_blockers.erase(reason)


## Autosaves now for [param reason] (&"mission_end", &"station", &"rank_up"...) when allowed.
## The end of a mission, its checkpoints and quitting inside it may save too. Returns true when it saved.
func request_autosave(reason: StringName) -> bool:
	if not autosave_enabled:
		return false
	if not MISSION_AUTOSAVE_REASONS.has(reason) and not can_autosave():
		return false
	if reason == &"checkpoint" and not autosave_blockers.is_empty():
		return false
	autosave_timer = 0.0
	return save_to_slot(AUTOSAVE_SLOT)


# --- save ----------------------------------------------------------------------------------------

## Everything that goes into a save file, "version" first.
func collect_save_data(slot_number: int) -> Dictionary:
	var data: Dictionary = {}
	data["version"] = Constants.SAVE_FORMAT_VERSION
	data["saved_at"] = Time.get_datetime_string_from_system()
	data["game_version"] = Constants.GAME_VERSION
	data["slot"] = slot_number
	data["summary"] = _collect_summary()
	for pair: Array in SECTIONS:
		var section: String = pair[0]
		var autoload_name: String = pair[1]
		var state: Variant = _get_section_state(section, autoload_name)
		if state is Dictionary:
			data[section] = state
	for pair: Array in SHARED_SECTIONS:
		data[pair[0]] = (_shared_object(pair[1]) as Object).call(&"get_save_state")
	return data


## Saves the game to [param slot_number] (0 = autosave, 1..3 manual). [param thumbnail] (optional) is
## written as slot_N.png at 320x180 for the load screen. Emits saved or save_failed.
func save_to_slot(slot_number: int, thumbnail: Image = null) -> bool:
	if not is_valid_slot(slot_number):
		save_failed.emit(slot_number, &"bad_slot")
		return false
	if DirAccess.make_dir_recursive_absolute(save_dir) != OK:
		save_failed.emit(slot_number, &"dir_failed")
		return false
	var data: Dictionary = collect_save_data(slot_number)
	var path: String = get_slot_path(slot_number)
	if slot_number == AUTOSAVE_SLOT:
		var pick: Dictionary = _pick_autosave_target()
		path = pick["path"]
		data["sequence"] = pick["sequence"]
	var reason: StringName = write_json_atomic(path, data)
	if reason != &"":
		save_failed.emit(slot_number, reason)
		return false
	if thumbnail != null and slot_number != AUTOSAVE_SLOT:
		var image: Image = Image.new()
		image.copy_from(thumbnail)
		image.resize(THUMBNAIL_SIZE.x, THUMBNAIL_SIZE.y)
		image.save_png(save_dir.path_join(THUMBNAIL_FORMAT % slot_number))
	slot = slot_number
	saved.emit(slot_number)
	return true


## Writes [param data] as JSON to [param path] safely: .tmp first, the old file to .bak, then rename.
## Returns &"" on success or a failure reason.
func write_json_atomic(path: String, data: Dictionary) -> StringName:
	var text: String = JSON.stringify(data, "\t", false)
	var tmp_path: String = path + TMP_SUFFIX
	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return &"write_failed"
	file.store_string(text)
	file.flush()
	file.close()
	# Check what is on disk before replacing a good save with it.
	if _parse_file(tmp_path).is_empty():
		DirAccess.remove_absolute(tmp_path)
		return &"write_failed"
	var backup_path: String = path + BACKUP_SUFFIX
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(backup_path):
			DirAccess.remove_absolute(backup_path)
		if DirAccess.rename_absolute(path, backup_path) != OK:
			return &"rename_failed"
	if DirAccess.rename_absolute(tmp_path, path) != OK:
		return &"rename_failed"
	return &""


# --- load ----------------------------------------------------------------------------------------

## True when [param slot_number] has a readable save (its file, its backup or, for 0, either autosave).
func has_save(slot_number: int) -> bool:
	return not read_slot_data(slot_number).is_empty()


## Short info for the load screen: {"exists", "saved_at", "summary", "version"}.
func get_slot_info(slot_number: int) -> Dictionary:
	var data: Dictionary = read_slot_data(slot_number)
	if data.is_empty():
		return {"exists": false}
	return {
		"exists": true,
		"saved_at": data.get("saved_at", ""),
		"summary": data.get("summary", {}),
		"version": _to_int(data.get("version", 0)),
	}


## The parsed, valid, migrated data of a slot, or {} when there is none. Uses the backup / the other
## autosave when a file is broken (emits backup_used).
func read_slot_data(slot_number: int) -> Dictionary:
	if not is_valid_slot(slot_number):
		return {}
	var files: Array[String] = []
	for base: String in _slot_base_paths(slot_number):
		files.append(base)
		files.append(base + BACKUP_SUFFIX)
	for i: int in files.size():
		var data: Dictionary = _read_valid(files[i])
		if data.is_empty():
			continue
		if i > 0 and FileAccess.file_exists(files[0]):
			backup_used.emit(slot_number, files[i])
		return data
	return {}


## Main file paths of a slot: one for a manual slot, the two autosaves (newest first) for slot 0.
func _slot_base_paths(slot_number: int) -> Array[String]:
	if slot_number == AUTOSAVE_SLOT:
		return _autosaves_newest_first()
	var paths: Array[String] = []
	paths.append(get_slot_path(slot_number))
	return paths


## Loads [param slot_number] into every participating system. Emits loaded or load_failed.
func load_from_slot(slot_number: int) -> bool:
	if not is_valid_slot(slot_number):
		load_failed.emit(slot_number, &"bad_slot")
		return false
	var data: Dictionary = read_slot_data(slot_number)
	if data.is_empty():
		load_failed.emit(slot_number, _failure_reason(slot_number))
		return false
	apply_save_data(data)
	slot = slot_number
	autosave_timer = 0.0
	loaded.emit(slot_number)
	return true


## Hands every section of [param data] to its system (SECTIONS order).
func apply_save_data(data: Dictionary) -> void:
	for pair: Array in SECTIONS:
		var section: String = pair[0]
		var autoload_name: String = pair[1]
		if data.has(section) and data[section] is Dictionary:
			var state: Dictionary = data[section]
			_apply_section_state(section, autoload_name, state)
	for pair: Array in SHARED_SECTIONS:
		var shared_state: Variant = data.get(pair[0], {})
		(_shared_object(pair[1]) as Object).call(&"apply_save_state", shared_state if shared_state is Dictionary else {})


func _shared_object(script_path: String) -> Object:
	return (load(script_path) as GDScript).call(&"shared") as Object


## Brings [param data] up to Constants.SAVE_FORMAT_VERSION with the registered migration steps.
## Returns {} when a step is missing or the file is newer than this game.
func migrate(data: Dictionary) -> Dictionary:
	var version: int = _to_int(data.get("version", 0))
	var result: Dictionary = data
	while version < Constants.SAVE_FORMAT_VERSION:
		if not migrations.has(version):
			return {}
		var step: Callable = migrations[version]
		result = step.call(result)
		version += 1
		result["version"] = version
	return result


## Deletes a manual slot (its file, backup and thumbnail).
func delete_slot(slot_number: int) -> void:
	if slot_number == AUTOSAVE_SLOT or not is_valid_slot(slot_number):
		return
	var path: String = get_slot_path(slot_number)
	for file_path: String in [path, path + BACKUP_SUFFIX, path + TMP_SUFFIX, save_dir.path_join(THUMBNAIL_FORMAT % slot_number)]:
		if FileAccess.file_exists(file_path):
			DirAccess.remove_absolute(file_path)


# --- internals -----------------------------------------------------------------------------------

func _parse_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var text: String = FileAccess.get_file_as_string(path)
	if text.is_empty():
		return {}
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		return {}
	if not json.data is Dictionary:
		return {}
	return json.data


func _read_valid(path: String) -> Dictionary:
	var data: Dictionary = _parse_file(path)
	if data.is_empty() or not data.has("version"):
		return {}
	var version_value: Variant = data["version"]
	if not (version_value is float or version_value is int):
		return {}
	var version: int = _to_int(version_value)
	if version < 1 or version > Constants.SAVE_FORMAT_VERSION:
		return {}
	return migrate(data)


func _failure_reason(slot_number: int) -> StringName:
	var any_file: bool = false
	for path: String in _slot_base_paths(slot_number):
		if FileAccess.file_exists(path) or FileAccess.file_exists(path + BACKUP_SUFFIX):
			any_file = true
			var data: Dictionary = _parse_file(path)
			if not data.is_empty() and _to_int(data.get("version", 0)) > Constants.SAVE_FORMAT_VERSION:
				return &"newer_version"
	return &"corrupt" if any_file else &"missing"


func _autosave_sequence(path: String) -> int:
	var data: Dictionary = _read_valid(path)
	if data.is_empty():
		data = _read_valid(path + BACKUP_SUFFIX)
	return _to_int(data.get("sequence", -1)) if not data.is_empty() else -1


func _autosaves_newest_first() -> Array[String]:
	var paths: Array[String] = get_autosave_paths()
	if _autosave_sequence(paths[1]) > _autosave_sequence(paths[0]):
		paths.reverse()
	return paths


func _pick_autosave_target() -> Dictionary:
	var paths: Array[String] = get_autosave_paths()
	var seq_a: int = _autosave_sequence(paths[0])
	var seq_b: int = _autosave_sequence(paths[1])
	var target: String = paths[0] if seq_a <= seq_b else paths[1]
	return {"path": target, "sequence": maxi(seq_a, seq_b) + 1}


func _collect_summary() -> Dictionary:
	var summary: Dictionary = {}
	var rank_system: Node = get_node_or_null(^"/root/RankSystem")
	if rank_system != null:
		summary["rank"] = _to_int(rank_system.get(&"rank"))
		summary["xp"] = _to_int(rank_system.get(&"xp"))
	var time_weather: Node = get_node_or_null(^"/root/TimeWeather")
	if time_weather != null:
		summary["day"] = _to_int(time_weather.get(&"day"))
		summary["minute_of_day"] = _to_int(time_weather.call(&"get_minute_of_day"))
	var economy: Node = get_node_or_null(^"/root/EconomySystem")
	if economy != null:
		summary["station"] = _to_int(economy.get(&"station_funds"))
		summary["personal"] = _to_int(economy.get(&"personal_funds"))
	var game_state: Node = get_node_or_null(^"/root/GameState")
	if game_state != null:
		summary["chapter"] = _to_int(game_state.get(&"chapter"))
	return summary


func _get_section_state(section: String, autoload_name: String) -> Variant:
	var node: Node = get_node_or_null(NodePath("/root/" + autoload_name))
	if node == null:
		return null
	if node.has_method(&"get_save_state"):
		return node.call(&"get_save_state")
	if node.has_method(&"get_state"):
		return node.call(&"get_state")
	match section:
		"game_state":
			return {
				"chapter": _to_int(node.get(&"chapter")),
				"player_name": str(node.get(&"player_name")),
				"player_family_name": str(node.get(&"player_family_name")),
				"flags": _json_safe_dictionary(node.get(&"flags")),
			}
		"missions":
			var done: Array[String] = []
			var completed: Variant = node.get(&"completed_missions")
			if completed is Array:
				for mission_id: Variant in completed:
					done.append(str(mission_id))
			return {"missions_done": done}
	return null


func _apply_section_state(section: String, autoload_name: String, state: Dictionary) -> void:
	var node: Node = get_node_or_null(NodePath("/root/" + autoload_name))
	if node == null:
		return
	if node.has_method(&"apply_save_state"):
		node.call(&"apply_save_state", state)
		return
	if node.has_method(&"apply_state"):
		node.call(&"apply_state", state)
		return
	match section:
		"game_state":
			node.set(&"player_name", str(state.get("player_name", "")))
			node.set(&"player_family_name", str(state.get("player_family_name", "")))
			var flags: Dictionary = {}
			var saved_flags_value: Variant = state.get("flags", {})
			if saved_flags_value is Dictionary:
				var saved_flags: Dictionary = saved_flags_value
				for key: Variant in saved_flags:
					flags[StringName(str(key))] = saved_flags[key]
			node.set(&"flags", flags)
			if node.has_method(&"set_chapter"):
				node.call(&"set_chapter", _to_int(state.get("chapter", 0)))
		"missions":
			var done: Array[StringName] = []
			for mission_id: Variant in state.get("missions_done", []):
				done.append(StringName(str(mission_id)))
			node.set(&"completed_missions", done)


func _json_safe_dictionary(value: Variant) -> Dictionary:
	var result: Dictionary = {}
	if value is Dictionary:
		var source: Dictionary = value
		for key: Variant in source:
			var item: Variant = source[key]
			if item is StringName:
				item = str(item)
			result[str(key)] = item
	return result


func _on_rank_up(_new_rank: int) -> void:
	request_autosave.call_deferred(&"rank_up")


func _on_mission_completed(_mission_id: StringName) -> void:
	request_autosave.call_deferred(&"mission_end")


## Converts a Variant (e.g. a JSON number) to int without an unsafe call.
static func _to_int(value: Variant) -> int:
	return type_convert(value, TYPE_INT)


## Converts a Variant to float without an unsafe call.
static func _to_float(value: Variant) -> float:
	return type_convert(value, TYPE_FLOAT)


## Converts a Variant to bool without an unsafe call.
static func _to_bool(value: Variant) -> bool:
	return type_convert(value, TYPE_BOOL)
