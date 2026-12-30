extends Node
## Pictures of the station game inside the real world (not part of the game):
##   xvfb-run godot --path . --rendering-driver opengl3 res://tests/play/station_world_preview.tscn -- --shots=lobby,cells --out=/tmp/shots

const GAME_WORLD_SCENE: String = "res://world/game/game_world.tscn"
const NEW_GAME: GDScript = preload("res://ui/menus/new_game.gd")
## shot -> [eye (station local), looks at (station local), hour].
const VIEWS: Dictionary[String, Array] = {
	"lobby": [Vector3(3.6, 2.2, -1.6), Vector3(-2.6, 1.0, -4.6), 11.0], "cells": [Vector3(-7.6, 2.1, -13.4), Vector3(-9.6, 1.1, -21.0), 11.0],
	"corridor_east": [Vector3(2.0, 2.1, -8.9), Vector3(12.0, 1.2, -8.6), 11.0], "corridor_west": [Vector3(-2.0, 2.1, -8.7), Vector3(-12.0, 1.0, -8.9), 11.0],
	"garage": [Vector3(6.5, 2.4, -17.0), Vector3(0.4, 1.1, -12.6), 11.0], "board": [Vector3(-3.9, 2.0, -8.0), Vector3(-5.1, 1.9, -10.0), 11.0],
}

var world: GameWorld = null
var link: StationLink = null
var camera: Camera3D = null
var out: String = "/tmp/shots"
var shots: PackedStringArray = PackedStringArray()


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=").split(",")
		elif arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	NEW_GAME.apply_new_game("יוסף חיים", "שגיא")
	for id: StringName in [&"m_0_1", &"m_0_2", &"m_0_3", &"m_0_4", &"m_1_1", &"m_1_2", &"m_1_3"]:
		MissionManager.completed_missions.append(id)
	TimeWeather.set_clock_paused(true)
	world = (load(GAME_WORLD_SCENE) as PackedScene).instantiate() as GameWorld
	world.show_briefing = false
	world.enable_autosave = false
	world.capture_mouse = false
	world.restore_saved_state = false
	world.record_world_state = false
	world.stream_with_threads = false
	add_child(world)
	await get_tree().process_frame
	link = get_tree().get_first_node_in_group(StationLink.GROUP)
	world.station.set_run_down(false)
	camera = Camera3D.new()
	camera.fov = 68.0
	camera.cull_mask = Constants.PLAYER_CAMERA_CULL_MASK
	add_child(camera)
	camera.current = true
	for shot: String in shots:
		await _take(shot)
	get_tree().quit()


func _frames(count: int) -> void:
	for _n: int in count:
		await get_tree().process_frame


func _look(eye: Vector3, target: Vector3) -> void:
	camera.global_position = eye
	camera.look_at(target)
	camera.current = true


func _take(shot: String) -> void:
	if VIEWS.has(shot):
		var view: Array = VIEWS[shot]
		TimeWeather.set_hour(view[2])
		if shot == "cells" or shot == "lobby":
			for index: int in 6:
				StationOps.booking.add_arrest({"look_seed": 100 + index * 37, "charges": ["theft"]})
			for record: Dictionary in StationOps.booking.records.duplicate():
				if str(record["stage"]) == "scene":
					StationOps.booking.load_in_car(StationData.i(record["id"]))
			for id: int in StationOps.booking.deliver_car().slice(0, 4):
				StationOps.booking.auto_book(id, 8)
		_look(world.station.to_global(view[0]), world.station.to_global(view[1]))
	match shot:
		"toasts":
			_look(world.station.to_global(Vector3(3.0, 2.2, 14.0)), world.station.to_global(Vector3(0.0, 2.5, 0.0)))
			StationOps.notice.emit("NOTICE_ARREST", {"name": "קורט ווקר"})
			StationOps.notice.emit("NOTICE_SEARCHED", {"items": "ארנק, כרטיס אוטובוס, שעון גנוב"})
			StationOps.notice.emit("NOTICE_EVIDENCE", {"name_key": "EV_LEDGER"})
			RankSystem.add_xp(&"debug", 150)
			await _frames(70)
		"chapter":
			_look(world.station.to_global(Vector3(3.0, 2.2, 14.0)), world.station.to_global(Vector3(0.0, 2.5, 0.0)))
			link.toasts.show_card(tr("CHAPTER_NUMBER_1"), tr("CHAPTER_TITLE_1"), tr("CHAPTER_LINE_1"))
			await _frames(70)
		"stamina":
			_look(world.station.to_global(Vector3(3.0, 2.2, 14.0)), world.station.to_global(Vector3(0.0, 2.5, 0.0)))
			var body: PlayerCondition = link.get_node(^"PlayerCondition")
			StationOps.form.energy = 40.0
			body.stamina = 16.0
			body.step(0.3)
			body.set_physics_process(false)
		"hotspot", "jimmy", "club":
			TimeWeather.set_hour(22.0 if shot == "jimmy" else 12.0)
			var at: Vector3 = StationOps.city.get_spot_position(&"hs_0_1") if shot == "hotspot" else StreetPoints.JIMMY_CORNERS[0]["at"] if shot == "jimmy" else link.get_location(&"loc_club")
			world.player.global_position = at + Vector3(0.0, 0.4, 9.0)
			world.streamer.update_now()
			await _frames(6)
			if shot == "hotspot":
				link.hot_spots.spawn(&"hs_0_1")
			await _frames(40)
			var who: Node3D = link.hot_spots.active["men"][0] if shot == "hotspot" else link.street.jimmy if shot == "jimmy" else link.street.gavriel
			if who == null:
				print("nobody at ", shot)
				return
			_look(who.global_position + Vector3(2.0, 1.9, 4.2) * (1.4 if shot == "hotspot" else 0.8), who.global_position + Vector3(0.0, 1.1, 0.0))
	if shot.begins_with("street-") or shot.begins_with("mural") or shot.begins_with("court") or shot.begins_with("stall") or shot.begins_with("tag") or shot.begins_with("shutter"):
		await _shoot_street(shot)
	if shot.begins_with("gallery"):
		_build_gallery(int(shot.trim_prefix("gallery")))
	if shot.begins_with("perf"):
		await _measure(shot)
	await _frames(50)
	get_viewport().get_texture().get_image().save_png("%s/w_%s.png" % [out, shot])
	print("shot ", shot)


## The same corner at a crime level: "street-85", "mural-0", "court-10", "stall-40".
func _shoot_street(shot: String) -> void:
	var parts: PackedStringArray = shot.split("-")
	TimeWeather.set_hour(13.0 if parts.size() < 3 else 21.0)
	CrimeSystem.boss_free[0] = false
	CrimeSystem.set_crime(0, float(parts[1]))
	link.find_child("Neighbourhood", false, false).call(&"rebuild")
	var at: Vector3 = Vector3(1486.0, 0.3, 1881.0)
	world.player.global_position = at
	world.streamer.update_now()
	var hood: Neighbourhood = link.find_child("Neighbourhood", false, false) as Neighbourhood
	await _frames(30)
	while hood.states.size() < world.streamer.loaded.size():
		await _frames(5)
	await _frames(40)
	var state: NeighbourhoodState = hood.states.values()[0]
	print(shot, " tags ", state.count_on(&"tag"), "/", state.count_all(&"tag"), " shutters ", state.count_on(&"shutter"), "/", state.count_all(&"shutter"), " dead lamps ", state.count_on(&"dead_lamp"), "/", state.count_all(&"dead_lamp"), " things ", state.items.size())
	match parts[0]:
		"street":
			_look(at + Vector3(0.0, 2.3, -17.0), at + Vector3(-21.0, 1.6, 2.0))
		_:
			var prop: StringName = {"mural": &"mural", "court": &"court_net", "stall": &"food_stall", "tag": NeighbourhoodState.TAG, "shutter": NeighbourhoodState.SHUTTER}[parts[0]]
			for candidate: NeighbourhoodState in hood.states.values():
				for item: NeighbourhoodState.Item in candidate.items:
					if item.prop == prop and (item.on or prop == NeighbourhoodState.SHUTTER):
						var place: Transform3D = (candidate.global_transform * item.at).orthonormalized()
						world.player.global_position = place * Vector3(1.0, 0.3, 10.0)
						world.streamer.update_now()
						await _frames(20)
						_look(place * Vector3(3.0, 2.2, 9.0), place * Vector3(0.0, 1.4, 0.0))
						return


## "perf-85": what the look of the neighbourhood costs from the player's own camera at a crossing (draw calls, triangles).
func _measure(shot: String) -> void:
	GameState.apply_quality_level(Constants.QUALITY_LOW)
	await _shoot_street("street-%s" % shot.trim_prefix("perf-"))
	var hood: Neighbourhood = link.find_child("Neighbourhood", false, false) as Neighbourhood
	hood.set_process(false)
	var cells: int = 0
	var slowest: int = 0
	var start: int = Time.get_ticks_usec()
	for state: NeighbourhoodState in hood.states.values():
		state._dirty.assign(state._cells.keys())
		var before: int = Time.get_ticks_usec()
		while state.build_next(world.player.global_position):
			slowest = maxi(slowest, Time.get_ticks_usec() - before)
			before = Time.get_ticks_usec()
			cells += 1
	print("perf %s cells %d in %d us, the slowest %d us" % [shot, cells, Time.get_ticks_usec() - start, slowest])
	await _frames(30)
	for turn: int in 4:
		var eye: Vector3 = Vector3(1486.0, 2.4, 1881.0)
		_look(eye, eye + Vector3.FORWARD.rotated(Vector3.UP, float(turn) * PI * 0.5) * 20.0 + Vector3(0.0, -0.6, 0.0))
		for shown: bool in [true, false]:
			for state: NeighbourhoodState in hood.states.values():
				state.visible = shown
			await _frames(6)
			print("perf %s turn %d look %s draw calls %d triangles %d" % [shot, turn, "on" if shown else "off", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	hood.set_process(true)


func _build_gallery(page: int) -> void:
	TimeWeather.set_hour(12.0)
	var kinds: Array = StreetProps.SOLID_SIZES.keys() if page == 1 else [&"trash_bags", &"flower_box", &"mural", &"court_net", &"bunting", &"wall_lantern", &"string_lights", &"city_flag", &"closed_sign", &"bike"]
	var root: Node3D = world.world_root
	var at: Vector3 = world.station.to_global(Vector3(-9.0, 0.1, 9.5))
	for index: int in kinds.size():
		var prop: MeshInstance3D = MeshInstance3D.new()
		prop.mesh = StreetProps.get_mesh(kinds[index])
		root.add_child(prop)
		prop.global_position = at + Vector3(float(index % 6) * 3.4, 1.8 if kinds[index] == &"wall_lantern" else 0.0, float(floori(float(index) / 6.0)) * 4.0)
	_look(at + Vector3(8.5, 4.6, 16.0), at + Vector3(8.5, 0.6, 2.5))
