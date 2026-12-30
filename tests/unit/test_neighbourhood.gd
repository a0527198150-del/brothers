extends StationWorldCase
## The street changes with the crime level (partA): the table, one threshold for every thing, a real chunk of the South
## Quarter at every level, nothing changes in front of the player, every district has its own things.


func test_the_table_of_the_plan() -> void:
	assert_near(NeighbourhoodRules.get_share(&"graffiti", 85.0), 1.0, 0.01)
	assert_near(NeighbourhoodRules.get_share(&"lamps", 95.0), 0.4, 0.01)
	assert_near(NeighbourhoodRules.get_share(&"shops", 0.0), 1.0, 0.001)
	assert_near(NeighbourhoodRules.get_share(&"graffiti", 0.0), 0.0, 0.001)
	assert_near(NeighbourhoodRules.get_share(&"people", 0.0), 1.2, 0.001)
	for what: StringName in [&"graffiti", &"lamps", &"shops", &"people"]:
		var last: float = NeighbourhoodRules.get_share(what, 100.0)
		for crime: int in range(99, 0, -1):
			var here: float = NeighbourhoodRules.get_share(what, float(crime))
			assert_true(here <= last + 0.0001 if what == &"graffiti" else here >= last - 0.0001, "%s only gets better at %d" % [what, crime])
			assert_true(absf(here - last) < 0.045, "%s has no jump at %d" % [what, crime])
			last = here


func test_every_district_has_its_own_things_and_words() -> void:
	for district: int in Constants.DISTRICT_COUNT:
		assert_true(NeighbourhoodRules.get_props(district).size() >= 3, "district %d" % district)
		for row: Dictionary in NeighbourhoodRules.get_props(district):
			assert_true(StreetProps.get_mesh(StringName(str(row["prop"]))).get_surface_count() > 0, "%s has a mesh" % row["prop"])
		var seen: Dictionary[String, bool] = {}
		for crime: float in [90.0, 60.0, 40.0, 10.0, 0.0]:
			CrimeSystem.crime[district] = crime
			var key: String = NeighbourhoodRules.get_change_key(district)
			assert_true(has_hebrew_letter(tr(key)), key)
			seen[key] = true
		assert_eq(seen.size(), 5, "five different streets in district %d" % district)


func _set_crime(value: float) -> void:
	CrimeSystem.boss_free[0] = false
	CrimeSystem.crime[0] = value


func test_a_real_chunk_at_every_level() -> void:
	_set_crime(85.0)
	await spawn_world()
	var hood: Neighbourhood = link.get_node(^"Neighbourhood")
	for _n: int in 20:
		hood._sync_chunks()
	assert_true(hood.states.size() >= 1, "the loaded chunks have their look")
	var state: NeighbourhoodState = null
	for candidate: NeighbourhoodState in hood.states.values():
		if candidate.district == 0 and (state == null or candidate.items.size() > state.items.size()):
			state = candidate
	# The walls, lamps and shops of a cooked chunk are the city's own (DistrictLook, by the same crime level): no second
	# coat of paint and no second shutter on them.
	assert_true(state.has_own_look(), "a cooked chunk")
	assert_true(((state.chunk.get(&"data") as Resource).get(&"graffiti") as PackedFloat32Array).size() > 0, "paint of the city's own")
	for own: StringName in [NeighbourhoodState.TAG, NeighbourhoodState.SHUTTER, NeighbourhoodState.LAMP]:
		assert_eq(state.count_all(own), 0, "%s only once" % own)
	assert_true(DistrictLook.broken_lamp_share(0) > 0.3, "many dead lamps")
	assert_eq(state.count_on(&"flower_box"), 0, "no flowers in a street of fear")
	var trash: Array[int] = [state.count_on(&"trash_bags")]
	assert_true(trash[0] > 5, "trash in a street of fear: %d" % trash[0])
	var broken: Array[float] = [DistrictLook.broken_lamp_share(0)]
	for crime: float in [60.0, 40.0, 12.0, 0.0]:
		_set_crime(crime)
		state.refresh(func(_at: Vector3) -> bool: return true, 100000)
		trash.append(state.count_on(&"trash_bags"))
		broken.append(DistrictLook.broken_lamp_share(0))
	for index: int in range(1, trash.size()):
		assert_true(trash[index] <= trash[index - 1], "trash goes: %s" % str(trash))
		assert_true(broken[index] < broken[index - 1] or broken[index] == 0.0, "lamps come back: %s" % str(broken))
	assert_true(state.count_on(&"flower_box") > 0 and state.count_on(&"bench") > 0, "flowers and benches")
	assert_true(state.count_on(&"mural") > 0, "a mural in a clean district")
	assert_eq(state.count_on(&"trash_bags"), 0, "no trash")
	assert_true(state._body.get_child_count() > 0, "a bench is solid")


func test_nothing_changes_before_the_players_eyes() -> void:
	_set_crime(85.0)
	await spawn_world()
	var hood: Neighbourhood = link.get_node(^"Neighbourhood")
	world.player.global_position = Vector3(1486.0, 0.3, 1881.0)
	world.streamer.update_now()
	for _n: int in 20:
		hood._sync_chunks()
	await frames(12)
	var camera: Camera3D = world.get_viewport().get_camera_3d()
	var ahead: Vector3 = camera.global_position - camera.global_basis.z * 20.0
	var behind: Vector3 = camera.global_position + camera.global_basis.z * 40.0
	assert_false(hood.can_change(ahead), "not in front of him")
	assert_true(hood.can_change(behind), "behind his back")
	assert_true(hood.can_change(camera.global_position - camera.global_basis.z * 150.0), "far away")
	_set_crime(0.0)
	var total: int = 0
	for state: NeighbourhoodState in hood.states.values():
		total += state.refresh(hood.can_change, 24)
	assert_true(total > 0 and total <= 24 * hood.states.size(), "a few at a time: %d" % total)
	for state: NeighbourhoodState in hood.states.values():
		state.refresh(hood.can_change, 100000)
		for item: NeighbourhoodState.Item in state.items:
			if state.is_wanted(item, CrimeSystem.get_crime(state.district)) != item.on:
				assert_false(hood.can_change(state.global_transform * item.at.origin), "what is left stands before his eyes")
				return


func test_trust_brings_tips_and_calls() -> void:
	await spawn_world()
	var hood: Neighbourhood = link.get_node(^"Neighbourhood")
	StationOps.city.known_spots.clear()
	CrimeSystem.trust[0] = 40.0
	hood._on_hour(6)
	assert_eq(StationOps.city.known_spots.size(), 0, "careful people do not tell")
	CrimeSystem.trust[0] = 60.0
	hood._on_hour(6)
	assert_eq(StationOps.city.known_spots.size(), 1, "one tip in the morning")
	for level: int in 4:
		assert_true(has_hebrew_letter(tr("TRUST_EFFECT_%d" % level)))


func test_a_drive_round_the_quarter_and_back() -> void:
	_set_crime(60.0)
	await spawn_world()
	var hood: Neighbourhood = link.get_node(^"Neighbourhood")
	for _n: int in 20:
		hood._sync_chunks()
	var coord: Vector2i = hood.states.keys()[0]
	var before: int = 0
	for item: NeighbourhoodState.Item in hood.states[coord].items:
		before += 1 if item.on else 0
	var streamer: ChunkStreamer = world.streamer
	streamer._unload(coord)
	await frames(3)
	hood._sync_chunks()
	assert_false(hood.states.has(coord) and not is_instance_valid(hood.states[coord]), "nothing left of a chunk that went away")
	streamer.update_now()
	await frames(3)
	for _n: int in 20:
		hood._sync_chunks()
	assert_true(hood.states.has(coord) and hood.states[coord].items.size() > 0, "the street has its look again")
	var on: int = 0
	for item: NeighbourhoodState.Item in hood.states[coord].items:
		on += 1 if item.on else 0
	assert_eq(on, before, "with the same things")


func test_paint_on_a_shutter_never_hangs_in_the_air() -> void:
	for step: int in 20:
		var opens_at: float = float(step) / 20.0
		var tag: float = NeighbourhoodState._tag_threshold(opens_at)
		for crime: int in 101:
			if tag < NeighbourhoodRules.get_share(&"graffiti", float(crime)):
				assert_true(opens_at >= NeighbourhoodRules.get_share(&"shops", float(crime)), "a shutter behind the paint at %d" % crime)
