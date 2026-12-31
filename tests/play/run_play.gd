extends SceneTree
## Play tests: MissionBot plays missions in the real game world with the real controls, much faster than real time.
##   godot --headless --fixed-fps 30 --path . -s res://tests/play/run_play.gd -- m_0_1 m_1_2      these missions
##   ... -- all                  every mission script        ... -- story | side | spy | partner | chapter=1
##   ... -- all --shard=0/4      a part of the list (tools/ci/play_parallel.sh runs the shards)
##   ... -- m_1_2@early          another way through a mission (MissionScript.variants(); all and the groups play them too)
##   ... -- m_0_3~gear           saves at the start of the step "gear", loads into a new world and plays on from there
##   ... -- reloads             RELOADS (all plays them too)
##   --verbose                   every step the bot takes
##   --from=chase --until=notebook   only a part: jumps to the first step, stops before the second (while you write)
##   --shots=/tmp/shots          a picture at every step (needs a screen: xvfb-run, no --headless)
##   --every=3                   with --shots: also one every 3 seconds of play (chases, jumps)
##   --state                     the full world state when a mission hangs or fails
## Exit code 0 = all passed. A mission that hangs is reported with its step, the place of the player and what is on stage.

const LIMIT_S: float = 1500.0
const SETTLE_FRAMES: int = 20
const SHOT_S: float = 1.6
## Save and load in the middle of a mission: "<id>~<step>".
const RELOADS: Array[StringName] = [&"m_0_3~gear", &"m_1_1~tracks", &"m_1_3~escort", &"m_1_6~faces"]
const RELOAD_WAIT_FRAMES: int = 45

var _missions: Array[StringName] = []
var _verbose: bool = false
var _dump: bool = false
var _shots_dir: String = ""
var _every_s: float = 0.0
var _from: StringName = &""
var _until: StringName = &""
var _passed: int = 0
var _failed: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	await process_frame
	_read_args()
	if _missions.is_empty():
		print("no missions: give ids, all, story, side, spy, partner or chapter=N")
		quit(1)
		return
	print("== Play tests: %d missions ==" % _missions.size())
	for id: StringName in _missions:
		await _play(id)
	print("== %d passed, %d failed ==" % [_passed, _failed.size()])
	for line: String in _failed:
		print("   FAILED: %s" % line)
	quit(0 if _failed.is_empty() else 1)


func _read_args() -> void:
	var manager: Node = root.get_node(^"MissionManager")
	var shard: Vector2i = Vector2i(0, 1)
	var ids: Array[StringName] = []
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shard="):
			var parts: PackedStringArray = arg.trim_prefix("--shard=").split("/")
			shard = Vector2i(parts[0].to_int(), maxi(1, parts[1].to_int()))
		elif arg.begins_with("--shots="):
			_shots_dir = arg.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(_shots_dir)
		elif arg.begins_with("--every="):
			_every_s = arg.trim_prefix("--every=").to_float()
		elif arg.begins_with("--from="):
			_from = StringName(arg.trim_prefix("--from="))
		elif arg.begins_with("--until="):
			_until = StringName(arg.trim_prefix("--until="))
		elif arg == "--verbose":
			_verbose = true
		elif arg == "--state":
			_dump = true
		elif arg == "all":
			for kind: StringName in [&"story", &"side", &"spy", &"partner"]:
				ids.append_array(manager.call(&"get_mission_ids_of", kind))
			ids.append_array(RELOADS)
		elif arg == "reloads":
			ids.append_array(RELOADS)
		elif arg in ["story", "side", "spy", "partner"]:
			ids.append_array(manager.call(&"get_mission_ids_of", StringName(arg)))
		elif arg.begins_with("chapter="):
			for id: StringName in manager.call(&"get_mission_ids_of", &"story"):
				if String(id).begins_with("m_%s_" % arg.trim_prefix("chapter=")):
					ids.append(id)
		else:
			_missions.append(StringName(arg))
	for id: StringName in ids.duplicate():
		if "~" in String(id):
			continue
		var story: RefCounted = manager.call(&"create_script_for", id) as RefCounted
		if story != null:
			for variant: StringName in story.call(&"variants"):
				ids.insert(ids.find(id) + 1, StringName("%s@%s" % [id, variant]))
	for i: int in ids.size():
		if i % shard.y == shard.x:
			_missions.append(ids[i])


func _play(full_name: StringName) -> void:
	var id: StringName = StringName(String(full_name).get_slice("@", 0).get_slice("~", 0))
	var reload_at: StringName = StringName(String(full_name).get_slice("~", 1)) if "~" in String(full_name) else &""
	var before: int = Time.get_ticks_msec()
	# A fresh game in which this mission is open: everything before it is done, the rank and the hour fit.
	(load("res://missions/mission_setup.gd") as GDScript).call(&"prepare", id)
	if root.get_node(^"MissionManager").call(&"load_mission", id) == null:
		_failed.append("%s: the mission does not load (see the errors above)" % id)
		return
	var world: Node3D = await _make_world()
	if reload_at != &"":
		var error: Array[String] = []
		world = await _save_and_load(world, id, reload_at, error)
		if not error.is_empty():
			_failed.append("%s: %s" % [full_name, error[0]])
			print("  FAIL  %-14s %s" % [full_name, error[0]])
			world.queue_free()
			await process_frame
			return
	var bot: Node = (load("res://missions/stage/mission_bot.gd") as GDScript).new() as Node
	bot.set("verbose", _verbose)
	(root.get_tree().get_first_node_in_group(&"mission_stage").get("scenes") as Node).set("checks_views", true)
	bot.set("variant", StringName(String(full_name).get_slice("@", 1)) if "@" in String(full_name) else &"")
	world.add_child(bot)
	var picture: Callable = _picture.bind(world, id)
	var stage: Node = root.get_tree().get_first_node_in_group(&"mission_stage")
	if not _shots_dir.is_empty():
		stage.connect(&"step_staged", picture)
		bot.set("scene_shot_s", SHOT_S * 1.6)
		(stage.get("scenes") as Node).connect(&"shot_started", func(index: int) -> void:
			await create_timer(SHOT_S).timeout
			_picture(StringName("scene_%s_%d" % [str((root.get_node(^"MissionManager").call(&"get_current_step_id"))), index]), world, id, 1))
	var manager: Node = root.get_node(^"MissionManager")
	if _from != &"":
		manager.call(&"start_mission", id, true)
		manager.call(&"jump_to_step", _from)
	bot.call(&"play", id)
	var ticks: int = 0
	while bool(bot.get("is_playing")) and float(ticks) / float(Engine.physics_ticks_per_second) < LIMIT_S:
		await physics_frame
		ticks += 1
		if _every_s > 0.0 and not _shots_dir.is_empty() and ticks % maxi(1, int(_every_s * float(Engine.physics_ticks_per_second))) == 0:
			_picture(StringName("t%03d" % int(float(ticks) / float(Engine.physics_ticks_per_second))), world, id, 0)
		if _until != &"" and (manager.call(&"get_current_step_id") as StringName) == _until:
			bot.call(&"stop")
			manager.call(&"abandon_mission")
			bot.set("report", {"ok": true, "step": _until, "reason": "", "seconds": 0.0, "helped": bot.get("helped")})
	var report: Dictionary = bot.get("report") as Dictionary
	if report.is_empty():
		report = {"ok": false, "step": "?", "reason": "longer than %d s" % int(LIMIT_S), "seconds": LIMIT_S, "helped": 0}
	var real_s: float = float(Time.get_ticks_msec() - before) / 1000.0
	if bool(report["ok"]):
		_passed += 1
		var result: Dictionary = root.get_node(^"MissionManager").get("last_result") as Dictionary
		print("  PASS  %-14s %5.0f s played, %3.0f s real, helped %d times, score %d" % [full_name, float(report["seconds"]), real_s, int(report["helped"]), int(result.get("score", 0))])
		for note: Variant in report.get("notes", []) as Array:
			print("        %s" % note)
		var missed: Array[String] = _missed_goals(manager.call(&"load_mission", id) as Resource, result)
		if not missed.is_empty():
			print("        without: %s" % ", ".join(missed))
	else:
		_failed.append("%s at step %s: %s" % [full_name, report["step"], report["reason"]])
		print("  FAIL  %-14s at step %s: %s (%.0f s played, %.0f s real)" % [full_name, report["step"], report["reason"], float(report["seconds"]), real_s])
		print(_describe(world, stage))
		if not _shots_dir.is_empty():
			_picture(&"failed", world, id)
	# The mission cleans up after itself: nothing of it stays.
	if bool(report["ok"]):
		stage.call(&"clear_leftovers")
		await process_frame
		await process_frame
		var left: int = (stage.get_node(^"Cast") as Node).get_child_count()
		if left > 0:
			_passed -= 1
			_failed.append("%s: %d nodes left on stage" % [full_name, left])
	bot.queue_free()
	world.queue_free()
	await process_frame
	await process_frame


func _make_world() -> Node3D:
	var world: Node3D = (load("res://world/game/game_world.tscn") as PackedScene).instantiate() as Node3D
	world.set("show_briefing", false)
	world.set("capture_mouse", false)
	world.set("stream_with_threads", false)
	root.add_child(world)
	for i: int in SETTLE_FRAMES:
		await physics_frame
	return world


## Plays up to a step, saves (as text, like the file), throws the world and every system away, loads and comes back.
func _save_and_load(world: Node3D, id: StringName, at_step: StringName, error: Array[String]) -> Node3D:
	var manager: Node = root.get_node(^"MissionManager")
	var bot: Node = (load("res://missions/stage/mission_bot.gd") as GDScript).new() as Node
	bot.set("verbose", _verbose)
	world.add_child(bot)
	bot.call(&"play", id)
	while bool(bot.get("is_playing")) and (manager.call(&"get_current_step_id") as StringName) != at_step:
		await physics_frame
	for i: int in RELOAD_WAIT_FRAMES:
		await physics_frame
	var step_now: StringName = manager.call(&"get_current_step_id") as StringName
	bot.call(&"stop")
	if step_now != at_step:
		error.append("never waited at step %s (at %s)" % [at_step, step_now])
		return world
	var saver: Node = root.get_node(^"SaveSystem")
	var text: String = JSON.stringify(saver.call(&"collect_save_data", 1))
	var kept: Array = ((manager.get("checkpoint") as Dictionary)["stage"] as Dictionary).get("player", [0.0, 0.0, 0.0]) as Array
	world.queue_free()
	await process_frame
	await process_frame
	(load("res://missions/mission_setup.gd") as GDScript).call(&"reset_all")
	saver.call(&"apply_save_data", JSON.parse_string(text) as Dictionary)
	world = await _make_world()
	if (manager.call(&"get_current_step_id") as StringName) != at_step:
		error.append("after the load at step '%s' instead of %s" % [manager.call(&"get_current_step_id"), at_step])
	var here: Vector3 = world.call(&"get_player_position") as Vector3
	if here.distance_to(Vector3(float(kept[0]), float(kept[1]), float(kept[2]))) > 6.0:
		error.append("after the load at %s instead of %s" % [here.snappedf(0.1), kept])
	if error.is_empty() and _verbose:
		print("  == saved and loaded at %s ==" % at_step)
	return world


func _describe(world: Node3D, stage: Node) -> String:
	var manager: Node = root.get_node(^"MissionManager")
	var lines: Array[String] = ["        player %s, driving %s, hour %.1f, hint: %s" % [(world.call(&"get_player_position") as Vector3).snappedf(0.1),
			world.get("driving"), float(root.get_node(^"TimeWeather").get("hour")), str(manager.call(&"get_hint_text"))]]
	var names: Array[String] = []
	for actor_id: StringName in stage.call(&"get_actor_ids"):
		var node: Node3D = stage.call(&"actor", actor_id) as Node3D
		names.append("%s %s" % [actor_id, node.global_position.snappedf(0.1)])
	lines.append("        on stage: %s" % ", ".join(names))
	lines.append("        settled: %s" % str(stage.get("resolved")))
	if _dump:
		lines.append(JSON.stringify(manager.call(&"get_save_state"), "  "))
	return "\n".join(lines)


func _picture(step_id: StringName, _world: Node3D, id: StringName, after_frames: int = 12) -> void:
	for i: int in after_frames:
		await process_frame
	var image: Image = root.get_texture().get_image()
	if image != null:
		image.save_png("%s/%s_%s.png" % [_shots_dir, id, step_id])


## Bonus and hidden goals the bot did not reach (an author wants to see them reached once).
func _missed_goals(data: Resource, result: Dictionary) -> Array[String]:
	var done: Array[String] = []
	for row: Variant in result.get("objectives", []) as Array:
		if bool((row as Dictionary).get("done", false)):
			done.append(str((row as Dictionary).get("text_key", "")))
	var missed: Array[String] = []
	for objective: Resource in data.get("objectives") as Array:
		if not done.has(str(objective.get("text_key"))):
			missed.append(str(objective.get("id")))
	return missed
