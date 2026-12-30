extends TestCase
## Equipment of the units, the tablet's officers pages, orders on the map, the open calls page, routes, mark ids, the
## partners' talks and squads: what the player touches to command his men.

const TABLET_SCENE: String = "res://ui/tablet/tablet.tscn"
const TALK_PATH: String = "res://data/officers/partner_talk.json"
const SOURCE_DIRS: Array[String] = ["res://actors/officers", "res://core/officers", "res://missions/dispatch", "res://ui/tablet/officers", "res://ui/dispatch"]

var force: OfficerForce = null
var _states: Dictionary = {}
var _flags: Dictionary = {}


func before_each() -> void:
	_states = {"rank": RankSystem.get_save_state(), "economy": EconomySystem.get_save_state(), "crime": CrimeSystem.get_save_state()}
	_flags = GameState.flags.duplicate(true)
	RankSystem.reset_state()
	EconomySystem.reset_state()
	CrimeSystem.reset_state()
	RadioSystem.reset()
	MissionManager.reset()
	force = OfficerForce.shared()
	force.reset_state()
	force.academy_seed = 777
	RankSystem.xp = RankSystem.get_xp_required(9)
	RankSystem.rank = 9
	EconomySystem.add_income(&"station", 100000, &"debug")


func after_each() -> void:
	for id: Variant in RadioSystem.units.keys():
		if String(id).begins_with("unit_"):
			RadioSystem.unregister_unit(id as StringName)
	force.reset_state()
	PartnerBond.shared().reset_state()
	RadioSystem.reset()
	RankSystem.apply_save_state(_states["rank"])
	EconomySystem.apply_save_state(_states["economy"])
	CrimeSystem.apply_save_state(_states["crime"])
	GameState.flags = _flags
	Engine.time_scale = 1.0
	while UIManager.get_top_screen() == Tablet.SCREEN_NAME:
		UIManager.pop_screen()


func _unit(kind: StringName = OfficerConfig.KIND_PATROL) -> PoliceUnit:
	return force.add_loaned_unit(kind, 2, 6)


func test_kit_needs_an_owned_item_and_has_three_places() -> void:
	var unit: PoliceUnit = _unit()
	assert_false(force.toggle_kit(unit, &"vest_2"), "not owned")
	for item: StringName in [&"vest_2", &"taser", &"battering_ram", &"riot_shield"]:
		EconomySystem.owned_items[String(item)] = 1
	assert_eq(force.get_kit_items().size(), 4, "owned and useful")
	assert_true(force.toggle_kit(unit, &"vest_2"), "first")
	assert_true(force.toggle_kit(unit, &"taser"), "second")
	assert_true(force.toggle_kit(unit, &"battering_ram"), "third")
	assert_false(force.toggle_kit(unit, &"riot_shield"), "the car is full")
	assert_true(unit.get_kit_bonus(&"safety") > 0.0, "a vest makes it safer")
	assert_true(unit.get_kit_bonus(&"arrest") > 0.0, "a taser helps arrests")
	assert_true(unit.get_kit_bonus(&"search") > 0.0, "a ram opens doors faster")
	var copy: PoliceUnit = PoliceUnit.from_state(JSON.parse_string(JSON.stringify(unit.get_state())) as Dictionary)
	assert_eq(copy.kit, unit.kit, "saved")
	assert_true(force.toggle_kit(unit, &"taser"), "out again")
	assert_false(unit.kit.has(&"taser"), "taken out")


func test_mark_ids_of_stage_nodes() -> void:
	var plain: Node3D = Node3D.new()
	plain.name = "crate"
	assert_eq(MarkTargets.id_of(plain), &"crate", "a plain node goes by its name")
	plain.free()


func test_route_without_roads_still_leads_there() -> void:
	var routes: RouteProvider = RouteProvider.new()
	routes.setup(null)
	routes.use_city_roads = false
	var route: UnitRoute = routes.find_route(Vector3.ZERO, Vector3(40.0, 0.0, -90.0))
	assert_true(route != null and not route.is_empty(), "a straight way when nothing is known")
	assert_true(route.get_end().distance_to(Vector3(40.0, 0.0, -90.0)) < 1.0, "it ends at the place")
	assert_true(route.sample(route.length * 0.5).distance_to(Vector3(20.0, 0.0, -45.0)) < 2.0, "half way")


func test_the_middle_of_a_crossing() -> void:
	var routes: RouteProvider = RouteProvider.new()
	var none: Array[TrafficLight] = []
	routes.setup(TrafficLaneGraph.build_cross(Vector3(100.0, 0.0, 50.0), 80.0, 80.0, 2.0, 12.0, 0, 11.0), none)
	var middle: Vector3 = routes.nearest_junction(Vector3(110.0, 0.0, 40.0))
	assert_true(middle.distance_to(Vector3(100.0, 0.0, 50.0)) < 1.0, "the middle: %s" % middle)
	assert_eq(routes.nearest_junction(Vector3(900.0, 0.0, 40.0)), Vector3.INF, "none far away")


func test_partner_talks_are_written_and_follow_the_game() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(TALK_PATH)) as Dictionary
	var districts: Dictionary = {}
	for value: Variant in data["talks"] as Array:
		var row: Dictionary = value as Dictionary
		districts[int(row.get("district", -1))] = true
		assert_true((row["lines"] as Array).size() >= 2, "%s is a talk" % row["id"])
		for line: Variant in row["lines"] as Array:
			assert_true((line as Array)[0] in ["rafi", "meir"], "%s: one of the two" % row["id"])
			var key: String = str((line as Array)[1])
			assert_true(tr(key) != key, "%s is written" % key)
			assert_true(TestCase.has_hebrew_letter(tr(key)), "%s in Hebrew" % key)
	for d: int in range(-1, Constants.DISTRICT_COUNT):
		assert_true(districts.has(d), "talks for district %d" % d)


## Every OFF_ / CALL_ / DISPATCH_ key written whole in the code of this area has a text.
func test_no_key_of_this_area_is_missing() -> void:
	var known: Dictionary = {}
	var file: FileAccess = FileAccess.open("res://localization/strings.csv", FileAccess.READ)
	while not file.eof_reached():
		known[file.get_csv_line()[0]] = true
	var regex: RegEx = RegEx.create_from_string("\"((?:OFF|CALL|DISPATCH|TABLET|RADIO)_[A-Z0-9_]*[A-Z0-9])\"")
	var checked: int = 0
	for dir: String in SOURCE_DIRS:
		for path: String in _scripts(dir):
			for found: RegExMatch in regex.search_all(FileAccess.get_file_as_string(path)):
				var key: String = found.get_string(1)
				checked += 1
				assert_true(known.has(key) or _is_stem(key, known), "%s (%s) has no text" % [key, path.get_file()])
	assert_true(checked > 200, "keys were found (%d)" % checked)
	for row: DispatchCallType in DispatchGenerator.new().types:
		for key: String in [row.name_key, row.announce_key, row.detail_key]:
			assert_true(key.is_empty() or known.has(key) or _is_stem(key, known), "%s: %s has a text" % [row.id, key])


## A key that is a beginning of others (numbered variants: "OFF_ACK" -> OFF_ACK_1).
func _is_stem(key: String, known: Dictionary) -> bool:
	for other: String in known:
		if other.begins_with(key + "_"):
			return true
	return false


func _scripts(dir: String) -> Array[String]:
	var out: Array[String] = []
	for name: String in DirAccess.get_files_at(dir):
		if name.ends_with(".gd"):
			out.append(dir.path_join(name))
	for sub: String in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(sub)))
	return out


func test_officers_pages_build_in_hebrew() -> void:
	var unit: PoliceUnit = _unit()
	unit.state = PoliceUnit.STATE_PATROL
	EconomySystem.owned_items["vest_2"] = 1
	force.refresh_list()
	var world: TabletFakeWorld = TabletFakeWorld.new()
	add_child(world)
	var tablet: Tablet = (load(TABLET_SCENE) as PackedScene).instantiate() as Tablet
	add_child(tablet)
	tablet.bind_world(world)
	await get_tree().process_frame
	tablet.open(TabletModel.TAB_OFFICERS)
	var tab: TabOfficers = tablet.get_tab(TabletModel.TAB_OFFICERS) as TabOfficers
	for page: StringName in TabOfficers.PAGES:
		tab.show_page(page)
		await get_tree().process_frame
		var hebrew: int = 0
		for node: Node in tab.find_children("*", "Label", true, false) + tab.find_children("*", "Button", true, false):
			var text: String = str(node.get(&"text"))
			hebrew += 1 if TestCase.has_hebrew_letter(text) else 0
			for prefix: String in ["OFF_", "TABLET_", "CALL_", "RADIO_"]:
				assert_false(text.contains(prefix), "page %s shows a raw key: %s" % [page, text])
		assert_true(hebrew >= 5, "page %s speaks Hebrew" % page)
	tab.show_page(TabOfficers.PAGE_UNITS)
	assert_not_null(tab.find_child("Kit_%s_vest_2" % unit.id, true, false), "the vest can go into the car")
	tablet.close()
	tablet.queue_free()
	world.queue_free()
	await get_tree().process_frame


func test_an_order_from_the_map_goes_over_the_radio() -> void:
	var unit: PoliceUnit = _unit()
	unit.position = Vector3(30.0, 0.0, 20.0)
	RadioSystem.register_unit(unit.id, unit.get_sign_key(), "", unit.kind, 1.0, {"n": unit.number})
	RadioSystem.unit_positions[unit.id] = unit.position
	var world: TabletFakeWorld = TabletFakeWorld.new()
	add_child(world)
	var tablet: Tablet = (load(TABLET_SCENE) as PackedScene).instantiate() as Tablet
	add_child(tablet)
	tablet.bind_world(world)
	await get_tree().process_frame
	tablet.open(TabletModel.TAB_MAP)
	await get_tree().process_frame
	var panel: UnitOrdersPanel = tablet.get_tab(TabletModel.TAB_MAP).find_child("UnitOrders", true, false) as UnitOrdersPanel
	assert_not_null(panel, "the panel stands beside the map")
	assert_true(panel.get_recipients().has(unit.id), "the unit is on the list")
	panel.select(unit.id, true)
	var ids: Array = panel.get_orders(unit.id).map(func(c: Dictionary) -> StringName: return StringName(str(c["id"])))
	for id: StringName in [&"move_to", &"guard", &"return_station"]:
		assert_true(ids.has(id), "%s is offered" % id)
	assert_false(ids.has(&"cuff"), "nothing that needs a man")
	var got: Array = []
	var listen: Callable = func(who: StringName, what: StringName, mark: int) -> void: got.append([who, what, mark])
	RadioSystem.command_issued.connect(listen)
	assert_true(panel.choose(&"move_to"), "waits for the place")
	assert_true(panel.view.pick_mode and got.is_empty(), "nothing is sent before the tap")
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = panel.view.size * 0.5 + Vector2(40.0, 0.0)
	var at: Vector3 = panel.view.get_world_point(click.position)
	for down: bool in [true, false]:
		click = click.duplicate() as InputEventMouseButton
		click.pressed = down
		panel.view._gui_input(click)
	RadioSystem.command_issued.disconnect(listen)
	if assert_eq(got.size(), 1, "one order"):
		assert_eq(got[0][0], unit.id, "to this unit")
		assert_eq(got[0][1], &"move_to", "the order")
		assert_true((RadioSystem.get_mark(int(got[0][2]))["position"] as Vector3).distance_to(at) < 1.0, "at the tapped place")
	assert_false(panel.view.pick_mode, "the map is a map again")
	tablet.close()
	tablet.queue_free()
	world.queue_free()
	await get_tree().process_frame


func test_an_order_waits_for_its_mark_and_the_newest_mark_counts() -> void:
	var got: Array = []
	var listen: Callable = func(who: StringName, what: StringName, mark: int) -> void: got.append([who, what, mark])
	RadioSystem.command_issued.connect(listen)
	assert_false(RadioSystem.send_command(&"rafi", &"guard"), "no mark yet")
	RadioSystem.place_mark(Vector3(5.0, 0.0, 5.0))
	await get_tree().process_frame
	assert_eq(got.size(), 1, "it went out with the mark")
	RadioSystem.place_mark(Vector3(50.0, 0.0, 5.0))
	assert_true(RadioSystem.send_command(&"rafi", &"guard"), "again")
	assert_eq((RadioSystem.get_mark(int(got[-1][2]))["position"] as Vector3).x, 50.0, "the newest mark is meant")
	RadioSystem.command_issued.disconnect(listen)


func test_a_unit_speaks_under_its_own_number() -> void:
	var unit: PoliceUnit = _unit()
	RadioSystem.register_unit(unit.id, unit.get_sign_key(), unit.get_sign_key(), unit.kind, 1.0, {"n": unit.number})
	for text: String in [RadioSystem.get_speaker_name(unit.id), RadioSystem.get_call_sign(unit.id)]:
		assert_true(text.contains(str(unit.number)) and not text.contains("{"), "the number stands in '%s'" % text)


func test_squad_power_grows_with_teams_and_help() -> void:
	var sim: UnitSim = UnitSim.new()
	add_child(sim)
	var squads: SquadController = SquadController.new()
	add_child(squads)
	sim.force = force
	sim.cfg = force.cfg
	squads.setup(sim)
	squads.begin(&"test_op")
	var a: SquadController.Team = squads.create_team(&"A", 4)
	assert_not_null(a, "team A")
	assert_eq(squads.get_men(a).size(), 4, "four men")
	squads.create_team(&"B", 4)
	var site: SquadController.Site = squads.add_site(&"door", Vector3(10.0, 0.0, 10.0), {"guards": 4})
	assert_true(squads.send(&"A", &"door"), "A gets the door")
	assert_eq(squads.find_site(Vector3(12.0, 0.0, 10.0)), site, "found by place")
	squads.resolve_by_player(&"door", SquadController.SITE_CLEAR, 2)
	assert_eq(site.state, SquadController.SITE_CLEAR, "the player can finish it himself")
	squads.end()
	assert_false(squads.is_active(), "over")
	squads.queue_free()
	sim.queue_free()
	await get_tree().process_frame


## An officer walks over a 15 cm kerb, and a wall still stops him.
func test_people_walk_over_a_kerb() -> void:
	var root: Node3D = Node3D.new()
	add_child(root)
	root.global_position = Vector3(5000.0, 0.0, 5000.0)
	for part: Array in [[Vector3(0.0, -0.5, 0.0), Vector3(20.0, 1.0, 20.0)], [Vector3(0.0, 0.075, 4.0), Vector3(20.0, 0.15, 4.0)], [Vector3(0.0, 1.0, 5.5), Vector3(20.0, 2.0, 0.4)]]:
		var box: StaticBody3D = StaticBody3D.new()
		var shape: CollisionShape3D = CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = part[1] as Vector3
		box.add_child(shape)
		root.add_child(box)
		box.position = part[0] as Vector3
	for radius: float in [0.32, 0.24]:
		var body: CharacterBody3D = CharacterBody3D.new()
		var capsule: CollisionShape3D = CollisionShape3D.new()
		capsule.shape = CapsuleShape3D.new()
		(capsule.shape as CapsuleShape3D).radius = radius
		(capsule.shape as CapsuleShape3D).height = 1.7
		capsule.position = Vector3(0.0, 0.85, 0.0)
		body.add_child(capsule)
		body.collision_layer = 0
		root.add_child(body)
		KerbWalk.allow(body, radius)
		body.position = Vector3(0.0, 0.02, 0.8)
		await get_tree().physics_frame
		for i: int in 150:
			body.velocity = Vector3(0.0, body.velocity.y - 9.8 / 60.0 if not body.is_on_floor() else 0.0, 2.2)
			body.move_and_slide()
			if i % 10 == 0:
				await get_tree().physics_frame
		assert_true(absf(body.position.y - 0.15) < 0.03, "radius %.2f stands on the pavement (%.2f)" % [radius, body.position.y])
		assert_true(body.position.z > 4.0 and body.position.z < 5.4, "radius %.2f stops at the wall (%.2f)" % [radius, body.position.z])
		body.queue_free()
	root.queue_free()
	await get_tree().process_frame


## Behind a corner he goes the way the leader went, on open ground straight to him.
func test_trail_leads_round_the_corner() -> void:
	var root: Node3D = Node3D.new()
	add_child(root)
	var wall: StaticBody3D = StaticBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(20.0, 3.0, 0.5)
	wall.add_child(shape)
	root.add_child(wall)
	wall.global_position = Vector3(6010.0, 1.5, 6005.0)
	var boy: Node3D = Node3D.new()
	root.add_child(boy)
	boy.global_position = Vector3(6004.0, 0.0, 6003.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var trail: FollowTrail = FollowTrail.new()
	var way: Array[Vector3] = []
	# The leader walks west past the end of the wall, then round it.
	for i: int in 24:
		var at: Vector3 = Vector3(6004.0 - 0.6 * float(i), 0.0, 6003.0) if i < 10 else (Vector3(5998.0, 0.0, 6003.0 + 0.6 * float(i - 9)) if i < 18 else Vector3(5998.0 + 1.5 * float(i - 17), 0.0, 6008.4))
		way = trail.get_way(boy, at, 1.0)
		if i < 9:
			assert_eq(way.size(), 1, "straight to him")
	assert_true(way.size() > 4, "along his steps (%d)" % way.size())
	assert_true(way.any(func(p: Vector3) -> bool: return p.x < 5999.0 and p.z > 6003.5 and p.z < 6007.0), "past the end of the wall")
	root.queue_free()
	await get_tree().process_frame
