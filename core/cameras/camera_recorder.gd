class_name CameraRecorder
extends RefCounted
## The recording of the camera room (partD, partE 5.3, partF §13): not video but data. What happened near a camera
## while the player was around is kept as tracks (place five times a second); for every other hour the picture is made
## again from a number that belongs to the camera and the hour, so the same moment always looks the same.
## Missions and crimes plant scenes that stay to be found. Everything older than a game day is forgotten.

## The player looked at the moment of a planted scene.
signal scene_seen(scene_id: StringName, camera_id: StringName)

const KIND_CAR: StringName = &"car"
const KIND_PERSON: StringName = &"person"
const HOURS_KEPT: float = 24.0
const REAL_S_PER_HOUR: float = 120.0
const FLOATS_PER_POINT: int = 2
const PRUNE_EVERY: int = 50
const MAX_TRACKS: int = 1500
const MAX_POINTS: int = 2000
## Two samples further apart than this are two visits.
const GAP_TICKS: int = 5
const COVER_GAP_H: float = 0.05
const CARS_BY_DAY: int = 16
const CARS_BY_NIGHT: int = 6
const PEOPLE_BY_DAY: int = 11
const PEOPLE_BY_NIGHT: int = 3
const DAY_FROM_H: float = 6.0
const DAY_TO_H: float = 20.0
const CAR_SPEED: Vector2 = Vector2(7.5, 12.5)
const WALK_SPEED: Vector2 = Vector2(1.1, 1.6)
const SEEN_WINDOW_H: float = 0.05
const BACKGROUND_REACH: float = 60.0


class Track:
	var camera_id: StringName = &""
	var kind: StringName = KIND_CAR
	var who: StringName = &""
	var look: int = 0
	var plate: String = ""
	var first_tick: int = 0
	var points: PackedFloat32Array = PackedFloat32Array()

	func get_last_tick() -> int:
		return first_tick + floori(float(points.size()) / float(FLOATS_PER_POINT)) - 1


var tracks: Array[Track] = []
## Moments worth a mark on the time line: {"camera_id", "h", "text_key", "scene"}.
var marks: Array[Dictionary] = []
## Planted scenes: id -> {"camera_id", "h", "entries", "text_key", "seen"}.
var scenes: Dictionary[StringName, Dictionary] = {}
## camera id -> Array[Vector2]: hours (from, to) when the real street was loaded there.
var covered: Dictionary[StringName, Array] = {}
## How much is kept now, in game hours (a day with the room, half a real minute without).
var keep_h: float = 30.0 / REAL_S_PER_HOUR

var _open: Dictionary[String, Track] = {}
var _since_prune: int = 0
var _cache_key: String = ""
var _cache: Array[Dictionary] = []


static func tick_of(hours: float) -> int:
	return roundi(hours * REAL_S_PER_HOUR * CameraSystem.settings.sample_hz)


static func hours_of(tick: int) -> float:
	return float(tick) / (REAL_S_PER_HOUR * CameraSystem.settings.sample_hz)


## Writes one moment: [param things] are {"kind", "who", "look", "plate", "pos"} of everything in the loaded street,
## [param cameras] the working cameras whose street is loaded.
func record(now_h: float, things: Array[Dictionary], cameras: Array[StringName]) -> void:
	var tick: int = tick_of(now_h)
	for camera_id: StringName in cameras:
		_cover(camera_id, now_h)
		var eye: Vector3 = CameraSystem.get_point_position(camera_id)
		for thing: Dictionary in things:
			var at: Vector3 = thing["pos"]
			if at.distance_squared_to(eye) > Constants.CAMERA_FAR_M * Constants.CAMERA_FAR_M:
				continue
			_add_point("%s|%s" % [camera_id, thing["who"]], camera_id, thing, tick, at)
	_since_prune += 1
	if _since_prune >= PRUNE_EVERY:
		_since_prune = 0
		prune(now_h)


func _add_point(key: String, camera_id: StringName, thing: Dictionary, tick: int, at: Vector3) -> void:
	var track: Track = _open.get(key)
	if track != null:
		var missing: int = tick - track.get_last_tick()
		if missing <= 0:
			return
		if missing > GAP_TICKS or track.points.size() >= MAX_POINTS:
			track = null
		else:
			for step: int in missing - 1:
				track.points.append_array(track.points.slice(track.points.size() - FLOATS_PER_POINT))
	if track == null:
		track = Track.new()
		track.camera_id = camera_id
		track.kind = thing["kind"]
		track.who = StringName(str(thing["who"]))
		track.look = int(thing.get("look", 0))
		track.plate = str(thing.get("plate", ""))
		track.first_tick = tick
		tracks.append(track)
		_open[key] = track
	track.points.append(at.x)
	track.points.append(at.z)


func _cover(camera_id: StringName, now_h: float) -> void:
	if not covered.has(camera_id):
		covered[camera_id] = []
	var list: Array = covered[camera_id]
	if not list.is_empty() and now_h - (list[-1] as Vector2).y < COVER_GAP_H and now_h >= (list[-1] as Vector2).y:
		list[-1] = Vector2((list[-1] as Vector2).x, now_h)
	else:
		list.append(Vector2(now_h, now_h))


func is_covered(camera_id: StringName, at_h: float) -> bool:
	for span: Vector2 in covered.get(camera_id, []):
		if at_h >= span.x and at_h <= span.y:
			return true
	return false


## Forgets what is older than the kept time.
func prune(now_h: float) -> void:
	var oldest: int = tick_of(now_h - keep_h)
	tracks.assign(tracks.filter(func(track: Track) -> bool: return track.get_last_tick() >= oldest))
	if tracks.size() > MAX_TRACKS:
		tracks.assign(tracks.slice(tracks.size() - MAX_TRACKS))
	for key: String in _open.keys():
		if tick_of(now_h) - _open[key].get_last_tick() > GAP_TICKS:
			_open.erase(key)
	for camera_id: StringName in covered.keys():
		covered[camera_id] = covered[camera_id].filter(func(span: Vector2) -> bool: return span.y >= now_h - keep_h)
	marks.assign(marks.filter(func(mark: Dictionary) -> bool: return float(mark["h"]) >= now_h - HOURS_KEPT))
	for id: StringName in scenes.keys():
		if float(scenes[id]["h"]) < now_h - HOURS_KEPT and not bool(scenes[id].get("keep", false)):
			scenes.erase(id)


# --- what the picture shows ------------------------------------------------------------------------------

## Everything in the picture of [param camera_id] at [param at_h]: {"kind", "who", "look", "plate", "pos", "yaw",
## "speed", "scene"}.
func get_entities(camera_id: StringName, at_h: float) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if is_covered(camera_id, at_h):
		var tick: int = tick_of(at_h)
		for track: Track in tracks:
			if track.camera_id == camera_id and tick >= track.first_tick and tick <= track.get_last_tick():
				result.append(_track_entity(track, tick))
	else:
		result = _background(camera_id, at_h)
	for id: StringName in scenes:
		if scenes[id]["camera_id"] == camera_id:
			_add_scene_entities(result, id, at_h)
	return result


func _track_entity(track: Track, tick: int) -> Dictionary:
	var at: Vector3 = _point(track, tick)
	var before: Vector3 = _point(track, maxi(tick - 2, track.first_tick))
	var after: Vector3 = _point(track, mini(tick + 2, track.get_last_tick()))
	var way: Vector3 = after - before
	return {"kind": track.kind, "who": track.who, "look": track.look, "plate": track.plate, "pos": at, "yaw": _yaw(way),
		"speed": way.length() / 4.0 * CameraSystem.settings.sample_hz, "scene": &""}


static func _point(track: Track, tick: int) -> Vector3:
	var index: int = (tick - track.first_tick) * FLOATS_PER_POINT
	return Vector3(track.points[index], 0.0, track.points[index + 1])


static func _yaw(way: Vector3) -> float:
	return atan2(-way.x, -way.z) if way.length_squared() > 0.0001 else 0.0


## The street of an hour nobody recorded: always the same for the same camera and hour.
func _background(camera_id: StringName, at_h: float) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for slot: int in [floori(at_h) - 1, floori(at_h)]:
		for plan: Dictionary in _get_plan(camera_id, slot):
			var gone_s: float = (at_h - float(slot)) * REAL_S_PER_HOUR - float(plan["start_s"])
			var way: float = gone_s * float(plan["speed"])
			var path: PackedVector3Array = plan["path"]
			var length: float = path[0].distance_to(path[1])
			if gone_s < 0.0 or way > length:
				continue
			var kind: StringName = plan["kind"]
			var limit: int = Constants.CAMERA_BUBBLE_MOVING_CARS if kind == KIND_CAR else Constants.CAMERA_BUBBLE_MOVING_PEDESTRIANS
			if result.filter(func(e: Dictionary) -> bool: return e["kind"] == kind).size() >= limit:
				continue
			var dir: Vector3 = (path[1] - path[0]) / length
			result.append({"kind": kind, "who": plan["who"], "look": plan["look"], "plate": plan["plate"],
				"pos": path[0] + dir * way + dir.cross(Vector3.UP) * float(plan["side"]), "yaw": _yaw(dir), "speed": plan["speed"], "scene": &""})
	return result


func _get_plan(camera_id: StringName, slot: int) -> Array[Dictionary]:
	var key: String = "%s|%d" % [camera_id, slot]
	if key == _cache_key:
		return _cache
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(key)
	var hour: float = float(posmod(slot, 24))
	var by_day: bool = hour >= DAY_FROM_H and hour < DAY_TO_H
	var paths: Dictionary = CameraSites.get_paths(camera_id)
	var plan: Array[Dictionary] = []
	for index: int in rng.randi_range(CARS_BY_DAY - 4, CARS_BY_DAY + 4) if by_day else rng.randi_range(CARS_BY_NIGHT - 2, CARS_BY_NIGHT + 2):
		plan.append(_make_mover(rng, KIND_CAR, paths["cars"], "%s_car_%d" % [key, index], CAR_SPEED))
	for index: int in rng.randi_range(PEOPLE_BY_DAY - 3, PEOPLE_BY_DAY + 3) if by_day else rng.randi_range(PEOPLE_BY_NIGHT - 2, PEOPLE_BY_NIGHT + 1):
		plan.append(_make_mover(rng, KIND_PERSON, paths["walks"], "%s_man_%d" % [key, index], WALK_SPEED))
	_cache_key = key
	_cache = plan
	return plan


## The nearest streets get most of the traffic; a walker starts already on his way so that the picture is never empty.
func _make_mover(rng: RandomNumberGenerator, kind: StringName, paths: Array, who: String, speeds: Vector2) -> Dictionary:
	var pick: int = mini(rng.randi_range(0, paths.size() - 1), rng.randi_range(0, paths.size() - 1))
	var path: PackedVector3Array = paths[pick]
	var speed: float = rng.randf_range(speeds.x, speeds.y)
	if kind == KIND_PERSON:
		path = _near_middle(path)
	return {"kind": kind, "who": StringName(who), "look": rng.randi_range(1, 1000000), "plate": PlateLookup.make_plate(rng) if kind == KIND_CAR else "",
		"start_s": rng.randf_range(0.0, REAL_S_PER_HOUR), "speed": speed, "path": path, "side": rng.randf_range(-0.6, 0.6) if kind == KIND_PERSON else 0.0}


# --- planted scenes and marks ----------------------------------------------------------------------------

## Plants something to be found on a recording. [param entries]: Array of {"kind", "look", "plate" (cars),
## "path" (Array[Vector3] in the world) or "lane" (index in CameraSites), "delay_s", "speed", "stop_s"}.
## [param text_key] = the mark on the time line once it was seen. [param keep] = it stays longer than a day.
func plant_scene(scene_id: StringName, camera_id: StringName, at_h: float, entries: Array[Dictionary], text_key: String = "", keep: bool = false) -> void:
	scenes[scene_id] = {"camera_id": camera_id, "h": at_h, "entries": entries, "text_key": text_key, "seen": false, "keep": keep}


func remove_scene(scene_id: StringName) -> void:
	scenes.erase(scene_id)


func _add_scene_entities(result: Array[Dictionary], scene_id: StringName, at_h: float) -> void:
	var scene: Dictionary = scenes[scene_id]
	for index: int in (scene["entries"] as Array).size():
		var entry: Dictionary = scene["entries"][index]
		var kind: StringName = StringName(str(entry["kind"]))
		var path: PackedVector3Array = _scene_path(entry, kind, scene["camera_id"])
		var gone_s: float = (at_h - float(scene["h"])) * REAL_S_PER_HOUR - float(entry.get("delay_s", 0.0))
		var speed: float = float(entry.get("speed", CAR_SPEED.x if kind == KIND_CAR else WALK_SPEED.y))
		var spot: Dictionary = _along(path, gone_s, speed, float(entry.get("stop_s", 0.0)))
		if spot.is_empty():
			continue
		result.append({"kind": kind, "who": StringName(str(entry.get("who", "%s_%d" % [scene_id, index]))), "look": int(entry.get("look", hash(scene_id) + index)),
			"plate": str(entry.get("plate", "")), "pos": spot["pos"], "yaw": spot["yaw"], "speed": spot["speed"], "scene": scene_id})


static func _scene_path(entry: Dictionary, kind: StringName, camera_id: StringName) -> PackedVector3Array:
	var points: PackedVector3Array = PackedVector3Array()
	if entry.has("path"):
		for point: Variant in entry["path"]:
			points.append(point as Vector3)
		return points
	var lanes: Array = CameraSites.get_paths(camera_id)["cars" if kind == KIND_CAR else "walks"]
	return lanes[int(entry.get("lane", 0)) % lanes.size()] if kind == KIND_CAR else _near_middle(lanes[int(entry.get("lane", 0)) % lanes.size()])


## The part of a pavement that the picture shows: a man does not walk three streets to get into it.
static func _near_middle(path: PackedVector3Array) -> PackedVector3Array:
	var middle: Vector3 = (path[0] + path[1]) * 0.5
	var dir: Vector3 = (path[1] - path[0]).normalized()
	var half: float = minf(BACKGROUND_REACH, path[0].distance_to(path[1]) * 0.5)
	return PackedVector3Array([middle - dir * half, middle + dir * half])


## Place on a path after [param gone_s] seconds; [param stop_s] = how long it stands in the middle of the way.
static func _along(path: PackedVector3Array, gone_s: float, speed: float, stop_s: float) -> Dictionary:
	if path.is_empty() or gone_s < 0.0:
		return {}
	var total: float = 0.0
	for index: int in path.size() - 1:
		total += path[index].distance_to(path[index + 1])
	var half_s: float = total * 0.5 / maxf(speed, 0.01)
	var moving: bool = path.size() > 1
	if stop_s > 0.0 and gone_s > half_s:
		moving = moving and gone_s > half_s + stop_s
		gone_s = maxf(gone_s - stop_s, half_s)
	var left: float = gone_s * speed
	if left > total and path.size() > 1:
		return {}
	for index: int in path.size() - 1:
		var step: float = path[index].distance_to(path[index + 1])
		if left <= step and step > 0.0:
			var dir: Vector3 = (path[index + 1] - path[index]) / step
			return {"pos": path[index] + dir * left, "yaw": _yaw(dir), "speed": speed if moving else 0.0}
		left -= step
	return {"pos": path[0], "yaw": 0.0, "speed": 0.0} if gone_s <= maxf(stop_s, REAL_S_PER_HOUR * 0.25) else {}


## The player watches [param camera_id] at [param at_h] of the recording. Returns the scenes found just now.
func look_at_moment(camera_id: StringName, at_h: float) -> Array[StringName]:
	var found: Array[StringName] = []
	for id: StringName in scenes:
		var scene: Dictionary = scenes[id]
		if scene["camera_id"] != camera_id or bool(scene["seen"]) or absf(at_h - float(scene["h"]) - SEEN_WINDOW_H * 0.5) > SEEN_WINDOW_H:
			continue
		scene["seen"] = true
		found.append(id)
		if str(scene["text_key"]) != "":
			add_mark(camera_id, float(scene["h"]), str(scene["text_key"]), id)
	for id: StringName in found:
		scene_seen.emit(id, camera_id)
	return found


## Puts a mark on the time line of a camera (a crime was reported, a plate was found).
func add_mark(camera_id: StringName, at_h: float, text_key: String, scene_id: StringName = &"") -> void:
	marks.append({"camera_id": camera_id, "h": at_h, "text_key": text_key, "scene": scene_id})


func get_marks(camera_id: StringName) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for mark: Dictionary in marks:
		if mark["camera_id"] == camera_id:
			result.append(mark)
	return result


# --- following somebody through the recording ------------------------------------------------------------

## Where [param who] was seen, oldest first: {"camera_id", "from_h", "to_h"}.
func find_appearances(who: StringName) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for track: Track in tracks:
		if track.who == who:
			result.append({"camera_id": track.camera_id, "from_h": hours_of(track.first_tick), "to_h": hours_of(track.get_last_tick())})
	for id: StringName in scenes:
		for entry: Dictionary in scenes[id]["entries"]:
			if StringName(str(entry.get("who", ""))) == who:
				var from_h: float = float(scenes[id]["h"]) + float(entry.get("delay_s", 0.0)) / REAL_S_PER_HOUR
				var path: PackedVector3Array = _scene_path(entry, StringName(str(entry["kind"])), scenes[id]["camera_id"])
				var length: float = 0.0
				for index: int in path.size() - 1:
					length += path[index].distance_to(path[index + 1])
				var seconds: float = length / float(entry.get("speed", WALK_SPEED.y)) + float(entry.get("stop_s", 0.0))
				result.append({"camera_id": scenes[id]["camera_id"], "from_h": from_h, "to_h": from_h + seconds / REAL_S_PER_HOUR})
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["from_h"]) < float(b["from_h"]))
	return result


## The next place of [param who] after [param at_h] ([param back] = where he came from), or {}.
func find_next(who: StringName, camera_id: StringName, at_h: float, back: bool) -> Dictionary:
	var best: Dictionary = {}
	for place: Dictionary in find_appearances(who):
		if place["camera_id"] == camera_id and float(place["from_h"]) <= at_h + 0.01 and float(place["to_h"]) >= at_h - 0.01:
			continue
		if back and float(place["to_h"]) <= at_h + 0.02:
			best = place
		elif not back and best.is_empty() and float(place["to_h"]) > at_h:
			best = place
	return best


# --- clips and saving ------------------------------------------------------------------------------------

## The pictures of [param seconds] around [param middle_h] as data (one row per sample).
func make_frames(camera_id: StringName, from_h: float, seconds: float) -> Array[Array]:
	var frames: Array[Array] = []
	var count: int = roundi(seconds * CameraSystem.settings.sample_hz)
	for index: int in count + 1:
		var frame: Array = []
		for entity: Dictionary in get_entities(camera_id, from_h + float(index) / (CameraSystem.settings.sample_hz * REAL_S_PER_HOUR)):
			var at: Vector3 = entity["pos"]
			frame.append([String(entity["kind"]), String(entity["who"]), entity["look"], entity["plate"], snappedf(at.x, 0.01), snappedf(at.z, 0.01), snappedf(entity["yaw"], 0.01), snappedf(entity["speed"], 0.1)])
		frames.append(frame)
	return frames


## Turns a saved row back into an entity.
static func read_row(row: Array) -> Dictionary:
	return {"kind": StringName(str(row[0])), "who": StringName(str(row[1])), "look": StationData.i(row[2]), "plate": str(row[3]),
		"pos": Vector3(StationData.f(row[4]), 0.0, StationData.f(row[5])), "yaw": StationData.f(row[6]), "speed": StationData.f(row[7]), "scene": &""}


func clear() -> void:
	tracks.clear()
	marks.clear()
	scenes.clear()
	covered.clear()
	_open.clear()
	_cache_key = ""


## Only the time-line marks are kept in a save; the recording itself is not (CLAUDE.md §7.9).
func get_state() -> Dictionary:
	var rows: Array = []
	for mark: Dictionary in marks:
		rows.append({"camera_id": String(mark["camera_id"]), "h": mark["h"], "text_key": mark["text_key"]})
	return {"marks": rows}


func apply_state(state: Dictionary) -> void:
	clear()
	for row: Variant in StationData.list(state.get("marks", [])):
		var mark: Dictionary = StationData.dict(row)
		add_mark(StringName(str(mark["camera_id"])), StationData.f(mark["h"]), str(mark["text_key"]))
