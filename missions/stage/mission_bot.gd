class_name MissionBot
extends Node
## Plays a mission by itself with the real controls (docs/build/MISSIONS.md, "the bot"): walks with the Input actions,
## presses E / F / G, marks with T through the binoculars, takes photos with Z, gives radio orders, answers questions,
## solves the small games, drives. Long ways are shortened: he is put about 25 m before the target. For every step it
## asks MissionScript.autoplay() first; when that returns false it does the step type's own thing, again and again until
## the step ends or STEP_LIMIT_S passed. finished(report) tells how it went.
## Every function here is a coroutine (await it) and returns early when the step is over.

## { "ok": bool, "mission": StringName, "step": StringName, "reason": String, "seconds": float, "helped": int }
signal finished(report: Dictionary)

## Things lie up to so high above the floor.
const ROUTE_AHEAD_M: float = 6.0
const BACK_OFF_TRIES: int = 3
const BACK_OFF_S: float = 1.3
const FURNITURE_M: float = 1.8
const STEP_LIMIT_S: float = 240.0
const SHORTEN_FROM_M: float = 42.0
const SHORTEN_TO_M: float = 25.0
const REACH_M: float = 1.1
const STUCK_S: float = 4.0
const SEARCH_EVERY_S: float = 0.8
const PROBE_M: float = 0.3
const TRACE_S: float = 5.0
const FLOOR_M: float = 2.4
const LADDERS_GROUP: StringName = &"landmark_ladders"
const LADDER_M: float = 45.0
const LADDER_S: float = 20.0
const COURSE_REACH_M: float = 1.4
const EDGE_M: float = 0.75
const STUCK_JUMP_S: float = 1.2
const REPEAT_S: float = 1.0
const TACKLE_M: float = 1.9
const CUFF_M: float = 1.0
const SHOUT_M: float = 13.0
const CHASE_HELP_S: float = 9.0
const CHASE_BEHIND_M: float = 5.0
const DRIVE_NEAR_M: float = 38.0
const RING: int = 16
const DOOR_M: float = 1.5
const DOOR_S: float = 0.7
const MOVE_ACTIONS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right", &"sprint", &"interact",
	&"takedown_cuff", &"shout", &"jump", &"mark", &"evidence_camera", &"binoculars", &"fire", &"aim"]

var world: GameWorld = null
var stage: MissionStage = null
var player: PlayerController = null
var is_playing: bool = false
## Radio and dialogue lines end at once.
var skip_lines: bool = true
## Do not tackle a running suspect before he is this far from where he started (pictures).
var hold_tackle_m: float = 0.0
## How long he looks at each picture of a cut-scene.
var scene_shot_s: float = 0.4
## How often he had to be helped over an obstacle.
var helped: int = 0
## How often he fell from a course and climbed up again (run_course).
var falls: int = 0
## What he answers in ask() steps: step id -> answer id (default the first), and in yes_no() steps: step id -> bool.
var answers: Dictionary = {}
## The way through the mission that is tried (MissionScript.variants()), &"" = the normal one.
var variant: StringName = &""
## So many failures are fine: he goes back to the checkpoint and tries again.
var may_fail: int = 0
var report: Dictionary = {}
## Prints what he does.
var verbose: bool = false

var _mission_id: StringName = &""
var _step_index: int = -1
var _step_s: float = 0.0
var _total_s: float = 0.0
var _probe: SphereShape3D = SphereShape3D.new()
var _search_s: float = 0.0
var _way: PackedVector3Array = PackedVector3Array()
var _is_stopped: bool = false
var _last_trace: String = ""


func _ready() -> void:
	world = get_tree().get_first_node_in_group(GameWorld.GROUP) as GameWorld
	stage = get_tree().get_first_node_in_group(MissionStage.GROUP) as MissionStage
	player = world.player if world != null else null
	process_physics_priority = -50
	_probe.radius = PROBE_M


## Starts a mission (when it does not run yet) and plays it to its end.
func play(mission_id: StringName) -> void:
	_mission_id = mission_id
	is_playing = true
	_is_stopped = false
	_run()


## Lets go of the keys and stops.
func stop() -> void:
	_is_stopped = true
	is_playing = false
	release_all()


func _exit_tree() -> void:
	release_all()


func release_all() -> void:
	for action: StringName in MOVE_ACTIONS:
		if Input.is_action_pressed(action):
			Input.action_release(action)


func _physics_process(delta: float) -> void:
	if not is_playing:
		return
	_step_s += delta
	_total_s += delta
	if skip_lines and RadioSystem.is_busy():
		RadioSystem.skip_all()
	if verbose and fmod(_step_s, TRACE_S) < delta and _step_s > delta:
		_trace()


## What goes on, every few seconds (--verbose).
func _trace() -> void:
	var text: String = "player %s %s" % [player.global_position.snappedf(0.1), PlayerController.Mode.keys()[player.mode]]
	var step: MissionStep = MissionManager.get_current_step()
	var target: Node3D = stage.actor(step.target_id) if step != null and step.target_id != &"" else null
	if target != null:
		text += "  %s %s" % [step.target_id, target.global_position.snappedf(0.1)]
	if target is Suspect:
		text += " %s %s" % [Suspect.Mode.keys()[(target as Suspect).mode], ArrestableComponent.State.keys()[(target as Suspect).arrestable.state]]
	if text != _last_trace:
		print("    %4.0f s  %s" % [_step_s, text])
	_last_trace = text


func _run() -> void:
	await get_tree().physics_frame
	if world == null or stage == null:
		_finish(false, "no GameWorld with a MissionStage")
		return
	if not MissionManager.has_active_mission():
		MissionManager.start_mission(_mission_id, true)
	if not MissionManager.has_active_mission():
		_finish(false, "the mission did not start")
		return
	while not _is_stopped:
		if MissionManager.is_completed(_mission_id) and not MissionManager.has_active_mission():
			_finish(true, "")
			return
		if MissionManager.state == &"failed" and may_fail > 0:
			may_fail -= 1
			if verbose:
				print("  bot: failed (%s), back to the checkpoint" % tr(MissionManager.get_last_fail_reason()))
			await wait(1.0)
			MissionManager.retry_from_checkpoint()
			_step_index = -1
			await frames(10)
			continue
		if MissionManager.state == &"failed":
			_finish(false, "failed: %s" % tr(MissionManager.get_last_fail_reason()))
			return
		if not MissionManager.has_active_mission():
			_finish(MissionManager.is_completed(_mission_id), "the mission was left")
			return
		var step: MissionStep = MissionManager.get_current_step()
		if MissionManager.step_index != _step_index:
			_step_index = MissionManager.step_index
			_step_s = 0.0
			release_all()
			if verbose:
				print("  bot: step %d %s (%s)" % [_step_index, step.id, step.step_type])
			await frames(3)
			if step_over(_step_index):
				continue
		if _step_s > STEP_LIMIT_S:
			_finish(false, "hung for %d s" % int(STEP_LIMIT_S))
			return
		await _play_step(step, _step_index)
		release_all()


## The author's way first, then the bot's own. (Early returns on purpose: in Godot 4.7 a condition with "and" / "or"
## right after an await that waited can come out wrong.)
func _play_step(step: MissionStep, index: int) -> void:
	if stage.story != null:
		var answer: Variant = await stage.story.autoplay(self, step.id)
		if answer == true:
			return
	if step_over(index):
		return
	await do_step(step)
	if step_over(index):
		return
	if step.step_type != &"scene":
		await wait(REPEAT_S)


func _finish(ok: bool, reason: String) -> void:
	if not is_playing:
		return
	var step: MissionStep = MissionManager.get_current_step()
	report = {"ok": ok, "mission": _mission_id, "step": step.id if step != null and not ok else &"", "reason": reason,
		"seconds": _total_s, "helped": helped, "notes": stage.scenes.notes.duplicate()}
	stop()
	finished.emit(report)


## True when the step with this index is no longer the running one (default: the one that runs now).
func step_over(index: int = -1) -> bool:
	var wanted: int = _step_index if index < 0 else index
	return _is_stopped or not MissionManager.has_active_mission() or MissionManager.step_index != wanted


# --- One step by its type -----------------------------------------------------------------------------------------------------

func do_step(step: MissionStep) -> void:
	match step.step_type:
		&"go_to", &"escort", &"stealth":
			if step.step_type == &"stealth" and step.event_id != &"":
				await take_down_all(step.target_id, step.count)
			else:
				await walk_to_place(step.location_id, minf(step.radius_m * 0.6, 3.0), step.step_type == &"go_to")
		&"drive_to":
			await drive_to(MissionManager.get_location_position(step.location_id), step.radius_m)
		&"race":
			await race()
		&"talk":
			if step.target_id != &"":
				await talk(step.target_id)
		&"interact":
			await use(first_open(step.target_id))
		&"collect", &"boat_rescue":
			var carrier: StringName = stage.carrier_of(step.target_id)
			if stage.actor(first_open(step.target_id)) == null and carrier != &"":
				await search(carrier)
			else:
				await use(first_open(step.target_id))
		&"minigame":
			await solve_minigame(step.params.get("at", &"") as StringName)
		&"scene":
			await wait(scene_shot_s)
			stage.scenes.skip_shot()
		&"choice":
			await choose(step)
		&"chase_foot", &"arrest", &"raid", &"chase_vehicle", &"boat_chase":
			await arrest(first_at_large(step.target_id), step.event_id == &"tackled")
		&"neutralize":
			await take_down_all(step.target_id, step.count)
		&"observe", &"drone":
			if step.event_id == &"spotted":
				await spot(first_unseen(step.target_id, &"spotted"))
			else:
				await mark(first_unseen(step.target_id, &"marked"))
		&"photo":
			await photo(first_unseen(step.target_id, &"photographed"))
		&"listen":
			await listen(step.target_id)
		&"tail_foot":
			await tail(step.target_id)
		&"evacuate":
			await evacuate(step.target_id)
		&"command":
			var parts: PackedStringArray = String(step.target_id).split(":")
			command(StringName(parts[0]), StringName(parts[1]) if parts.size() > 1 and not parts[1].is_empty() else &"follow_me", step.marker)
		&"purchase":
			EconomySystem.purchase(step.target_id)
		&"defend":
			await walk_to_place(step.location_id, 3.0)
		_:
			await wait(0.5)


# --- Time ----------------------------------------------------------------------------------------------------------------------------

func frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func wait(seconds: float) -> void:
	var index: int = _step_index
	var left: float = seconds
	while left > 0.0 and not step_over(index):
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()


## Waits until a function says yes. True when it did before the seconds were over.
func until(check: Callable, seconds: float = 30.0) -> bool:
	var left: float = seconds
	while left > 0.0 and not _is_stopped:
		if bool(check.call()):
			return true
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()
	return bool(check.call())


## Waits until a mission event came (or seconds passed). True when it came.
func wait_for(event_id: StringName, subject_id: StringName = &"", seconds: float = 30.0) -> bool:
	var index: int = _step_index
	var left: float = seconds
	while left > 0.0 and not step_over(index):
		if MissionManager.was_event_seen(event_id, subject_id):
			return true
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()
	return MissionManager.was_event_seen(event_id, subject_id)


# --- Who ----------------------------------------------------------------------------------------------------------------------------------

func get_actor(id: StringName) -> Node3D:
	return stage.actor(id)


## First cast id with this prefix that is still open (not collected, not used).
func first_open(prefix: StringName) -> StringName:
	return _first(prefix, func(id: StringName) -> bool:
		return not stage.is_resolved(id) and (stage.get_entry(id) == null or stage.get_entry(id).kind != CastEntry.PROP))


func first_at_large(prefix: StringName) -> StringName:
	return _first(prefix, func(id: StringName) -> bool:
		var suspect: Suspect = stage.actor(id) as Suspect
		return suspect != null and suspect.is_at_large())


func first_unseen(prefix: StringName, event_id: StringName) -> StringName:
	return _first(prefix, func(id: StringName) -> bool: return not MissionManager.was_event_seen(event_id, id))


func _first(prefix: StringName, check: Callable) -> StringName:
	var ids: Array[StringName] = stage.get_actor_ids()
	if stage.actor(prefix) != null and bool(check.call(prefix)):
		return prefix
	for id: StringName in ids:
		if String(id).begins_with(String(prefix)) and bool(check.call(id)):
			return id
	return prefix


# --- Walking ---------------------------------------------------------------------------------------------------------------------------------

func walk_to_place(place_id: StringName, reach: float = REACH_M, run: bool = true) -> bool:
	return await walk_to(MissionManager.get_location_position(place_id) if MissionManager.has_location(place_id) else stage.place_position(place_id), reach, run)


## Walks to a point with the move keys, along a way that WalkGrid finds. True when he is there. sneak = crouched.
func walk_to(point: Vector3, reach: float = REACH_M, run: bool = true, sneak: bool = false) -> bool:
	var index: int = _step_index
	if world.driving:
		await leave_car()
	if absf(point.y - player.global_position.y) > FLOOR_M:
		await change_floor(point)
	if player.global_position.distance_to(point) > SHORTEN_FROM_M:
		shorten_way(point)
		await frames(2)
	await _wait_until_free()
	player.set_crouching(sneak)
	_find_way(point, reach)
	var best_m: float = INF
	var waited_s: float = 0.0
	while not step_over(index) and _step_s < STEP_LIMIT_S:
		if _flat(point) <= reach and absf(point.y - player.global_position.y) < FLOOR_M:
			release_all()
			return true
		await get_tree().physics_frame
		if player.mode == PlayerController.Mode.WOUNDED:
			await wait(1.0)
			continue
		if not player.input_enabled or player.mode != PlayerController.Mode.NORMAL:
			continue
		var delta: float = get_physics_process_delta_time()
		while _way.size() > 1 and _flat(_way[0]) < 0.45:
			_way.remove_at(0)
		var next: Vector3 = _way[0] if not _way.is_empty() else point
		var way: Vector3 = next - player.global_position
		var door: Node3D = _closed_door_ahead(way)
		if door != null:
			release_all()
			await press_at((door.get(&"interactable") as Node3D).global_position)
			await wait(DOOR_S)
			best_m = INF
			continue
		player.set_view(atan2(-way.x, -way.z), -0.1)
		if sneak and not player.crouching:
			player.set_crouching(true)
		_hold(&"move_forward", true)
		_hold(&"sprint", run and not sneak and _flat(next) > 2.0)
		# No nearer to the next corner for a while: jump, search again, and at last a little help.
		var left_m: float = _flat(next) + float(_way.size()) * 100.0
		if left_m < best_m - 0.15:
			best_m = left_m
			waited_s = 0.0
		else:
			waited_s += delta
		_hold(&"jump", waited_s > STUCK_JUMP_S and fmod(waited_s, 0.8) < 0.1)
		if waited_s > STUCK_S:
			helped += 1
			if verbose:
				print("    helped past an obstacle at %s on the way to %s%s" % [player.global_position.snappedf(0.1), point.snappedf(0.1), _touching()])
			put_near(point, clampf(reach * 0.6, 0.3, 2.0))
			_find_way(point, reach)
			waited_s = 0.0
			best_m = INF
			await frames(2)
	release_all()
	return false


## A shut door of a landmark that he is about to walk into (he opens it with E like the player).
func _closed_door_ahead(way: Vector3) -> Node3D:
	for node: Node in get_tree().get_nodes_in_group(StageWays.DOORS_GROUP):
		var door: Node3D = node as Node3D
		if float(door.get(&"open_ratio")) > 0.05 or bool(door.get(&"locked")) or door.global_position.distance_to(player.global_position) > DOOR_M:
			continue
		var to_door: Vector3 = door.global_position - player.global_position
		to_door.y = 0.0
		if to_door.length() < 0.2 or to_door.normalized().dot(Vector3(way.x, 0.0, way.z).normalized()) > 0.35:
			return door
	return null


## What the officer runs against (for the log).
func _touching() -> String:
	var text: String = ", next corner %s" % (_way[0] as Vector3).snappedf(0.1) if not _way.is_empty() else ""
	for i: int in player.get_slide_collision_count():
		var hit: KinematicCollision3D = player.get_slide_collision(i)
		text += "; %s at %s normal %s" % [hit.get_collider().get_path() if hit.get_collider() is Node else str(hit.get_collider()),
				hit.get_position().snappedf(0.1), hit.get_normal().snappedf(0.1)]
	return text


func _find_way(point: Vector3, reach: float = 1.2) -> void:
	var grid: WalkGrid = WalkGrid.new(stage.get_world_3d().direct_space_state)
	grid.passable = StageWays.get_open_doors(get_tree(), true)
	_way = grid.find_path(player.global_position, point, maxf(1.2, reach * 0.8))
	if _way.is_empty() and absf(point.y - player.global_position.y) < FURNITURE_M:
		# It lies on a desk or a crate: nobody can stand there, he goes beside it.
		_way = grid.find_path(player.global_position, Vector3(point.x, player.global_position.y, point.z), maxf(1.2, reach * 0.8))
	if _way.is_empty() and verbose:
		print("    no way found from %s to %s" % [player.global_position.snappedf(0.1), point.snappedf(0.1)])


## Runs along places over roofs and fences (parkour): straight to each one, jumps where the ground ends or something low
## stands in the way, and climbs back with a ladder when he fell. [param enough] = stop when it says true.
func run_course(place_ids: Array[StringName], enough: Callable = Callable()) -> void:
	var index: int = _step_index
	for place_id: StringName in place_ids:
		var point: Vector3 = MissionManager.get_location_position(place_id) if MissionManager.has_location(place_id) else stage.place_position(place_id)
		var best_m: float = INF
		var waited_s: float = 0.0
		while not _is_stopped and MissionManager.has_active_mission() and _step_s < STEP_LIMIT_S and _flat(point) > COURSE_REACH_M:
			if enough.is_valid() and bool(enough.call()):
				release_all()
				return
			await get_tree().physics_frame
			if player.mode != PlayerController.Mode.NORMAL or not player.input_enabled:
				continue
			if player.is_on_floor() and point.y - player.global_position.y > FLOOR_M:
				release_all()
				falls += 1
				if not await _take_ladder(point) and not await _take_any_ladder(point):
					helped += 1
					_put(point)
				best_m = INF
				continue
			var way: Vector3 = point - player.global_position
			way.y = 0.0
			player.set_view(atan2(-way.x, -way.z), -0.1)
			_hold(&"move_forward", true)
			_hold(&"sprint", true)
			_hold(&"jump", player.is_on_floor() and _must_jump(way.normalized()) and not Input.is_action_pressed(&"jump"))
			waited_s = 0.0 if way.length() < best_m - 0.1 else waited_s + get_physics_process_delta_time()
			best_m = minf(best_m, way.length())
			if waited_s > STUCK_S:
				helped += 1
				if verbose:
					print("    helped on the course at %s on the way to %s%s" % [player.global_position.snappedf(0.1), place_id, _touching()])
				_put(point)
				best_m = INF
	if MissionManager.step_index == index or not MissionManager.has_active_mission():
		release_all()


## The ground ends in front of him, or something up to the chest stands there.
func _must_jump(way: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = stage.get_world_3d().direct_space_state
	var feet: Vector3 = player.global_position
	var ahead: Vector3 = feet + way * EDGE_M
	var down: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ahead + Vector3.UP * 0.6, ahead + Vector3.DOWN * 3.0, Constants.PHYSICS_LAYER_WORLD)
	if space.intersect_ray(down).is_empty():
		return true
	var low: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.3, feet + Vector3.UP * 0.3 + way * EDGE_M, Constants.PHYSICS_LAYER_WORLD)
	return not space.intersect_ray(low).is_empty()


## The nearest ladder up when none ends beside the point itself (the rest of the way is a course again).
func _take_any_ladder(point: Vector3) -> bool:
	var best: Node3D = null
	for node: Node in get_tree().get_nodes_in_group(LADDERS_GROUP):
		var ladder: Node3D = node as Node3D
		var foot: Vector3 = ladder.call(&"get_bottom")
		if absf(foot.y - player.global_position.y) < FLOOR_M * 1.5 and float((ladder.call(&"get_top") as Vector3).y) > point.y - FLOOR_M \
				and (best == null or _flat(foot) < _flat(best.call(&"get_bottom") as Vector3)):
			best = ladder
	return best != null and await _take_ladder(best.call(&"get_top") as Vector3)


## Another floor or a roof: takes the cast climb that leads there or the stairs, else is put there.
func change_floor(point: Vector3) -> void:
	for id: StringName in stage.get_actor_ids():
		var climb: ClimbBehaviour = stage.behaviour(id) as ClimbBehaviour
		if climb == null:
			continue
		var ends: Array[Vector3] = climb.get_ends()
		var goes_up: bool = absf(ends[1].y - point.y) < 2.6 and absf(ends[0].y - player.global_position.y) < 2.6
		var goes_down: bool = absf(ends[0].y - point.y) < 2.6 and absf(ends[1].y - player.global_position.y) < 2.6
		if not goes_up and not goes_down:
			continue
		var from: Vector3 = ends[0] if goes_up else ends[1]
		await walk_to(from, 1.0)
		await press_at(from)
		var left_s: float = 40.0
		await frames(2)
		while climb.is_climbing() and left_s > 0.0:
			await get_tree().physics_frame
			left_s -= get_physics_process_delta_time()
		return
	# Real stairs: walk_to() takes them. A real ladder: up or down with E, the rest on foot.
	_find_way(point)
	if not _way.is_empty() or await _take_ladder(point):
		return
	helped += 1
	if verbose:
		print("    helped to another floor from %s to %s" % [player.global_position.snappedf(0.1), point.snappedf(0.1)])
	put_near(point, 0.6)
	await frames(2)


## Climbs the landmark ladder from whose far end the point can be reached on foot. False = there is none.
func _take_ladder(point: Vector3) -> bool:
	for node: Node in get_tree().get_nodes_in_group(LADDERS_GROUP):
		var ends: Array[Vector3] = [node.call(&"get_bottom"), node.call(&"get_top")]
		var from_index: int = 0 if absf(ends[0].y - player.global_position.y) < absf(ends[1].y - player.global_position.y) else 1
		var from: Vector3 = ends[from_index]
		var to: Vector3 = ends[1 - from_index]
		if not bool(node.get(&"enabled")) or absf(from.y - player.global_position.y) > FLOOR_M or _flat(from) > LADDER_M or from.distance_to(point) > LADDER_M:
			continue
		var grid: WalkGrid = WalkGrid.new(stage.get_world_3d().direct_space_state)
		grid.passable = StageWays.get_open_doors(get_tree(), true)
		if absf(to.y - point.y) > WalkGrid.SAME_FLOOR_M or Vector2(to.x - point.x, to.z - point.z).length() > REACH_M:
			if grid.find_path(to, point).is_empty():
				continue
		await walk_to(from, 0.7)
		await press_at((node.get(&"_low" if from_index == 0 else &"_high") as Node3D).global_position)
		var left_s: float = LADDER_S
		while left_s > 0.0 and (absf(player.global_position.y - to.y) > 0.4 or player.mode != PlayerController.Mode.NORMAL):
			await get_tree().physics_frame
			left_s -= get_physics_process_delta_time()
		if left_s > 0.0:
			return true
	return false


## Puts the player about SHORTEN_TO_M before the target, where the way to it is open.
func shorten_way(point: Vector3) -> void:
	for distance: float in [SHORTEN_TO_M, 18.0, 12.0, 7.0, 3.5]:
		var spot: Variant = open_spot(point, distance)
		if spot != null:
			_put(spot as Vector3)
			return
	_put(point)


## A walkable point at this distance from the target with nothing between, null when there is none.
func open_spot(point: Vector3, distance: float) -> Variant:
	var space: PhysicsDirectSpaceState3D = stage.get_world_3d().direct_space_state
	var toward: Vector3 = player.global_position - point
	toward.y = 0.0
	toward = toward.normalized() if toward.length() > 0.1 else Vector3.BACK
	for i: int in RING:
		var turn: float = ceilf(float(i) * 0.5) * (1.0 if i % 2 == 0 else -1.0) * TAU / float(RING)
		var spot: Vector3 = point + toward.rotated(Vector3.UP, turn) * distance
		var from: Vector3 = point + Vector3.UP * 0.9
		var to: Vector3 = spot + Vector3.UP * 0.9
		var line: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES)
		if not space.intersect_ray(line).is_empty():
			continue
		var down: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(to, to + Vector3.DOWN * 2.2, Constants.PHYSICS_LAYER_WORLD)
		var ground: Dictionary = space.intersect_ray(down)
		if not ground.is_empty() and absf((ground["position"] as Vector3).y - point.y) < 0.6:
			return ground["position"]
	return null


## Puts the player near a point (the last help).
func put_near(point: Vector3, distance: float) -> void:
	var spot: Variant = open_spot(point, distance)
	_put(spot as Vector3 if spot != null else point)


func _put(at: Vector3) -> void:
	player.global_position = at + Vector3.UP * 0.15
	player.velocity = Vector3.ZERO
	world.streamer.update_now()
	stage.bring_partners(at)


func _flat(point: Vector3) -> float:
	return Vector2(player.global_position.x - point.x, player.global_position.z - point.z).length()


func _hold(action: StringName, on: bool) -> void:
	if on and not Input.is_action_pressed(action):
		Input.action_press(action)
	elif not on and Input.is_action_pressed(action):
		Input.action_release(action)


## Waits until the officer can act (after a tackle, a choice, a cut-scene).
func _wait_until_free() -> void:
	var left_s: float = 12.0
	while left_s > 0.0 and not _is_stopped and (player.mode != PlayerController.Mode.NORMAL or not player.input_enabled):
		if stage.scenes.is_playing():
			stage.scenes.skip_shot()
		await get_tree().physics_frame
		left_s -= get_physics_process_delta_time()


## Looks at a point (camera and body).
func look_at(point: Vector3) -> void:
	var from: Vector3 = stage.tools.get_eye().global_position if stage.tools.is_open() else player.global_position + Vector3.UP * 1.62
	var way: Vector3 = point - from
	var flat: float = Vector2(way.x, way.z).length()
	player.set_view(atan2(-way.x, -way.z), atan2(way.y, maxf(flat, 0.01)))
	player.set_facing_yaw(atan2(-way.x, -way.z))


# --- E: talk, use -------------------------------------------------------------------------------------------------------------------------------

## Walks to somebody and talks (E).
func talk(id: StringName) -> void:
	var index: int = _step_index
	var node: Node3D = stage.actor(id)
	if node == null or step_over(index):
		return
	await walk_to(node.global_position, 1.7)
	if step_over(index) or not is_instance_valid(node):
		return
	look_at(node.global_position + Vector3.UP * 1.3)
	await press_at(node.global_position)


## Walks to a cast thing and uses it (E, held as long as it needs).
func use(id: StringName) -> void:
	var index: int = _step_index
	var node: Node3D = stage.actor(id)
	var item: Interactable = _interactable_of(id, node)
	if item == null:
		await wait(0.5)
		return
	await walk_to(item.global_position - Vector3.UP * minf(item.position.y, 1.2), minf(item.range_m * 0.7, 1.5))
	if step_over(index) or not is_instance_valid(item):
		return
	await press_at(item.global_position)


## Searches a cuffed suspect: hold E for two seconds beside him.
func search(id: StringName) -> void:
	var suspect: Suspect = stage.actor(id) as Suspect
	if suspect == null or not suspect.handle.enabled:
		await wait(0.5)
		return
	await walk_to(suspect.global_position, 1.3)
	if is_instance_valid(suspect):
		await press_at(suspect.global_position)


## Goes through a passage of Noam's alley map from the end that is nearer.
func take_shortcut(id: StringName) -> void:
	var here: Vector3 = player.global_position
	var from_a: Transform3D = stage.shortcuts.get_end(id, 0)
	var from_b: Transform3D = stage.shortcuts.get_end(id, 1)
	var near: Transform3D = from_a if from_a.origin.distance_to(here) <= from_b.origin.distance_to(here) else from_b
	await walk_to(near.origin + near.basis * Vector3.FORWARD * 1.0, 0.9)
	await press_at(near.origin)
	await wait(1.0)


func _interactable_of(id: StringName, node: Node3D) -> Interactable:
	if node != null:
		for child: String in ["Use", "Talk"]:
			var found: Interactable = node.get_node_or_null(NodePath(child)) as Interactable
			if found != null:
				return found
	# Use points of the world by their mission id (weapons locker, monitor chair).
	for other: Node in get_tree().get_nodes_in_group(Interactable.GROUP):
		if other.has_meta(&"mission_id") and String(other.get_meta(&"mission_id") as StringName).begins_with(String(id)):
			return other as Interactable
	return null


## Presses E towards a point and holds it until the hold is done.
func press_at(point: Vector3) -> void:
	await _wait_until_free()
	look_at(Vector3(point.x, player.global_position.y + 1.4, point.z))
	await get_tree().physics_frame
	Input.action_press(&"interact")
	await frames(2)
	while player.mode == PlayerController.Mode.INTERACTING and not _is_stopped:
		await get_tree().physics_frame
	Input.action_release(&"interact")
	await frames(2)


# --- Arrests ----------------------------------------------------------------------------------------------------------------------------------------

## Arrests a suspect with shout, tackle and cuffs. only_tackle = bringing him down is enough.
func arrest(id: StringName, only_tackle: bool = false) -> void:
	var index: int = _step_index
	var far_s: float = 0.0
	var started_at: Vector3 = Vector3.INF
	while not step_over(index) and _step_s < STEP_LIMIT_S:
		await get_tree().physics_frame
		var suspect: Suspect = stage.actor(id) as Suspect
		if suspect == null or not suspect.is_at_large():
			release_all()
			return
		if started_at == Vector3.INF:
			started_at = suspect.global_position
		var delta: float = get_physics_process_delta_time()
		if suspect.mode == Suspect.Mode.DRIVING or suspect.mode == Suspect.Mode.IN_VEHICLE:
			await _follow_car(suspect)
			continue
		if world.driving:
			await leave_car()
			continue
		if player.mode == PlayerController.Mode.CUFFING:
			_hold(&"move_forward", false)
			_hold(&"sprint", false)
			_hold(&"takedown_cuff", true)
			continue
		if player.mode != PlayerController.Mode.NORMAL or not player.input_enabled:
			release_all()
			continue
		var at: Vector3 = suspect.global_position
		var distance: float = _flat(at)
		if absf(at.y - player.global_position.y) > FLOOR_M:
			if verbose:
				print("    helped to the floor of %s at %s from %s" % [id, at.snappedf(0.1), player.global_position.snappedf(0.1)])
			put_near(at, 4.0)
			helped += 1
			continue
		if distance > SHORTEN_FROM_M:
			_put(_behind(suspect, 14.0))
			continue
		match suspect.arrestable.state:
			ArrestableComponent.State.FREE, ArrestableComponent.State.SURRENDERED:
				if distance > SHOUT_M or not stage.has_line_of_sight(player.global_position + Vector3.UP * 1.6, at + Vector3.UP * 1.2):
					_step_towards(at, delta, true)
				else:
					release_all()
					look_at(at + Vector3.UP * 1.3)
					Input.action_press(&"shout")
					await frames(2)
					Input.action_release(&"shout")
					await wait(0.8)
			ArrestableComponent.State.KNEELING, ArrestableComponent.State.DOWN:
				if only_tackle:
					release_all()
					return
				if distance > CUFF_M:
					_step_towards(at, delta, distance > 4.0)
				else:
					release_all()
					look_at(at + Vector3.UP * 0.8)
					await get_tree().physics_frame
					Input.action_press(&"takedown_cuff")
					await frames(2)
			ArrestableComponent.State.FLEEING:
				far_s = far_s + delta if distance > TACKLE_M else 0.0
				var held_back: bool = hold_tackle_m > 0.0 and at.distance_to(started_at) < hold_tackle_m
				if held_back and distance < CHASE_BEHIND_M:
					release_all()
					look_at(at + Vector3.UP)
				elif distance <= TACKLE_M and not held_back:
					release_all()
					look_at(at + Vector3.UP)
					Input.action_press(&"takedown_cuff")
					await frames(2)
					Input.action_release(&"takedown_cuff")
				else:
					_step_towards(at, delta, true)
					var slips_away: bool = stage.get_entry(id) != null and bool(stage.get_entry(id).params.get("escape_at_end", false))
					if far_s > CHASE_HELP_S and not slips_away:
						# A long run through the town: he is put behind him again.
						far_s = 0.0
						_put(_behind(suspect, 2.4 if hold_tackle_m <= 0.0 else CHASE_BEHIND_M))
	release_all()


func _behind(suspect: Suspect, distance: float) -> Vector3:
	var back: Vector3 = -suspect.velocity
	back.y = 0.0
	back = back.normalized() if back.length() > 0.3 else -suspect.get_facing()
	var from: Vector3 = suspect.global_position + Vector3.UP * 0.9
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + back * distance, Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES)
	var hit: Dictionary = stage.get_world_3d().direct_space_state.intersect_ray(query)
	var room: float = distance if hit.is_empty() else maxf(0.6, from.distance_to(hit["position"] as Vector3) - 0.5)
	return suspect.global_position + back * room


## One frame of running towards a moving target: straight when nothing is between, else along a searched way.
func _step_towards(at: Vector3, delta: float, run: bool) -> void:
	_search_s -= delta
	var from: Vector3 = player.global_position + Vector3.UP * 0.5
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = _probe
	query.transform = Transform3D(Basis.IDENTITY, from + Vector3.UP * 0.35)
	query.motion = Vector3(at.x - from.x, 0.0, at.z - from.z)
	query.collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	query.exclude = [player.get_rid()]
	var open_share: float = stage.get_world_3d().direct_space_state.cast_motion(query)[0]
	var next: Vector3 = at
	if open_share < 0.95:
		if _search_s <= 0.0 or not _way.is_empty() and _way[-1].distance_to(at) > 4.0:
			_search_s = SEARCH_EVERY_S
			var grid: WalkGrid = WalkGrid.new(stage.get_world_3d().direct_space_state)
			grid.passable = StageWays.get_open_doors(get_tree(), true)
			_way = grid.find_path(player.global_position, at, 2.0)
		while _way.size() > 1 and _flat(_way[0]) < 0.5:
			_way.remove_at(0)
		if not _way.is_empty():
			next = _way[0]
	else:
		_way = PackedVector3Array()
	var way: Vector3 = next - player.global_position
	var door: Node3D = _closed_door_ahead(way)
	if door != null:
		# He stops at a shut door and opens it.
		_hold(&"sprint", false)
		_hold(&"move_forward", false)
		look_at((door.get(&"interactable") as Node3D).global_position)
		_hold(&"interact", Engine.get_physics_frames() % 8 < 4)
		return
	_hold(&"interact", false)
	player.set_view(atan2(-way.x, -way.z), -0.1)
	_hold(&"move_forward", true)
	_hold(&"sprint", run)


## Silent takedowns until count guards with this prefix are bound.
func take_down_all(prefix: StringName, _count: int) -> void:
	var index: int = _step_index
	while not step_over(index) and _step_s < STEP_LIMIT_S:
		var id: StringName = first_at_large(prefix)
		if stage.actor(id) == null or not (stage.actor(id) as Suspect).is_at_large():
			return
		await take_down(id)


## From behind, crouched, F held. When he notices, it becomes an open arrest.
func take_down(id: StringName) -> void:
	var index: int = _step_index
	var guard: GuardBehaviour = stage.behaviour(id) as GuardBehaviour
	var suspect: Suspect = stage.actor(id) as Suspect
	if suspect == null:
		return
	if guard == null or guard.state == GuardBehaviour.State.ALARM:
		await arrest(id)
		return
	release_all()
	await _wait_until_free()
	_put(_behind(suspect, 3.2))
	player.set_crouching(true)
	var left_s: float = 14.0
	while not step_over(index) and is_instance_valid(suspect) and suspect.is_at_large() and left_s > 0.0:
		await get_tree().physics_frame
		var delta: float = get_physics_process_delta_time()
		left_s -= delta
		if guard.state == GuardBehaviour.State.ALARM:
			await arrest(id)
			return
		if player.mode == PlayerController.Mode.CUFFING:
			_hold(&"move_forward", false)
			_hold(&"takedown_cuff", true)
			continue
		if player.mode != PlayerController.Mode.NORMAL:
			continue
		var spot: Vector3 = suspect.global_position - suspect.get_facing() * 0.75
		if player.find_silent_target() != null and _flat(suspect.global_position) < 1.1:
			release_all()
			await get_tree().physics_frame
			Input.action_press(&"takedown_cuff")
			await frames(2)
		else:
			_step_towards(spot, delta, false)
	release_all()
	player.set_crouching(false)


# --- Eyes -------------------------------------------------------------------------------------------------------------------------------------------------------

## Marks somebody with T (through the binoculars when he is far).
func mark(id: StringName) -> void:
	await _aim_and(id, &"binoculars", func() -> void:
		Input.action_press(&"mark")
		await frames(2)
		Input.action_release(&"mark")
		await frames(2))


## Looks at a spot target until it counts.
func spot(id: StringName) -> void:
	await _get_in_sight(id)
	await _aim_and(id, &"binoculars", func() -> void: await wait(1.3))


## Behind a corner nothing can be marked, spotted or photographed: he goes nearer until he sees it.
func _get_in_sight(id: StringName) -> void:
	var index: int = _step_index
	for i: int in 4:
		var node: Node3D = stage.actor(id)
		if node == null or step_over(index) or stage.tools.can_see(player.global_position + Vector3.UP * 1.7, node):
			return
		var distance: float = _flat(node.global_position)
		if distance < 3.0:
			return
		await walk_to(node.global_position, distance * 0.6)


## Photographs a cast target with Z.
func photo(id: StringName) -> void:
	var node: Node3D = stage.actor(id)
	if node != null and _flat(node.global_position) > 14.0:
		await walk_to(node.global_position, 7.0)
	await _get_in_sight(id)
	await _aim_and(id, &"evidence_camera", func() -> void:
		Input.action_press(&"fire")
		await frames(2)
		Input.action_release(&"fire")
		await frames(25))


## Photographs a target from where he stands (a window, a roof): zooms in with the wheel, one picture. False when it
## is not in it.
func photo_from_here(id: StringName, zoom_steps: int = 5) -> bool:
	var index: int = _step_index
	var node: Node3D = stage.actor(id)
	if node == null:
		return false
	release_all()
	await _wait_until_free()
	if not stage.tools.is_open():
		await press_action(&"evidence_camera")
		for i: int in zoom_steps:
			var wheel: InputEventMouseButton = InputEventMouseButton.new()
			wheel.button_index = MOUSE_BUTTON_WHEEL_UP
			wheel.pressed = true
			Input.parse_input_event(wheel)
			await frames(1)
	for i: int in 12:
		if step_over(index) or not is_instance_valid(node):
			break
		look_at(node.global_position + Vector3.UP * (0.0 if node.has_meta(&"size") else 1.1))
		await get_tree().physics_frame
	if scene_shot_s > 1.0:
		await wait(1.0)
	var eye: Camera3D = stage.tools.get_eye()
	var fov: float = eye.fov
	var distance: float = eye.global_position.distance_to(node.global_position) if is_instance_valid(node) else 0.0
	await press_action(&"fire")
	await frames(25)
	stage.tools.close_view()
	if not stage.tools.photos.has(id):
		print("  bot: %s is not in the picture (%.0f m away, lens %.0f degrees)" % [id, distance, fov])
		return false
	return true


## One short press of a key.
func press_action(action: StringName) -> void:
	Input.action_press(action)
	await frames(2)
	Input.action_release(action)
	await frames(1)


func _aim_and(id: StringName, tool_action: StringName, act: Callable) -> void:
	var index: int = _step_index
	var node: Node3D = stage.actor(id)
	if node == null:
		await wait(0.5)
		return
	release_all()
	await _wait_until_free()
	var height: Vector3 = Vector3.UP * (0.0 if node.has_meta(&"size") else 1.1)
	var is_far: bool = _flat(node.global_position) > 10.0 or tool_action == &"evidence_camera"
	if is_far and not stage.tools.is_open():
		Input.action_press(tool_action)
		await frames(2)
		Input.action_release(tool_action)
	if step_over(index) or not is_instance_valid(node):
		return
	for i: int in 3:
		look_at(node.global_position + height)
		await get_tree().physics_frame
	await act.call()
	if step_over(index):
		stage.tools.close_view()
	elif tool_action == &"evidence_camera":
		stage.tools.close_view()


# --- The rest -------------------------------------------------------------------------------------------------------------------------------------------------------

func listen(id: StringName) -> void:
	var index: int = _step_index
	var node: Node3D = stage.actor(id)
	if node == null:
		return
	await walk_to(node.global_position, maxf(float(stage.get_entry(id).params.get("radius", 4.0)) * 0.5, 0.8), false, true)
	while not step_over(index) and _step_s < STEP_LIMIT_S:
		await get_tree().physics_frame


## Follows a tail target at a good distance, stands still while he looks round.
func tail(id: StringName) -> void:
	var index: int = _step_index
	while not step_over(index) and _step_s < STEP_LIMIT_S:
		var node: Node3D = stage.actor(id)
		if node == null:
			return
		await get_tree().physics_frame
		var distance: float = _flat(node.global_position)
		if distance > 34.0:
			var back: Vector3 = -(node.call(&"get_facing") as Vector3) if node.has_method(&"get_facing") else Vector3.BACK
			_put(node.global_position + back * 20.0)
		elif distance > 19.0:
			_step_towards(node.global_position, get_physics_process_delta_time(), distance > 26.0)
		else:
			release_all()
	release_all()


func evacuate(id: StringName) -> void:
	var node: Node3D = stage.actor(id)
	if node == null:
		return
	await walk_to(node.global_position, 3.0)
	await press_at(node.global_position)
	await wait(2.0)


## Answers a question: answers[step id], else yes / the first answer.
func choose(step: MissionStep) -> void:
	await frames(6)
	if MissionManager.has_open_choice():
		var id: StringName = answers.get(step.id, step.answers[0]["id"]) as StringName
		for i: int in step.answers.size():
			if step.answers[i]["id"] == id and i < stage.hud.choice.buttons.size():
				stage.hud.choice.buttons[i].pressed.emit()
				return
	elif RadioSystem.has_active_request():
		RadioSystem.answer_request(bool(answers.get(step.id, true)))


## Gives an order on the radio wheel. at = a place to mark first (T).
func command(recipient: StringName, command_id: StringName, at: StringName = &"") -> void:
	if at != &"":
		RadioSystem.place_mark(stage.place_position(at))
	RadioSystem.send_command(recipient, command_id)


## Walks to the point of the small game (when it has one) and solves it.
func solve_minigame(at: StringName = &"") -> void:
	var index: int = _step_index
	if stage.get_minigame() == null and at != &"":
		await use(at)
	await frames(4)
	if scene_shot_s > 1.0:
		# Pictures are taken: the board stays a moment.
		await wait(2.4)
	var left_s: float = 60.0
	while not step_over(index) and left_s > 0.0:
		var game: Minigame = stage.get_minigame()
		if game == null:
			return
		if not game.is_won:
			game.solve_step()
		await get_tree().physics_frame
		left_s -= get_physics_process_delta_time()


# --- Driving ---------------------------------------------------------------------------------------------------------------------------------------------------------

func enter_car() -> void:
	if world.driving:
		return
	var door: Vector3 = world.car_door.global_position
	if _flat(door) > 3.0:
		put_near(Vector3(door.x, world.car.global_position.y, door.z), 1.8)
		await frames(2)
	await press_at(door)
	if not world.driving:
		await wait(0.6)
		world.enter_car()
	await frames(2)


func leave_car() -> void:
	var left_s: float = 5.0
	while world.driving and left_s > 0.0:
		world.car.set_drive_input(0.0, 1.0, 0.0, true)
		if world.car.get_speed_kmh() < 8.0:
			world.exit_car()
		await get_tree().physics_frame
		left_s -= get_physics_process_delta_time()
	if world.driving:
		world.force_exit_car()
	await frames(2)


## Drives the patrol car to a point along the street lanes (long ways are shortened to the last part of the route), backs
## off when something stands in the way.
func drive_to(point: Vector3, reach: float = 9.0) -> void:
	var index: int = _step_index
	await enter_car()
	var route: PackedVector3Array = CityRoads.find_route(world.car.global_position, point)
	if world.car.global_position.distance_to(point) > DRIVE_NEAR_M * 1.4:
		route = _put_car_on_route(route, point)
	var stuck_s: float = 0.0
	var tries: int = 0
	while not step_over(index) and _step_s < STEP_LIMIT_S:
		await get_tree().physics_frame
		var car: PoliceCar = world.car
		var way: Vector3 = point - car.global_position
		way.y = 0.0
		if way.length() <= reach * 0.8:
			car.set_drive_input(0.0, 1.0, 0.0, true)
			if step_over(index) or car.get_speed_kmh() < 2.0:
				return
			continue
		while not route.is_empty() and Vector2(route[0].x - car.global_position.x, route[0].z - car.global_position.z).length() < ROUTE_AHEAD_M:
			route.remove_at(0)
		if not route.is_empty():
			way = route[0] - car.global_position
			way.y = 0.0
		_steer(way, 34.0)
		stuck_s = stuck_s + get_physics_process_delta_time() if car.get_speed_kmh() < 2.0 else 0.0
		if stuck_s > 2.5:
			stuck_s = 0.0
			tries += 1
			if tries <= BACK_OFF_TRIES:
				await _back_off(way, 1.0 if tries % 2 == 1 else -1.0)
				continue
			helped += 1
			if verbose:
				print("    helped the car on from %s to %s" % [car.global_position.snappedf(0.1), point.snappedf(0.1)])
			_put_car(point, maxf(reach * 0.5, 2.0))


## Backwards for a moment with the wheels turned, then on past the thing in front.
func _back_off(_way_on: Vector3, side: float) -> void:
	for turn: Vector3 in [Vector3(0.0, 1.0, -side), Vector3(0.7, 0.0, side)]:
		var left_s: float = BACK_OFF_S
		while left_s > 0.0 and world.driving:
			world.car.set_drive_input(turn.x, turn.y, turn.z, false)
			await get_tree().physics_frame
			left_s -= get_physics_process_delta_time()


## Puts the car on its lane DRIVE_NEAR_M before the end of [param route]; returns what is left of it.
func _put_car_on_route(route: PackedVector3Array, point: Vector3) -> PackedVector3Array:
	var left_m: float = 0.0
	for k: int in range(route.size() - 1, 0, -1):
		left_m += route[k].distance_to(route[k - 1])
		if left_m < DRIVE_NEAR_M:
			continue
		var ahead: Vector3 = route[k] - route[k - 1]
		var at: Vector3 = route[k - 1] + ahead.normalized() * (left_m - DRIVE_NEAR_M)
		var car: PoliceCar = world.car
		car.global_transform = Transform3D(Basis(Vector3.UP, atan2(ahead.x, ahead.z)), at + Vector3.UP * 0.6)
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		world.streamer.update_now()
		return route.slice(k)
	_put_car(point, DRIVE_NEAR_M)
	return PackedVector3Array()


func _steer(way: Vector3, kmh: float) -> void:
	var car: PoliceCar = world.car
	var forward: Vector3 = car.global_basis.z
	forward.y = 0.0
	var angle: float = forward.normalized().signed_angle_to(way.normalized(), Vector3.UP)
	var is_fast: bool = car.get_speed_kmh() > (kmh if absf(angle) < 0.35 else 16.0)
	car.set_drive_input(0.0 if is_fast else 0.7, 0.4 if is_fast else 0.0, clampf(angle * 1.6, -1.0, 1.0), false)


func _put_car(point: Vector3, distance: float) -> void:
	var spot: Variant = open_spot(point, distance)
	if spot == null:
		spot = open_spot(point, distance * 0.6)
	var at: Vector3 = spot as Vector3 if spot != null else point
	var way: Vector3 = point - at
	var car: PoliceCar = world.car
	car.global_transform = Transform3D(Basis(Vector3.UP, atan2(way.x, way.z)), at + Vector3.UP * 0.6)
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	world.streamer.update_now()


## Behind a suspect's car until it stops; far away he is put behind it again.
func _follow_car(suspect: Suspect) -> void:
	var target: Node3D = suspect.vehicle
	if target == null or not is_instance_valid(target):
		return
	await enter_car()
	var car: PoliceCar = world.car
	var back: Vector3 = -target.global_basis.z
	back.y = 0.0
	if car.global_position.distance_to(target.global_position) > 45.0:
		car.global_transform = Transform3D(target.global_basis, target.global_position + back.normalized() * 14.0 + Vector3.UP * 0.6)
		car.linear_velocity = target.global_basis.z * 9.0
		car.angular_velocity = Vector3.ZERO
		world.streamer.update_now()
	var way: Vector3 = target.global_position + back.normalized() * 7.0 - car.global_position
	way.y = 0.0
	if way.length() < 3.0:
		car.set_drive_input(0.0, 0.6, 0.0, false)
	else:
		_steer(way, 62.0)
	await get_tree().physics_frame


## Drives the points of a race step.
func race() -> void:
	var index: int = _step_index
	while not step_over(index) and _step_s < STEP_LIMIT_S:
		var runner: MissionStepRunner = MissionManager.get_runner()
		if runner == null or not runner.has_method(&"get_next_place"):
			return
		var next: StringName = runner.call(&"get_next_place") as StringName
		if next == &"":
			return
		await enter_car()
		var point: Vector3 = MissionManager.get_location_position(next)
		if world.car.global_position.distance_to(point) > DRIVE_NEAR_M * 1.5:
			_put_car(point, DRIVE_NEAR_M)
		_steer(point - world.car.global_position, 45.0)
		await get_tree().physics_frame
	world.car.set_drive_input(0.0, 1.0, 0.0, true)
