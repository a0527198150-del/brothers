extends TestCase
## InteriorKit: rooms, walls with openings, doors with locks, ladders, lifts, light zones, parts that are shown and
## hidden, and what landmark scripts must not do (name an autoload: the city generator loads them without autoloads).

const KIT_DIR: String = "res://world/landmarks/"
const WORLD_MASK: int = 1

var _node: Landmark


func after_each() -> void:
	if _node != null:
		remove_child(_node)
		_node.free()
		_node = null
	GameState.set_flag(&"test_landmark_key", false)
	EconomySystem.reset_state()


class TwoRooms:
	extends Landmark

	static func get_size() -> Vector2:
		return Vector2(16.0, 12.0)

	static func get_spots() -> Dictionary[StringName, Vector3]:
		return {&"door": Vector3(-4.0, 0.16, 1.0), &"hall": Vector3(-4.0, 0.16, -4.0), &"store": Vector3(4.0, 0.16, -4.0), &"upstairs": Vector3(-6.4, 3.6, -9.0), &"roof": Vector3(4.0, 6.9, -4.0)}

	func _build_landmark() -> void:
		var k: InteriorKit = make_kit(3)
		k.begin_storey(0, 0.16, 3.1, 0.34)
		k.room(&"hall", Rect2(-8.0, -11.0, 8.0, 11.0), {"level": 0.8, "day": 0.3})
		k.room(&"store", Rect2(0.0, -11.0, 8.0, 11.0), {"level": 0.6, "day": 0.0})
		k.opening(&"door", Vector2(-4.0, 0.0), 1.2, {"id": &"front"})
		k.opening(&"door", Vector2(0.0, -4.0), 1.2, {"id": &"store", "locked": true, "key_flag": &"test_landmark_key"})
		k.opening(&"window", Vector2(4.0, 0.0), 1.6)
		k.ceiling_hole(Rect2(-7.6, -8.4, 3.0, 5.0))
		k.build_storey(0.0)
		k.enter(&"hall")
		k.stairs_u(Rect2(-7.6, -8.4, 3.0, 5.0), PI, 3.6)
		k.lamp(&"tube", Vector2(-2.0, -3.0))
		k.begin_set(&"extra", false)
		k.put(&"crate", Vector3(-1.4, 0.0, -9.0))
		k.interact(&"extra_use", Vector3(-1.4, 1.0, -8.4), "LM_DOOR_OPEN")
		k.end_set()
		k.enter(&"store")
		k.lamp(&"panel", Vector2(4.0, -6.0))
		k.begin_storey(1, 3.6, 2.9, 0.3)
		k.room(&"upper", Rect2(-8.0, -11.0, 16.0, 11.0), {"level": 0.7})
		k.floor_hole(Rect2(-7.6, -8.4, 3.0, 5.0))
		k.build_storey(3.6)
		k.enter_outside(0.16)
		k.roof(Rect2(-8.0, -11.0, 16.0, 11.0), 6.9)
		k.ladder(Vector3(3.0, 0.0, 0.12), 0.0, 6.9, {"top_exit": Vector3(0.0, 6.9, -1.6)})


func _spawn() -> TwoRooms:
	var t: TwoRooms = TwoRooms.new()
	_node = t
	add_child(t)
	return t


func _give(item: StringName) -> void:
	EconomySystem.owned_items[String(item)] = 1


func _blocked(from: Vector3, to: Vector3, mask: int = 1) -> bool:
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, mask)
	return not _node.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func test_rooms_have_walls_and_openings_go_through() -> void:
	var t: TwoRooms = _spawn()
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_true(_blocked(Vector3(-6.0, 1.2, 1.0), Vector3(-6.0, 1.2, -1.0)), "outside wall stops a ray")
	assert_true(_blocked(Vector3(-1.0, 1.2, -9.0), Vector3(1.0, 1.2, -9.0)), "wall between the rooms")
	assert_false(_blocked(Vector3(4.0, 1.5, 1.0), Vector3(4.0, 1.5, -1.0)), "one looks through a window")
	assert_true(_blocked(Vector3(4.0, 1.5, 1.0), Vector3(4.0, 1.5, -1.0), InteriorKit.SEE_THROUGH_LAYER), "but nobody walks through its glass")
	assert_true(_blocked(Vector3(-4.0, 1.2, 1.0), Vector3(-4.0, 1.2, -1.0)), "a shut door is solid")
	t.get_door(&"front").set_open_immediate(true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_false(_blocked(Vector3(-4.0, 1.2, 1.0), Vector3(-4.0, 1.2, -1.0)), "an open door is not")
	assert_true(_blocked(Vector3(4.0, 3.0, -4.0), Vector3(4.0, 4.0, -4.0)) and _blocked(Vector3(4.0, 5.0, -4.0), Vector3(4.0, 8.0, -4.0)), "floor above and roof are solid")


func test_everything_is_reached_by_walking() -> void:
	var t: TwoRooms = TwoRooms.new()
	_node = t
	var ground: StaticBody3D = ReachFlood.make_ground(t.get_script() as GDScript, Vector2(16.0, 12.0))
	add_child(ground)
	add_child(t)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var r: Dictionary = ReachFlood.check_landmark(t)
	assert_true(r["ok"], "not reached: %s" % str(r["missing"]))
	remove_child(ground)
	ground.free()


func test_door_locks_key_pick_ram() -> void:
	var t: TwoRooms = _spawn()
	await get_tree().process_frame
	var d: LandmarkDoor = t.get_door(&"store")
	assert_eq(d.get_state(), "locked")
	assert_eq(d.get_unlock_method(), LandmarkDoor.METHOD_NONE, "nothing in his hands")
	d.use(null)
	assert_true(d.locked, "without a key it stays locked")
	GameState.set_flag(&"test_landmark_key", true)
	d.refresh_prompt()
	assert_eq(d.interactable.prompt_key, LandmarkDoor.PROMPT_KEY)
	d.use(null)
	assert_false(d.locked, "the key opens it")
	d.set_open_immediate(false)
	d.set_locked(true)
	GameState.set_flag(&"test_landmark_key", false)
	_give(LandmarkDoor.ITEM_LOCKPICKS)
	assert_eq(d.get_unlock_method(), LandmarkDoor.METHOD_PICK, "lock picking set")
	d.pickable = false
	_give(LandmarkDoor.ITEM_RAM)
	assert_eq(d.get_unlock_method(), LandmarkDoor.METHOD_BREACH, "the ram")
	d.breach(null)
	assert_eq(d.get_state(), "broken")


func test_door_opens_in_time_and_reports_its_state() -> void:
	var t: TwoRooms = _spawn()
	await get_tree().process_frame
	var seen: Array = []
	t.state_changed.connect(func(key: StringName, value: Variant) -> void: seen.append([key, value]))
	var d: LandmarkDoor = t.get_door(&"front")
	d.use(null)
	var frames: int = 0
	while d.open_ratio < 0.99 and frames < 120:
		await get_tree().physics_frame
		frames += 1
	assert_true(d.is_open() and d.open_ratio > 0.99, "open after %d frames" % frames)
	assert_true(seen.has([&"door:front", "open"]), "landmark says so: %s" % str(seen))
	t.set_state(&"door:front", "locked")
	assert_true(d.locked and not d.is_open(), "set_state locks it")


func test_light_zones_and_pool() -> void:
	var t: TwoRooms = _spawn()
	await get_tree().process_frame
	var l: LandmarkLights = t.kit.lights
	assert_true(l.has_zone(&"hall") and l.has_zone(&"store"), "a zone per room")
	t.set_state(&"lights:store", "off")
	assert_eq(l.get_state(&"store"), LandmarkLights.State.OFF)
	assert_eq(l.get_state(&"hall"), LandmarkLights.State.ON)
	t.set_state(&"lights", "blackout")
	assert_eq(l.get_state(&"hall"), LandmarkLights.State.BLACKOUT)
	t.set_state(&"lights", "on")
	for k: int in 8:
		t.kit.runtime.tick(Vector3(-2.0, 1.6, -3.0), 0.2)
		l.fade(0.5)
	assert_true(l.get_lit_count() > 0 and l.get_lit_count() <= LandmarkLights.POOL_SIZE, "few real lights: %d" % l.get_lit_count())
	for light: OmniLight3D in l.pool:
		assert_false(light.shadow_enabled, "no shadows from lamps")


func test_sets_hide_meshes_collision_and_prompts() -> void:
	var t: TwoRooms = _spawn()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var use: Interactable = t.get_interactable(&"extra_use")
	assert_false(t.kit.is_shown(&"extra"), "hidden at first")
	assert_false(use.enabled, "nothing to press")
	assert_false(_blocked(Vector3(-1.4, 0.5, -7.6), Vector3(-1.4, 0.5, -9.2)), "no crate yet")
	t.set_state(&"set:extra", true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	assert_true(use.enabled and _blocked(Vector3(-1.4, 0.5, -7.6), Vector3(-1.4, 0.5, -9.2)), "crate and prompt are there")


func test_storeys_that_nobody_sees_are_not_drawn() -> void:
	var t: TwoRooms = _spawn()
	await get_tree().process_frame
	var up: Array = t.kit.runtime.storeys[1]["nodes"]
	t.kit.runtime.tick(Vector3(0.0, 1.6, 12.0), 0.2)
	assert_false((up[0] as Node3D).visible, "no window upstairs: not drawn from the street")
	t.kit.runtime.tick(Vector3(6.0, 1.6, -9.0), 0.2)
	assert_false((up[0] as Node3D).visible, "nor from the ground floor far from the stairs")
	t.kit.runtime.tick(Vector3(-6.0, 1.6, -2.0), 0.2)
	assert_true((up[0] as Node3D).visible, "at the stairs it is")


func test_lift_carries_people() -> void:
	var t: Landmark = Landmark.new()
	_node = t
	var k: InteriorKit = t.make_kit(1)
	k.begin_storey(0, 0.0, 3.0)
	k.room(&"r", Rect2(-3.0, -6.0, 6.0, 6.0))
	var e: LandmarkElevator = k.elevator(Vector2(0.0, -3.0), 0.0, [0.0, 4.0, 8.0] as Array[float])
	add_child(t)
	var man: CharacterBody3D = CharacterBody3D.new()
	var cs: CollisionShape3D = CollisionShape3D.new()
	var cap: CapsuleShape3D = CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.7
	cs.shape = cap
	cs.position.y = 0.86
	man.add_child(cs)
	man.collision_layer = Constants.PHYSICS_LAYER_CHARACTERS
	t.add_child(man)
	man.position = Vector3(0.0, 0.05, -3.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	e.top_allowed = 1
	assert_eq(e.get_top_level(), 1, "the top floor may be closed")
	e.top_allowed = -1
	e.press(1)
	e.press(1)
	var frames: int = 0
	Engine.time_scale = 4.0
	while (e.level != 2 or e.phase != LandmarkElevator.Phase.OPEN) and frames < 900:
		await get_tree().physics_frame
		frames += 1
	Engine.time_scale = 1.0
	assert_eq(e.level, 2, "two presses, two floors (frames %d)" % frames)
	assert_true(man.global_position.y > 7.5, "he came along: y %.2f" % man.global_position.y)


func test_landmark_scripts_name_no_autoload() -> void:
	var bad: Array[String] = []
	var names: PackedStringArray = ["GameState", "MissionManager", "CrimeSystem", "EconomySystem", "RankSystem", "RadioSystem", "TimeWeather", "SaveSystem", "AudioDirector",
			"UIManager", "CameraSystem"]
	var dirs: Array[String] = [KIT_DIR + "kit", KIT_DIR + "south", KIT_DIR + "downtown", KIT_DIR + "station"]
	var files: Array[String] = [KIT_DIR + "landmark.gd", KIT_DIR + "station_building.gd", KIT_DIR + "police_station.gd"]
	for dir: String in dirs:
		for f: String in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				files.append(dir.path_join(f))
	for f: String in files:
		for line: String in FileAccess.get_file_as_string(f).split("\n"):
			var code: String = line.get_slice("#", 0)
			for n: String in names:
				if code.contains(n + "."):
					bad.append("%s: %s" % [f.get_file(), line.strip_edges()])
	assert_true(bad.is_empty(), "use KitServices instead: %s" % str(bad))


func test_every_piece_of_the_catalogs_builds() -> void:
	var t: Landmark = Landmark.new()
	_node = t
	var k: InteriorKit = t.make_kit(1)
	k.begin_storey(0, 0.0, 3.0)
	k.room(&"r", Rect2(-60.0, -60.0, 120.0, 60.0))
	k.build_storey()
	k.enter(&"r")
	var n: int = 0
	for catalog: GDScript in InteriorKit.CATALOGS:
		for m: Dictionary in catalog.get_script_method_list():
			if not String(m["name"]).begins_with("_") and (m["args"] as Array).size() == 2:
				k.put(StringName(m["name"]), Vector3(-55.0 + 10.0 * float(n % 12), 0.0, -5.0 - 5.0 * float(n / 12)))
				n += 1
	assert_true(n > 100, "pieces: %d" % n)
	add_child(t)
	assert_true(t.get_surface_count() < 60, "merged by material: %d surfaces for %d pieces" % [t.get_surface_count(), n])


func test_officer_climbs_the_ladder() -> void:
	var t: TwoRooms = _spawn()
	var ladder: LandmarkLadder = t.kit.ladders[0]
	var player: PlayerController = (load("res://actors/player/player.tscn") as PackedScene).instantiate() as PlayerController
	t.add_child(player)
	player.global_position = ladder.get_bottom() + Vector3.UP * 0.05
	await get_tree().physics_frame
	assert_true(ladder.climb(player, true), "he takes hold of it")
	Engine.time_scale = 5.0
	var frames: int = 0
	while player.global_position.distance_to(ladder.get_top()) > 0.4 and frames < 400:
		await get_tree().physics_frame
		frames += 1
	Engine.time_scale = 1.0
	assert_true(player.global_position.y > 6.6, "on the roof after %d frames: %s" % [frames, player.global_position])
