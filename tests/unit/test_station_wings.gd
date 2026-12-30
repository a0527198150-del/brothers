extends TestCase
## The rest of the station: every room of all storeys is reached on foot, rooms of the shop open when they are bought,
## the look before and after mission 0.4, power storey by storey, the fuse box, parking places, chairs upstairs that open screens, the camera
## room's chair.

const STAND: String = "res://world/landmarks/station/station_stand.gd"

var _nodes: Array[Node] = []


func before_each() -> void:
	EconomySystem.reset_state()
	StationOps.reset_state()
	MissionManager.reset()


func after_each() -> void:
	for n: Node in _nodes:
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		n.free()
	_nodes.clear()
	EconomySystem.reset_state()
	MissionManager.reset()


func _station(finish: bool = true) -> StationBuilding:
	var s: StationBuilding = StationBuilding.new()
	_nodes.append(s)
	add_child(s)
	if finish:
		s.finish_wings()
	return s


func test_every_room_is_reached_on_foot() -> void:
	var script: GDScript = load(STAND) as GDScript
	var ground: StaticBody3D = ReachFlood.make_ground(script, script.call(&"get_size"))
	var stand: Landmark = script.new() as Landmark
	_nodes.append(ground)
	_nodes.append(stand)
	add_child(ground)
	add_child(stand)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var r: Dictionary = ReachFlood.check_landmark(stand)
	assert_true(r["ok"], "not reached: %s" % str(r["missing"]))


func test_closed_rooms_are_barred() -> void:
	var s: StationBuilding = _station()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var flood: ReachFlood = ReachFlood.new(s.get_world_3d().direct_space_state, AABB(Vector3(-24.0, 0.0, -62.0), Vector3(48.0, 0.0, 66.0)))
	for d: LandmarkDoor in s.wings.get_doors():
		for leaf: Node in d.get_children():
			if leaf is CollisionObject3D:
				flood.ignore.append((leaf as CollisionObject3D).get_rid())
	flood.run(StationBuilding.SPOTS[&"player_start"])
	for id: StringName in [&"power_room", &"evidence_store", &"office", &"detectives", &"archive", &"rest_room", &"roof"]:
		assert_true(flood.is_reached(StationWings.SPOTS[id]), "%s is open from the start" % id)
	for id2: StringName in [&"range", &"armory_2", &"cells_2", &"briefing", &"dispatch", &"interrogation", &"lab", &"camera_room", &"clinic", &"gym", &"drone_room"]:
		assert_false(flood.is_reached(StationWings.SPOTS[id2]), "%s is boarded up" % id2)


func test_buying_opens_a_room() -> void:
	var s: StationBuilding = _station()
	var seen: Array = []
	s.room_changed.connect(func(id: StringName, built: bool) -> void: seen.append([id, built]))
	assert_true(s.wings.kit.is_shown(&"before_clinic") and not s.wings.kit.is_shown(&"after_clinic"), "boards first")
	EconomySystem.owned_items["clinic"] = 1
	EconomySystem.purchase_made.emit(&"clinic", 14000)
	assert_true(not s.is_room_built(&"clinic"), "bought, but the workmen need their time (StationOps)")
	s.set_room_built(&"clinic", true)
	assert_true(s.wings.kit.is_shown(&"after_clinic") and not s.wings.kit.is_shown(&"before_clinic"), "beds and light")
	assert_eq(s.wings.kit.lights.get_state(&"clinic"), LandmarkLights.State.ON)
	assert_true(seen.has([&"clinic", true]), "signal")
	s.set_room_built(&"clinic", false)
	assert_true(s.wings.kit.is_shown(&"before_clinic"), "and back (a loaded older game)")
	for item: ShopItemData in EconomySystem.get_items_in_category(&"room"):
		s.set_room_built(item.item_id, true)
		assert_true(s.is_room_built(item.item_id), "known: %s" % item.item_id)
		if not [&"monitor_corner", &"youth_club", &"harbor_substation", &"district_substation"].has(item.item_id):
			assert_true(StationWings.ROOMS.has(item.item_id), "%s has a room here" % item.item_id)


func test_club_renovation_reaches_the_club() -> void:
	var m: LandmarkManager = LandmarkManager.new()
	m.threaded = false
	_nodes.append(m)
	add_child(m)
	m.setup(LandmarksSouthQuarter.ENTRIES)
	var s: StationBuilding = _station(false)
	s.set_room_built(&"youth_club", true)
	assert_eq(m.get_state(&"club", &"set:renovated"), true, "bought at the station, seen at the club")
	assert_eq(m.get_state(&"club", &"set:old"), false)
	m.reset_states(&"club")


func test_rooms_bought_before_the_wings_are_up() -> void:
	var s: StationBuilding = _station(false)
	assert_false(s.are_wings_ready(), "made on a worker thread")
	s.set_room_built(&"gym", true)
	var t0: int = Time.get_ticks_msec()
	while not s.are_wings_ready() and Time.get_ticks_msec() - t0 < 8000:
		await get_tree().process_frame
	assert_true(s.are_wings_ready(), "ready after %d ms" % (Time.get_ticks_msec() - t0))
	assert_true(s.wings.kit.is_shown(&"after_gym"), "the gym is open")
	assert_true(s.get_node_or_null(^"Shut") == null or s.get_node(^"Shut").is_queued_for_deletion(), "the stair hall is open")


func test_restored_after_mission_0_4() -> void:
	var s: StationBuilding = _station()
	var sign_mat: ShaderMaterial = (s.get_node(^"Exterior/StationSign") as MeshInstance3D).material_override as ShaderMaterial
	assert_near(sign_mat.get_shader_parameter(&"night_energy"), 0.0, 0.001, "the sign is dark")
	assert_true((s.get_node(^"WindowBoards") as Node3D).visible, "planks on the windows")
	assert_true(s.wings.kit.is_shown(&"before_restore"), "sheets in the office")
	MissionManager.mission_completed.emit(&"m_0_4")
	assert_false(s.run_down, "restored")
	assert_true(float(sign_mat.get_shader_parameter(&"night_energy")) > 1.0, "the sign is lit")
	assert_false((s.get_node(^"WindowBoards") as Node3D).visible, "planks gone")
	assert_true(s.wings.kit.is_shown(&"after_restore") and not s.wings.kit.is_shown(&"before_restore"), "office in use")
	assert_eq(s.wings.kit.lights.get_state(&"office"), LandmarkLights.State.ON)


func test_power_comes_back_storey_by_storey() -> void:
	var s: StationBuilding = _station()
	var l: LandmarkLights = s.wings.kit.lights
	assert_eq(l.get_state(&"hall_1"), LandmarkLights.State.OFF, "dark upstairs")
	assert_eq(l.get_state(&"power"), LandmarkLights.State.DIM, "an emergency lamp in the fuse box room")
	s.set_floor_power(-1, true)
	assert_eq(l.get_state(&"power"), LandmarkLights.State.ON)
	assert_eq(l.get_state(&"hall_1"), LandmarkLights.State.OFF)
	var before: float = s.lights[0].light_energy
	s.set_floor_power(0, true)
	assert_true(s.lights[0].light_energy > before, "ground floor")
	s.set_floor_power(1, true)
	assert_eq(l.get_state(&"hall_1"), LandmarkLights.State.ON)
	var panel: Interactable = s.get_power_panel()
	assert_not_null(panel, "the fuse box")
	assert_true(panel.global_position.y < -1.5 and not panel.enabled, "in the basement, off until the mission")


func test_parking_places_grow() -> void:
	var s: StationBuilding = _station()
	assert_eq(s.get_parking_places().size(), 4)
	s.set_room_built(&"parking_1", true)
	assert_eq(s.get_parking_places().size(), 10)
	s.set_room_built(&"parking_2", true)
	var all: Array[Transform3D] = s.get_parking_places()
	assert_eq(all.size(), 20)
	for a: int in all.size():
		for b: int in a:
			assert_true(all[a].origin.distance_to(all[b].origin) > 2.9, "places %d and %d do not overlap" % [b, a])


func test_desks_upstairs_open_screens_when_somebody_listens() -> void:
	var s: StationBuilding = _station()
	var item: Interactable = s.wings.get_interactable(&"terminal_office")
	s.set_run_down(false)
	assert_false(item.enabled, "nobody listens: no prompt")
	var got: Array[StringName] = []
	s.connect_terminals(func(id: StringName) -> void: got.append(id))
	assert_true(item.enabled, "now there is one")
	assert_false(s.wings.get_interactable(&"terminal_lab").enabled, "no laboratory yet")
	item.interaction_completed.emit(null)
	assert_eq(got, [&"office"] as Array[StringName])
	s.set_room_built(&"camera_room", true)
	var seat: Interactable = s.wings.get_interactable(&"camera_seat")
	assert_true(seat.enabled and seat.is_in_group(StationMonitorSeat.CAMERA_SEATS), "the big chair in the camera room")


func test_garage_gate_opens_after_the_garage_is_bought() -> void:
	var s: StationBuilding = _station()
	var gate: LandmarkDoor = s.wings.get_door(&"garage_gate")
	assert_true(gate.locked, "stuck")
	s.set_room_built(&"garage", true)
	assert_false(gate.locked, "Buddy repaired it")
	gate.set_open_immediate(true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(6.5, 1.6, -18.0), Vector3(6.5, 1.6, -26.0), Constants.PHYSICS_LAYER_WORLD)
	assert_true(s.get_world_3d().direct_space_state.intersect_ray(q).is_empty(), "a car can drive out")


## The officer himself, with the keys, through waypoints (local x / z), doors with E. Returns where he ended (local).
func _walk(s: StationBuilding, from: Vector3, points: PackedVector2Array) -> Vector3:
	var player: PlayerController = (load("res://actors/player/player.tscn") as PackedScene).instantiate() as PlayerController
	_nodes.append(player)
	add_child(player)
	player.global_position = from
	Engine.time_scale = 5.0
	for p: Vector2 in points:
		var frames: int = 0
		while frames < 500:
			var here: Vector2 = Vector2(player.global_position.x, player.global_position.z)
			if here.distance_to(p) < 0.35:
				break
			var dir: Vector2 = p - here
			player.set_view(atan2(-dir.x, -dir.y), 0.0)
			Input.action_press(&"move_forward")
			for d: LandmarkDoor in s.wings.get_doors():
				if not d.is_open() and not d.locked and d.usable and d.global_position.distance_to(player.global_position) < 1.6:
					d.use(player)
			await get_tree().physics_frame
			frames += 1
		if frames >= 500:
			break
	Input.action_release(&"move_forward")
	Engine.time_scale = 1.0
	return player.global_position


func test_officer_walks_down_to_the_fuse_box() -> void:
	var s: StationBuilding = _station()
	await get_tree().physics_frame
	var end: Vector3 = await _walk(s, Vector3(-3.1, 0.6, -8.8), PackedVector2Array([Vector2(-3.1, -10.6), Vector2(-2.7, -11.3), Vector2(-2.7, -15.2), Vector2(-1.0, -15.2),
			Vector2(-1.0, -11.0), Vector2(-3.0, -9.8), Vector2(-5.0, -10.0), Vector2(-7.0, -10.0), Vector2(-9.6, -9.6)]))
	assert_true(end.distance_to(StationWings.SPOTS[&"power_room"]) < 1.2, "in the fuse box room: %s" % end)


func test_officer_walks_up_to_the_roof() -> void:
	var s: StationBuilding = _station()
	await get_tree().physics_frame
	var up: PackedVector2Array = PackedVector2Array([Vector2(-1.0, -10.9), Vector2(-1.0, -15.2), Vector2(-2.7, -15.2), Vector2(-2.7, -11.0)])
	var way: PackedVector2Array = up.duplicate()
	way.append_array(up)
	way.append_array(up)
	way.append_array(PackedVector2Array([Vector2(-1.2, -10.4), Vector2(1.4, -10.4)]))
	var end: Vector3 = await _walk(s, Vector3(-3.1, 0.6, -10.7), way)
	assert_true(end.y > StationWings.ROOF_Y - 0.2 and end.x > 0.8, "on the roof: %s" % end)
