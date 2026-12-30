extends TestCase
## Every landmark of the South Quarter and the main headquarters: builds, every spot can be walked to from the street,
## few draw calls, doors open, spots declared where the manager and the missions look for them; sight lines that missions
## 0.2 and 1.6 need.

const MAX_SURFACES: int = 420
const HQ: String = "res://world/landmarks/downtown/main_headquarters.gd"

var _nodes: Array[Node] = []


func after_each() -> void:
	for n: Node in _nodes:
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		n.free()
	_nodes.clear()


func _add(node: Node) -> void:
	_nodes.append(node)
	add_child(node)


func _script_of(id: StringName) -> GDScript:
	return load(str(LandmarksSouthQuarter.get_entry(id)["script"])) as GDScript


## Builds the landmark alone on flat ground, sets its open states and floods it.
func _check(script: GDScript) -> void:
	var label: String = script.resource_path.get_file()
	_add(ReachFlood.make_ground(script, script.call(&"get_size")))
	var lm: Landmark = script.new() as Landmark
	_add(lm)
	assert_true(lm.is_built and lm.is_dressed, "%s built" % label)
	var states: Dictionary = script.call(&"get_open_states")
	for key: StringName in states.keys():
		lm.set_state(key, states[key])
	await get_tree().physics_frame
	await get_tree().physics_frame
	var r: Dictionary = ReachFlood.check_landmark(lm)
	assert_true(r["ok"], "%s: not reached %s" % [label, str(r["missing"])])
	assert_true(lm.get_surface_count() > 5 and lm.get_surface_count() < MAX_SURFACES, "%s: %d surfaces" % [label, lm.get_surface_count()])
	for d: LandmarkDoor in lm.get_doors():
		d.apply_state("open")
		assert_true(d.is_open() and not d.locked, "%s: door %s opens" % [label, d.door_id])
		assert_true(d.width >= 1.0 or d.style == &"bars", "%s: door %s is wide enough: %.2f" % [label, d.door_id, d.width])
	var spots: Dictionary = script.call(&"get_spots")
	assert_true(spots.has(&"door"), "%s has the spot 'door'" % label)
	for id: StringName in (script.call(&"get_spot_yaws") as Dictionary).keys():
		assert_true(spots.has(id), "%s: yaw for an unknown spot %s" % [label, id])


func test_grocery() -> void:
	await _check(_script_of(&"grocery"))


func test_warehouse() -> void:
	await _check(_script_of(&"warehouse_st9"))


func test_lookout() -> void:
	await _check(_script_of(&"lookout_st9"))


func test_garage() -> void:
	await _check(_script_of(&"garage_st11"))


func test_club() -> void:
	await _check(_script_of(&"club"))


func test_towers() -> void:
	await _check(_script_of(&"towers"))


func test_bowling_hall() -> void:
	await _check(_script_of(&"bowling_st7"))


func test_flat() -> void:
	await _check(_script_of(&"flat_st7"))


func test_petrol_station() -> void:
	await _check(_script_of(&"petrol_station"))


func test_platform() -> void:
	await _check(_script_of(&"platform_st4"))


func test_attic() -> void:
	await _check(_script_of(&"attic_st2"))


func test_snake_house() -> void:
	await _check(_script_of(&"house_st11"))


func test_headquarters() -> void:
	await _check(load(HQ) as GDScript)


func test_headquarters_phases() -> void:
	var hq: MainHeadquarters = MainHeadquarters.new()
	_add(hq)
	assert_true(hq.get_door(&"war").locked and hq.get_door(&"front").locked, "locked at first")
	assert_false(hq.elevator.enabled, "no power for the lift")
	assert_true(hq.kit.is_shown(&"dust") and hq.kit.is_shown(&"war_dust"), "sheets on everything")
	hq.set_state(&"phase", "half")
	assert_false(hq.get_door(&"war").locked, "5.9: the war room is open")
	assert_true(hq.kit.is_shown(&"war_half") and hq.kit.is_shown(&"dust") and not hq.kit.is_shown(&"war_on"), "half empty")
	hq.set_state(&"phase", "restored")
	assert_true(hq.kit.is_shown(&"clean") and hq.kit.is_shown(&"war_on") and not hq.kit.is_shown(&"dust"), "restored")
	assert_false(hq.kit.is_shown(&"after_academy"), "the academy is bought later")
	hq.set_state(&"wing:academy", true)
	assert_true(hq.kit.is_shown(&"after_academy") and not hq.kit.is_shown(&"before_academy"), "the academy is open")
	hq.update_map([Vector2(100.0, 0.0), Vector2(0.0, 50.0)] as Array[Vector2], PackedVector3Array([Vector3(1500.0, 0.0, 1800.0), Vector3(-900.0, 0.0, 0.0)]))
	assert_eq(hq._dots.multimesh.visible_instance_count, 1, "one unit on the map table, the one at sea is not")
	assert_true(hq._bars[0].scale.y > hq._bars[2].scale.y, "more crime, higher bar")


func test_layout_entries_are_valid() -> void:
	for e: Dictionary in LandmarksSouthQuarter.ENTRIES:
		assert_true(ResourceLoader.exists(str(e["script"])), "script of %s" % e["id"])
		var script: GDScript = load(str(e["script"])) as GDScript
		var size: Vector2 = script.call(&"get_size")
		for hole: Rect2 in script.call(&"get_ground_holes") as Array[Rect2]:
			assert_true(Rect2(-size.x * 0.5, -size.y, size.x, size.y).grow(0.1).encloses(hole), "%s: the cellar stays under its own lot" % e["id"])


## The world positions of two landmarks standing where the district puts them.
func _pair(a: StringName, b: StringName) -> Array[Landmark]:
	var out: Array[Landmark] = []
	for id: StringName in [a, b]:
		var lm: Landmark = _script_of(id).new() as Landmark
		lm.transform = LandmarksSouthQuarter.entry_transform(LandmarksSouthQuarter.get_entry(id))
		# Near the origin: exact physics.
		lm.position -= LandmarksSouthQuarter.get_entry(a)["position"] as Vector3
		_add(lm)
		out.append(lm)
	await get_tree().physics_frame
	await get_tree().physics_frame
	return out


func _sees(from: Vector3, feet: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = (_nodes[0] as Node3D).get_world_3d().direct_space_state
	for h: float in [1.62, 1.2, 0.8]:
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, feet + Vector3.UP * h, Constants.PHYSICS_LAYER_WORLD)).is_empty():
			return true
	return false


func test_lookout_roof_sees_the_warehouse_guards() -> void:
	var pair: Array[Landmark] = await _pair(&"lookout_st9", &"warehouse_st9")
	var eyes: Array[Vector3] = []
	for x: float in [-7.0, -4.0, -1.0, 3.0, 6.0]:
		eyes.append(pair[0].to_global(Vector3(x, (pair[0].get_script() as GDScript).call(&"get_spots")[&"edge"].y + 1.62, -0.75)))
	var spots: Dictionary = (pair[1].get_script() as GDScript).call(&"get_spots")
	pair[1].set_state(&"door:gate", "open")
	await get_tree().physics_frame
	await get_tree().physics_frame
	for id: StringName in [&"guard_front_1", &"guard_front_2", &"guard_roof_1", &"guard_roof_2", &"guard_bin"]:
		var seen: bool = false
		for eye: Vector3 in eyes:
			seen = seen or _sees(eye, pair[1].to_global(spots[id]))
		assert_true(seen, "%s is seen from the roof" % id)


func test_flat_window_sees_the_bowling_hall() -> void:
	var pair: Array[Landmark] = await _pair(&"flat_st7", &"bowling_st7")
	var at: Vector3 = (pair[0].get_script() as GDScript).call(&"get_spots")[&"window"]
	var spots: Dictionary = (pair[1].get_script() as GDScript).call(&"get_spots")
	for id: StringName in [&"door", &"car_1", &"car_2", &"car_3", &"car_4", &"car_5"]:
		var seen: bool = false
		for dx: float in [-0.5, 0.0, 0.5]:
			seen = seen or _sees(pair[0].to_global(at + Vector3(dx, 1.62, 0.25)), pair[1].to_global(spots[id]))
		assert_true(seen, "%s is seen from the window" % id)
