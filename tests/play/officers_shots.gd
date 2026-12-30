extends "res://tests/play/officers_scenarios.gd"
## Pictures of the officer force for a look at the result (not a test):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy
##   --resolution 1280x720 -s res://tests/play/play_officers.gd -- --shots=<filter> --out=/tmp/shots
## Every shot_*() boots the world, sets something up and saves pictures.

var out_dir: String = "/tmp/shots"
var camera: Camera3D = null


func _run() -> void:
	var filter: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			filter = arg.trim_prefix("--shots=")
		elif arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	Engine.max_fps = 0
	for method: Dictionary in get_method_list():
		var method_name: String = str(method["name"])
		if method_name.begins_with("shot_") and (filter.is_empty() or method_name.contains(filter)):
			_name = method_name
			await start_world()
			camera = Camera3D.new()
			camera.fov = 58.0
			world.add_child(camera)
			await call(method_name)
			await end_world()
	for type_id: String in CALL_TYPES:
		if ("call_" + type_id).contains(filter) and filter.begins_with("call"):
			_name = "call_" + type_id
			await start_world()
			camera = Camera3D.new()
			camera.fov = 58.0
			world.add_child(camera)
			await _call_scene(StringName(type_id))
			await end_world()
	get_tree().quit(0)


## Looks from [param from] at [param at] without the game's interface.
func look(from: Vector3, at: Vector3, interface: bool = false) -> void:
	camera.global_position = from
	camera.look_at(at)
	camera.make_current()
	for layer: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).visible = interface


## Draws nothing while the scene gets ready (software rendering is slow).
func start_world(rank: int = 9) -> void:
	RenderingServer.render_loop_enabled = false
	await super(rank)


func snap(file_name: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i: int in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	image.save_png(out_dir.path_join(file_name + ".png"))
	print("saved ", out_dir.path_join(file_name + ".png"), " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	RenderingServer.render_loop_enabled = false


func _force_with_men() -> void:
	force.sync_rank(1)
	force.academy_seed = 4242
	force.refresh_list(1)
	EconomySystem.add_income(&"station", 60000, &"debug")
	for i: int in 5:
		for man: Officer in force.candidates.duplicate():
			if force.hire(man.id, force.get_free_picks() > 0, 0) != null:
				break
	for officer: Officer in force.officers:
		officer.status = Officer.STATUS_READY
		officer.mood = 55 + officer.id * 7 % 40
		officer.xp = officer.id * 90 % 700
	force.auto_form_units()


func shot_tablet() -> void:
	EconomySystem.owned_items["vest_2"] = 1
	EconomySystem.owned_items["taser"] = 1
	EconomySystem.owned_items["battering_ram"] = 1
	EconomySystem.owned_items["old_cruiser"] = 1
	EconomySystem.owned_items["new_cruiser"] = 2
	_force_with_men()
	var first: PoliceUnit = add_unit(world.player.global_position + Vector3(180.0, 0.0, 90.0))
	add_unit(world.player.global_position + Vector3(-160.0, 0.0, -120.0))
	await wait_frames(120)
	calls.force_call(&"accident")
	await wait_frames(20)
	RadioSystem.answer_request(false)
	calls.force_call(&"burglary")
	await wait_frames(60)
	var tablet: Tablet = get_tree().root.find_children("*", "Tablet", true, false)[0] as Tablet
	tablet.open(TabletModel.TAB_OFFICERS)
	var tab: TabOfficers = tablet.get_tab(TabletModel.TAB_OFFICERS) as TabOfficers
	for page: StringName in TabOfficers.PAGES:
		tab.show_page(page)
		if page == TabOfficers.PAGE_CALLS and not calls.get_open_calls().is_empty():
			tab.calls_board.giving_id = calls.get_open_calls()[0].id
			tab.calls_board.rebuild()
		await snap("tablet_" + String(page))
	tablet.show_tab(TabletModel.TAB_MAP)
	await wait_frames(4)
	var panel: UnitOrdersPanel = tablet.get_tab(TabletModel.TAB_MAP).find_child("UnitOrders", true, false) as UnitOrdersPanel
	panel.select(first.id, true)
	await snap("tablet_map")
	panel.choose(&"roadblock")
	await snap("tablet_map_pick")


func shot_lineup() -> void:
	var kinds: Array[StringName] = [UnitVehicleModel.CRUISER, UnitVehicleModel.UNMARKED, UnitVehicleModel.VAN, UnitVehicleModel.K9, UnitVehicleModel.JEEP,
			UnitVehicleModel.ARMORED, UnitVehicleModel.MOTORCYCLE, UnitVehicleModel.AMBULANCE, UnitVehicleModel.FIRE_ENGINE, UnitVehicleModel.TOW_TRUCK,
			UnitVehicleModel.TECHNICIAN, UnitVehicleModel.EXPERT_VAN]
	var j: Vector3 = junction(world.player.global_position)
	for i: int in kinds.size():
		var model: UnitVehicleModel = UnitVehicleModel.make(kinds[i])
		world.add_child(model)
		model.global_transform = Transform3D(Basis(Vector3.UP, PI + 0.5), j + Vector3(-12.0 + float(i % 6) * 5.2, 0.05, -4.0 - floorf(float(i) / 6.0) * 9.5))
		if i % 3 == 0:
			model.set_siren(true)
	look(j + Vector3(-9.0, 4.2, 9.0), j + Vector3(0.0, 0.6, -5.0))
	await snap("lineup_left")
	look(j + Vector3(9.0, 4.2, 9.0), j + Vector3(3.0, 0.6, -5.0))
	await snap("lineup_right")
	TimeWeather.set_hour(22.5)
	await wait_frames(60)
	await snap("lineup_night")


func shot_street() -> void:
	var j: Vector3 = junction(world.player.global_position)
	await player_at(j + Vector3(14.0, 0.0, 14.0))
	var unit: PoliceUnit = add_unit(j + Vector3(0.0, 0.0, 150.0))
	await wait_frames(30)
	RadioSystem.place_mark(j)
	RadioSystem.send_command(unit.id, &"roadblock")
	var agent: UnitAgent = null
	for i: int in 60 * 40:
		await get_tree().physics_frame
		agent = sim.get_agent(unit)
		if agent != null and agent.vehicle != null and agent.vehicle.global_position.distance_to(j) < 60.0:
			break
	if agent != null and agent.vehicle != null:
		var car: UnitVehicle = agent.vehicle
		look(car.global_position + car.get_facing() * 9.0 + car.get_facing().cross(Vector3.UP) * 4.0 + Vector3.UP * 1.5, car.global_position + Vector3.UP * 0.8)
		await snap("unit_driving")
	await wait_for(func() -> bool: return unit.task != null and unit.task.kind == &"roadblock" and agent != null and is_instance_valid(agent) and agent.vehicle != null and agent.vehicle.parked, 40.0)
	await wait_frames(60 * 9)
	look(j + Vector3(5.5, 2.6, 8.5), j + Vector3(-0.5, 0.9, 0.0))
	await snap("unit_roadblock")
	TimeWeather.set_hour(22.0)
	await wait_frames(90)
	await snap("unit_roadblock_night")
	await wait_frames(9)
	await snap("unit_roadblock_night_2")
	print("LIGHTS ", agent.vehicle.siren_on, " ", agent.vehicle.model.siren_on, " ", agent.vehicle.model.tone, " ", agent.vehicle.model._red.map(func(m: StandardMaterial3D) -> float: return m.emission_energy_multiplier), agent.vehicle.model._light)


func shot_partners() -> void:
	var j: Vector3 = junction(world.player.global_position)
	await player_at(j + Vector3(12.0, 0.0, 12.0))
	await wait_frames(60 * 6)
	var meir: Partner = office.get_partner(&"meir")
	var rafi: Partner = office.get_partner(&"rafi")
	var middle: Vector3 = (meir.global_position + rafi.global_position) * 0.5
	look(meir.global_position + meir.get_facing() * 3.6 + Vector3(0.6, 1.5, 0.0), middle + Vector3.UP * 0.9)
	await snap("partners")
	var dog: StageDog = meir.skills.get_dog()
	look(dog.global_position + Vector3(1.5, 0.9, 1.5), dog.global_position + Vector3.UP * 0.35)
	await snap("raam")


func shot_air() -> void:
	var j: Vector3 = junction(world.player.global_position)
	var drone: Node3D = AirSupport.make_drone()
	world.add_child(drone)
	drone.global_position = j + Vector3(0.0, 3.0, 0.0)
	look(j + Vector3(1.4, 3.6, 1.8), drone.global_position)
	await snap("drone")
	var heli: Node3D = AirSupport.make_helicopter()
	world.add_child(heli)
	heli.global_position = j + Vector3(0.0, 14.0, 0.0)
	look(j + Vector3(9.0, 12.0, 11.0), heli.global_position)
	await snap("helicopter")


func shot_radio() -> void:
	var unit: PoliceUnit = add_unit(world.player.global_position + Vector3(60.0, 0.0, 40.0))
	await wait_frames(200)
	RadioSystem.place_mark(world.player.global_position + Vector3(6.0, 0.0, 8.0))
	var wheels: Array[Node] = get_tree().root.find_children("*", "RadioWheel", true, false)
	if not wheels.is_empty():
		(wheels[0] as RadioWheel).open()
		await wait_frames(10)
	await snap("wheel")
	print(unit.id)


func _call_scene(type_id: StringName) -> void:
	TimeWeather.set_hour(22.0 if NIGHT_CALLS.has(String(type_id)) else 13.0)
	if type_id == &"suspicious_boat":
		_add_test_quay()
	var row: DispatchCall = calls.force_call(type_id)
	await wait_frames(4)
	RadioSystem.answer_request(true)
	await wait_frames(4)
	var dir: Vector3 = Vector3(sin(row.road_yaw), 0.0, cos(row.road_yaw))
	await player_at(row.position - dir * 7.0 + dir.cross(Vector3.UP) * 2.0)
	await wait_frames(60 * 3)
	look(row.position - dir * 8.5 + dir.cross(Vector3.UP) * 5.0 + Vector3.UP * 3.0, row.position + Vector3.UP * 0.8)
	await snap("call_%s_a" % type_id)
	look(row.position + dir * 9.0 - dir.cross(Vector3.UP) * 4.0 + Vector3.UP * 2.4, row.position + Vector3.UP * 0.8)
	await snap("call_%s_b" % type_id)


## The offer of a call, then a unit that arrests at a scene, with the game's interface.
func shot_interface() -> void:
	var j: Vector3 = junction(world.player.global_position)
	await player_at(j + Vector3(12.0, 0.0, 12.0))
	var unit: PoliceUnit = add_unit(j + Vector3(60.0, 0.0, 0.0))
	await wait_frames(60)
	calls.force_call(&"street_fight")
	await wait_frames(80)
	await snap("hud_offer")
	var row: DispatchCall = calls.offered_call
	await player_at(row.position + Vector3(9.0, 0.0, 7.0))
	calls.assign_unit(row, unit)
	for i: int in 60 * 60:
		await get_tree().physics_frame
		var agent: UnitAgent = sim.get_agent(unit)
		if agent != null and not agent.officers.is_empty() and agent.officers.any(func(o: UnitOfficer) -> bool: return o.visible and o.global_position.distance_to(row.position) < 7.0):
			break
	await wait_frames(240)
	var men: Array = sim.get_agent(unit).officers.filter(func(o: UnitOfficer) -> bool: return o.visible)
	var at: Vector3 = (men[0] as Node3D).global_position if not men.is_empty() else row.position
	look(at + Vector3(4.0, 2.2, 4.0), at + Vector3.UP * 0.9)
	await snap("unit_at_scene")
	await wait_frames(300)
	at = (men[0] as Node3D).global_position if not men.is_empty() and is_instance_valid(men[0]) else row.position
	look(at + Vector3(4.0, 2.2, -4.0), at + Vector3.UP * 0.9)
	await snap("unit_at_scene_2")
	RadioSystem.say(unit.id, "OFF_SPIKES_HIT", RadioSystem.PRIORITY_URGENT)
	look(at + Vector3(5.0, 2.4, 5.0), at + Vector3.UP * 0.9, true)
	await wait_frames(20)
	await snap("hud_radio")
