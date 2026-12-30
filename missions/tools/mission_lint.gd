class_name MissionLint
extends RefCounted
## Finds the mistakes of a mission script before anybody plays it: texts without Hebrew, lines and steps that do not
## exist, places nobody defined, targets that are not in the cast, people inside walls. Used by tests/unit
## (test_mission_scripts.gd) and by the author's tool missions/tools/lint.gd.

## Step types whose target has to be in the cast (or among the people of the world).
const NEEDS_CAST: Array[StringName] = [&"chase_foot", &"chase_vehicle", &"arrest", &"raid", &"neutralize", &"observe", &"collect",
	&"photo", &"listen", &"tail_foot", &"tail_vehicle", &"evacuate", &"escort", &"interact", &"talk", &"boat_chase", &"boat_rescue"]
const NEEDS_PLACE: Array[StringName] = [&"go_to", &"stealth", &"drive_to", &"escort", &"boat_to"]
const WORLD_PEOPLE: Array[StringName] = [&"rafi", &"meir", &"raam", &"buddy", &"shalom", &"dispatch", &"player", &"police_car"]
const WORLD_POINTS: Array[StringName] = [&"weapons_locker", &"monitor_chair"]
const LOCATION_PREFIX: String = "loc_"
const MAX_HINT_LETTERS: int = 80
const MAX_LINE_LETTERS: int = 130
const UNDERGROUND_M: float = -15.0
const PEOPLE_KINDS: Array[StringName] = [CastEntry.PERSON, CastEntry.KID, CastEntry.GUARD, CastEntry.SUSPECT]


## Everything that can be checked without a world. Empty = fine.
static func check(id: StringName) -> Array[String]:
	var script: MissionScript = MissionManager.create_script_for(id)
	if script == null:
		return ["%s: no script res://missions/story/%s.gd, or it does not compile" % [id, id]]
	var data: MissionData = MissionManager.load_mission(id)
	if data == null:
		return ["%s: define() gives no data (end it with return b.done())" % id]
	return check_script(id, script, data)


## The checks on a script and its data (tests give their own).
static func check_script(id: StringName, script: MissionScript, data: MissionData) -> Array[String]:
	var found: Array[String] = []
	var say: Callable = func(text: String) -> void: found.append("%s: %s" % [id, text])
	var step_ids: Array[StringName] = []
	for step: MissionStep in data.steps:
		step_ids.append(step.id)
	var cast: Array[CastEntry] = script.cast()
	_check_file(data, say)
	_check_steps(data, cast, step_ids, say)
	_check_cast(data, cast, step_ids, say)
	_check_shots(data, script, cast, say)
	return found


# --- The mission file ------------------------------------------------------------------------------------------------------

static func _check_file(data: MissionData, say: Callable) -> void:
	if data.steps.is_empty():
		say.call("no steps")
	if data.get_mandatory_objectives().is_empty():
		say.call("no goal(): the player sees no objective")
	if data.xp_reward <= 0:
		say.call("no reward(xp, money)")
	for key: String in [data.title_key, data.place_key, data.time_key, data.source_key, data.team_key, data.unlock_text_key]:
		_text(key, say)
	for objective: MissionObjective in data.objectives:
		_text(objective.text_key, say)
		if not objective.mandatory and objective.complete_event == &"" and objective.fail_event == &"" and not _is_completed_by_step(data, objective.id):
			say.call("bonus %s is never done: give it done_when(), kept_unless(), a step with fast() or completes()" % objective.id)
	for dialogue_id: StringName in [data.intro_dialogue, data.outro_dialogue, StringName(str(data.offer.get("dialogue", "")))]:
		_dialogue(dialogue_id, say)
	var place_id: StringName = data.offer.get("place", &"") as StringName
	if place_id != &"":
		_place(data, place_id, "the offer", say)


static func _is_completed_by_step(data: MissionData, objective_id: StringName) -> bool:
	for step: MissionStep in data.steps:
		if step.fast_objective_id == objective_id or step.complete_objective_on_end == objective_id:
			return true
	return false


# --- Steps --------------------------------------------------------------------------------------------------------------------

static func _check_steps(data: MissionData, cast: Array[CastEntry], step_ids: Array[StringName], say: Callable) -> void:
	for step: MissionStep in data.steps:
		var name: String = "step %s" % step.id
		if not MissionManager.STEP_SCRIPTS.has(step.step_type):
			say.call("%s: unknown type %s" % [name, step.step_type])
		if step.objective_id != &"" and data.get_objective(step.objective_id) == null:
			say.call("%s: goal %s does not exist (b.goal(&\"%s\"))" % [name, step.objective_id, step.objective_id])
		if step.step_type != &"choice" and step.step_type != &"scene":
			_text(step.hint_key, say)
			if tr_of(step.hint_key).length() > MAX_HINT_LETTERS:
				say.call("%s: the hint is longer than %d letters" % [name, MAX_HINT_LETTERS])
		_text(step.choice_text_key, say)
		for answer: Dictionary in step.answers:
			_text(str(answer["text_key"]), say)
			_step(answer.get("step", &"") as StringName, step_ids, name, say)
		for dialogue_id: StringName in [step.dialogue_start, step.dialogue_end, step.dialogue_id, step.choice_yes_dialogue, step.choice_no_dialogue]:
			_dialogue(dialogue_id, say)
		if step.step_type == &"talk" and step.dialogue_id == &"":
			say.call("%s: nothing is said (no dialogue %s in data/dialogues/)" % [name, step.id])
		for target: StringName in [step.next_step, step.fail_step]:
			_step(target, step_ids, name, say)
		for jump: Dictionary in step.jumps:
			_step(jump["step"] as StringName, step_ids, name, say)
		_text(step.fail_reason_key, say)
		_text(step.score_key, say)
		if step.fast_objective_id != &"" and data.get_objective(step.fast_objective_id) == null:
			say.call("%s: fast() names the bonus %s, which does not exist" % [name, step.fast_objective_id])
		if NEEDS_PLACE.has(step.step_type) and step.location_id == &"":
			say.call("%s: no place" % name)
		if step.location_id != &"":
			_place(data, step.location_id, name, say)
		if step.marker != &"" and step.marker != &"none" and not _in_cast(cast, step.marker):
			_place(data, step.marker, "the marker of %s" % name, say)
		for place_id: Variant in step.params.get("route", []) as Array:
			_place(data, StringName(str(place_id)), name, say)
		if NEEDS_CAST.has(step.step_type) and step.target_id != &"" and not WORLD_PEOPLE.has(step.target_id) and not _targets(cast, step, data):
			say.call("%s: nobody called %s... is on stage in this step" % [name, step.target_id])


static func _step(step_id: StringName, step_ids: Array[StringName], where: String, say: Callable) -> void:
	if step_id != &"" and step_id != &"end" and not step_ids.has(step_id):
		say.call("%s leads to the step %s, which does not exist" % [where, step_id])


## True when enough cast members (or things somebody carries) with this prefix are on stage in this step.
static func _targets(cast: Array[CastEntry], step: MissionStep, data: MissionData) -> bool:
	var index: int = data.find_step(step.id)
	var count: int = 0
	for entry: CastEntry in cast:
		var is_on: bool = bool(entry.params.get("on_call", false))
		if not is_on and not entry.only_steps.is_empty():
			is_on = entry.only_steps.has(step.id)
		elif not is_on:
			is_on = index >= (data.find_step(entry.from_step) if entry.from_step != &"" else 0) \
					and index <= (data.find_step(entry.to_step) if entry.to_step != &"" else data.steps.size() - 1)
		if not is_on:
			continue
		if String(entry.id).begins_with(String(step.target_id)) and entry.kind != CastEntry.PROP:
			count += 1
		if String(entry.params.get("driver", "")).begins_with(String(step.target_id)) and entry.params.has("driver"):
			count += 1
		for item: Variant in entry.params.get("items", []) as Array:
			if str(item).begins_with(String(step.target_id)):
				count += 1
	if count == 0 and WORLD_POINTS.has(step.target_id):
		return true
	return count >= (1 if step.step_type in [&"evacuate", &"interact"] else maxi(step.count, 1))


static func _in_cast(cast: Array[CastEntry], id: StringName) -> bool:
	if WORLD_PEOPLE.has(id):
		return true
	return cast.any(func(entry: CastEntry) -> bool: return entry.id == id or StringName(str(entry.params.get("driver", ""))) == id)


# --- Cast ---------------------------------------------------------------------------------------------------------------------------

static func _check_cast(data: MissionData, cast: Array[CastEntry], step_ids: Array[StringName], say: Callable) -> void:
	var seen: Dictionary[StringName, bool] = {}
	for entry: CastEntry in cast:
		var name: String = "cast %s" % entry.id
		if seen.has(entry.id):
			say.call("%s exists twice" % name)
		seen[entry.id] = true
		for step_id: StringName in [entry.from_step, entry.to_step] + entry.only_steps:
			_step(step_id, step_ids, name, say)
		if entry.place != &"":
			_place(data, entry.place, name, say)
		for key: String in ["route", "path", "car_route", "stops", "look_at"]:
			if not entry.params.has(key):
				continue
			var list: Array = entry.params[key] as Array if entry.params[key] is Array else [entry.params[key]]
			for item: Variant in list:
				var place_id: StringName = StringName(str(item).trim_prefix("^"))
				if key == "look_at" and _in_cast(cast, place_id):
					continue
				_place(data, place_id, name, say)
		if entry.params.has("prompt"):
			_text(str(entry.params["prompt"]), say)
		for key: String in ["dialogue", "idle_dialogue"]:
			_dialogue(StringName(str(entry.params.get(key, ""))), say)
		if entry.kind in PEOPLE_KINDS and entry.model != &"" and not CharacterCatalog.has(entry.model):
			say.call("%s: no character %s in data/characters/people.json" % [name, entry.model])
		if entry.kind in [CastEntry.PROP, CastEntry.ITEM] and not StageProps.has(entry.model):
			say.call("%s: no prop model %s in missions/stage/stage_props.gd" % [name, entry.model])
		if entry.kind == CastEntry.KID and bool(entry.params.get("armed", false)):
			say.call("%s: a boy never has a weapon" % name)
		if entry.kind in [CastEntry.SUSPECT, CastEntry.GUARD] and CharacterCatalog.is_boy(entry.model):
			say.call("%s: a boy is never a suspect" % name)


static func _check_shots(data: MissionData, script: MissionScript, cast: Array[CastEntry], say: Callable) -> void:
	for step: MissionStep in data.steps:
		if step.step_type != &"scene":
			continue
		var list: Array[SceneShot] = script.shots(step.target_id)
		if list.is_empty():
			say.call("step %s: shots(&\"%s\") gives no pictures" % [step.id, step.target_id])
		for shot: SceneShot in list:
			for id: StringName in [shot.from_place, shot.look_place]:
				if not _in_cast(cast, id):
					_place(data, id, "a shot of %s" % step.id, say)
			_dialogue(shot.dialogue_id, say)
			_text(shot.title_key, say)
			_text(shot.subtitle_key, say)
			if shot.camera_id != &"" and CameraSystem.get_point(shot.camera_id) == null:
				say.call("a shot of %s: no street camera %s in data/cameras" % [step.id, shot.camera_id])


# --- Texts and places ------------------------------------------------------------------------------------------------------------------

static func tr_of(key: String) -> String:
	return String(TranslationServer.translate(key))


static func _text(key: String, say: Callable) -> void:
	if not key.is_empty() and tr_of(key) == key:
		say.call("no text for %s (localization/parts/, then merge_strings.py and --import)" % key)


static func _dialogue(dialogue_id: StringName, say: Callable) -> void:
	if dialogue_id == &"":
		return
	if not RadioSystem.dialogue_db.has_dialogue(dialogue_id):
		say.call("no dialogue %s in data/dialogues.csv or data/dialogues/" % dialogue_id)
		return
	for row: Variant in RadioSystem.dialogue_db.dialogues[dialogue_id] as Array:
		var key: String = str((row as Dictionary)["text_key"])
		_text(key, say)
		if tr_of(key).length() > MAX_LINE_LETTERS:
			say.call("the line %s has more than %d letters: make two of it" % [key, MAX_LINE_LETTERS])


## A place of the mission, or a world location (those are checked with the world).
static func _place(data: MissionData, place_id: StringName, where: String, say: Callable) -> void:
	if not data.places.has(place_id) and not String(place_id).begins_with(LOCATION_PREFIX):
		say.call("%s: the place %s is not in places()" % [where, place_id])


# --- With the built world ------------------------------------------------------------------------------------------------------------------

## Buildings that stand while the mission runs.
static func get_landmarks(id: StringName) -> Array[StringName]:
	var data: MissionData = MissionManager.load_mission(id)
	return data.landmarks if data != null else [] as Array[StringName]


## Checks in a running GameWorld: every place can be found, people stand on a floor and not inside a wall. Call it after a few
## physics frames.
static func check_world(id: StringName, world: Node3D) -> Array[String]:
	var found: Array[String] = []
	var script: MissionScript = MissionManager.create_script_for(id)
	var data: MissionData = MissionManager.load_mission(id)
	if script == null or data == null:
		return found
	var locate: Callable = func(location_id: StringName) -> Variant:
		return world.call(&"get_location", location_id) if bool(world.call(&"has_location", location_id)) else null
	for place_id: StringName in data.places.keys():
		if (data.places[place_id] as MissionPlace).resolve(locate) == null:
			found.append("%s: the place %s: no such location in the world, and no or_at()" % [id, place_id])
	var grid: WalkGrid = WalkGrid.new(world.get_world_3d().direct_space_state)
	for entry: CastEntry in script.cast():
		if not entry.kind in PEOPLE_KINDS or entry.place == &"" or not entry.is_condition_met({}, Callable(world, &"has_location")):
			continue
		var at: Variant = null
		if data.places.has(entry.place):
			at = (data.places[entry.place] as MissionPlace).resolve(locate)
		elif bool(world.call(&"has_location", entry.place)):
			at = world.call(&"get_location", entry.place)
		if at == null:
			found.append("%s: cast %s: no location %s in the world" % [id, entry.id, entry.place])
			continue
		var spot: Transform3D = at as Transform3D
		var turned: Basis = spot.basis * Basis(Vector3.UP, deg_to_rad(entry.yaw_degrees))
		var point: Vector3 = spot.origin + turned * entry.offset
		# Sitting people have a chair; places far under the ground are small sets with their own floor.
		if (entry.params.get("pose", &"") as StringName) != &"sit" and point.y > UNDERGROUND_M and not grid.is_free_at(point):
			found.append("%s: cast %s stands inside something at %s" % [id, entry.id, point.snappedf(0.1)])
	return found
