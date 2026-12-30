extends TestCase
## Vehicles in the real GameWorld: getting into and out of every type, partners and prisoners on their seats, the
## station's fleet (orders, repairs, upgrades, parking, tow truck, saving), marks and the tow call on the radio,
## the player's spike strips.

const GAME_WORLD_SCENE: String = "res://world/game/game_world.tscn"
## A quiet piece of street with room on both sides (4th street east of the station).
const STREET: Vector3 = Vector3(1700.0, 0.0, 1789.25)

var _world: GameWorld = null
var _funds: int = 0
var _hour: float = 12.0
var _day: int = 1


func before_each() -> void:
	MissionManager.reset()
	GameState.flags.erase(VehicleFleet.FLAG)
	_funds = EconomySystem.station_funds
	_hour = TimeWeather.hour
	_day = TimeWeather.day
	EconomySystem.station_funds = 100000
	RankSystem.rank = 10


func after_each() -> void:
	if _world != null:
		remove_child(_world)
		_world.free()
		_world = null
	Engine.time_scale = 1.0
	MissionManager.reset()
	RadioSystem.reset()
	RankSystem.rank = 1
	EconomySystem.station_funds = _funds
	TimeWeather.hour = _hour
	TimeWeather.day = _day
	GameState.flags.erase(GameWorld.WORLD_STATE_FLAG)
	GameState.flags.erase(VehicleFleet.FLAG)


func _spawn_world() -> VehicleWorld:
	_world = (load(GAME_WORLD_SCENE) as PackedScene).instantiate() as GameWorld
	_world.show_briefing = false
	_world.enable_autosave = false
	_world.capture_mouse = false
	_world.with_life = false
	_world.restore_saved_state = false
	_world.record_world_state = false
	add_child(_world)
	await get_tree().physics_frame
	return VehicleWorld.find(get_tree())


func _steps(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _enter(vehicle: DrivableVehicle, seat: int = 0) -> bool:
	_world._cooldown_s = 0.0
	return _world.enter_vehicle(vehicle, seat)


func _leave() -> bool:
	_world._cooldown_s = 0.0
	return _world.exit_car()


func test_in_and_out_of_every_type() -> void:
	var vw: VehicleWorld = await _spawn_world()
	assert_not_null(vw, "the vehicle world is part of the game world")
	var entered: int = 0
	for type: StringName in VehicleCatalog.IDS:
		var vehicle: DrivableVehicle = _world.spawn_vehicle(type, Transform3D(Basis(Vector3.UP, PI * 0.5), STREET), &"", true)
		_world.player.global_position = vehicle.get_exit_position(0)
		if not vehicle.spec.player_may_drive:
			assert_false(_enter(vehicle), "%s is not for him" % type)
			vehicle.free()
			continue
		if not assert_true(_enter(vehicle), "gets into the %s" % type):
			vehicle.free()
			continue
		entered += 1
		assert_eq(_world.get_player_vehicle(), vehicle, "%s is his now" % type)
		assert_true(vehicle.is_controlled() and vehicle.is_seat_taken(0), "%s: at the wheel" % type)
		assert_false(_world.player.visible, "%s: not on the street" % type)
		vehicle.set_drive_input(1.0, 0.0, 0.0, false)
		await _steps(6)
		var camera: Camera3D = get_viewport().get_camera_3d()
		assert_true(camera != null and camera.global_position.distance_to(vehicle.global_position) < 18.0, "%s: its own camera" % type)
		assert_true(_leave(), "gets out of the %s" % type)
		var gap: Vector3 = vehicle.global_transform.affine_inverse() * _world.player.global_position
		assert_true(absf(gap.x) > vehicle.spec.width * 0.5 or absf(gap.z) > vehicle.spec.length * 0.5, "%s: he stands beside it" % type)
		assert_true(_world.player.visible and _world.player.input_enabled, "%s: walks again" % type)
		assert_false(vehicle.is_controlled(), "%s stands" % type)
		vehicle.free()
	assert_true(entered >= 30, "%d types" % entered)


func test_partner_beside_him_prisoner_behind() -> void:
	await _spawn_world()
	var car: DrivableVehicle = _world.spawn_vehicle(&"new_cruiser", Transform3D(Basis(Vector3.UP, PI * 0.5), STREET), &"beat_car")
	_world.player.global_position = car.get_exit_position(0)
	var partner: Partner = _world.spawn_partner(&"officer_3") as Partner
	partner.global_position = car.global_position + Vector3(0.0, 0.2, 3.0)
	partner.give_order(Partner.ORDER_FOLLOW)
	var suspect: Node3D = _world.spawn_suspect({"position": car.global_position + Vector3(4.0, 0.0, 4.0), "id": &"man_1"})
	await _steps(2)
	assert_eq(car.get_prisoner_capacity(), 1, "one prisoner in a patrol car")
	var seat: int = car.seat_person(suspect, VehicleModel.Who.CRIMINAL, true)
	assert_true(seat >= 2, "behind (%d)" % seat)
	assert_eq(car.seat_person(null, VehicleModel.Who.CRIMINAL, true), -1, "and no second one")
	assert_true(_enter(car), "off to the station")
	for i: int in 240:
		if partner.vehicle == car:
			break
		await _steps(1)
	assert_true(partner.vehicle == car and car.is_seat_taken(1), "the partner sits beside him")
	assert_eq(car.get_person(1), partner, "it is he")
	assert_true(car.model.is_seat_shown(1) and car.model.is_seat_shown(seat), "both are seen")
	_leave()
	assert_false(car.is_seat_taken(1), "and gets out with him")
	assert_eq(car.get_person(seat), suspect, "the prisoner stays")
	var van: DrivableVehicle = _world.spawn_vehicle(&"prisoner_van", Transform3D(Basis(Vector3.UP, PI * 0.5), STREET + Vector3(0.0, 0.0, 9.0)))
	assert_eq(van.get_prisoner_capacity(), 6, "six in the van")


func test_the_station_fleet() -> void:
	var vw: VehicleWorld = await _spawn_world()
	var fleet: VehicleFleet = vw.fleet
	assert_eq(fleet.records.size(), 1, "one old car at the start")
	assert_true(fleet.is_owned(_world.car), "the old cruiser is his")
	# Bought: it comes within a game hour.
	var id: StringName = fleet.order(&"jeep")
	assert_eq(fleet.find_record(id).where, VehicleFleet.Where.ORDERED, "ordered")
	assert_false(fleet.bring_out(id), "not here yet")
	var ready: Array[StringName] = []
	fleet.vehicle_ready.connect(func(who: StringName, _why: StringName) -> void: ready.append(who))
	_pass_hours(fleet, 1.1)
	assert_eq(ready, [id] as Array[StringName], "delivered")
	var jeep: DrivableVehicle = fleet.get_vehicle(id)
	assert_true(jeep != null and jeep.visible and jeep.spec.id == &"jeep", "stands in the yard")
	assert_true(jeep.get_node_or_null(^"Door") != null, "with a door to open")
	# Damage, repair, money.
	jeep.damage.apply_damage(jeep.damage.max_points * 0.6 / jeep.spec.damage_factor)
	jeep.damage.burst_tire(1)
	var stage: int = jeep.damage.stage
	var cost: int = fleet.get_repair_cost(id)
	assert_eq(cost, 1500 * stage + 80, "a tenth of $15,000 per stage and a tyre")
	var before: int = EconomySystem.station_funds
	assert_eq(fleet.repair(id), &"", "Buddy takes it")
	assert_eq(EconomySystem.station_funds, before - cost, "paid")
	assert_false(jeep.visible, "in the shop")
	assert_eq(fleet.repair(id), &"away", "not twice")
	_pass_hours(fleet, float(stage) + 0.1)
	assert_true(jeep.visible and jeep.damage.stage == 0 and jeep.damage.flat_count() == 0, "back as new")
	# Upgrades.
	assert_eq(fleet.get_upgrade_block(id, &"engine_2"), &"previous", "one after the other")
	RankSystem.rank = 1
	assert_eq(fleet.get_upgrade_block(id, &"engine_1"), &"rank", "rank 2")
	RankSystem.rank = 10
	assert_eq(fleet.buy_upgrade(id, &"engine_1"), &"", "a stronger engine")
	_pass_hours(fleet, 13.0)
	assert_true(jeep.upgrades.has(&"engine_1") and jeep.visible, "fitted")
	assert_eq(fleet.get_upgrade_block(id, &"engine_1"), &"owned", "once")
	assert_eq(fleet.buy_upgrade(id, &"paint_city"), &"", "a new paint")
	_pass_hours(fleet, 13.0)
	assert_true(fleet.use_paint(id, &"paint_classic"), "and back")
	# Parking.
	assert_true(fleet.put_away(id) and not jeep.visible, "put away")
	assert_true(fleet.bring_out(id) and jeep.visible, "brought out")
	# Saving: a second world's fleet reads it.
	jeep.damage.apply_damage(jeep.damage.max_points * 0.3 / jeep.spec.damage_factor)
	jeep.global_position = STREET
	var saved: Dictionary = JSON.parse_string(JSON.stringify(fleet.get_state())) as Dictionary
	var number: float = jeep.model.plate.w
	var saved_stage: int = jeep.damage.stage
	remove_child(_world)
	_world.free()
	_world = null
	var again: VehicleWorld = await _spawn_world()
	again.fleet.apply_state(saved)
	var back: DrivableVehicle = again.fleet.get_vehicle(id)
	assert_true(back != null and back.global_position.distance_to(STREET) < 1.0, "where he left it")
	assert_eq(back.damage.stage, saved_stage, "with its dents")
	assert_true(back.upgrades.has(&"engine_1") and back.model.plate.w == number, "its engine and its number")


func _pass_hours(fleet: VehicleFleet, hours: float) -> void:
	var h: float = TimeWeather.hour + hours
	TimeWeather.day += int(h / 24.0)
	TimeWeather.hour = fmod(h, 24.0)
	fleet._state_s = 0.0
	fleet._process(0.0)


func test_tow_by_radio() -> void:
	var vw: VehicleWorld = await _spawn_world()
	var wreck: DrivableVehicle = _world.spawn_vehicle(&"sedan", Transform3D(Basis(Vector3.UP, PI * 0.5), STREET), &"wreck")
	_world.player.global_position = STREET + Vector3(-30.0, 0.3, 4.0)
	var before: int = EconomySystem.station_funds
	RadioSystem.place_mark(wreck.global_position, &"wreck", &"vehicle")
	assert_true(RadioSystem.send_command(&"dispatch", &"call_tow"), "Shalom hears it")
	assert_eq(EconomySystem.station_funds, before - 150, "$150")
	assert_eq(vw.fleet._tows.size(), 1, "a tow truck is on its way")
	var truck: DrivableVehicle = vw.fleet._tows[0]["truck"] as DrivableVehicle
	assert_true(truck != null and truck.spec.id == &"tow_truck", "a real one")
	# It arrives and loads the car.
	truck.global_transform = Transform3D(wreck.global_basis, STREET + Vector3(-11.0, 0.05, 0.0))
	truck.set_simulated(false)
	truck.rail_speed = 0.0
	vw.fleet._update_tows(0.1)
	assert_eq(wreck.carried_by, truck, "the car is on its bed")
	await _steps(3)
	var local: Vector3 = truck.global_transform.affine_inverse() * wreck.global_position
	assert_true(local.z < 0.0 and local.y > 0.6 and absf(local.x) < 0.3, "behind the cab (%s)" % local)
	# Out of sight it is gone, to the pound.
	_world.player.global_position = STREET + Vector3(-300.0, 0.3, 4.0)
	vw.fleet._update_tows(0.1)
	assert_true(vw.fleet._tows.is_empty(), "done")
	assert_eq(vw.call_tow(&"nobody"), &"unknown", "nothing to tow")
	# The car of an arrested man costs nothing.
	var loot: DrivableVehicle = _world.spawn_vehicle(&"muscle_car", Transform3D(Basis(Vector3.UP, PI * 0.5), STREET), &"loot")
	loot.set_meta(&"evidence", true)
	before = EconomySystem.station_funds
	assert_eq(vw.call_tow(&"loot"), &"", "evidence")
	assert_eq(EconomySystem.station_funds, before, "at the city's cost")


func test_the_players_own_spikes() -> void:
	var vw: VehicleWorld = await _spawn_world()
	var car: DrivableVehicle = _world.spawn_vehicle(&"new_cruiser", Transform3D(Basis(Vector3.UP, PI * 0.5), STREET), &"beat_car")
	_world.player.global_position = car.get_exit_position(0)
	_enter(car)
	_leave()
	var boot: Interactable = car.get_node_or_null(^"Boot") as Interactable
	assert_not_null(boot, "a boot to open")
	assert_false(boot.enabled, "nothing in it before he buys spikes")
	vw.spikes.lent = true
	vw.spikes._refresh()
	assert_true(boot.enabled, "two strips")
	# E at the boot, E on the road.
	_world.player.global_position = car.global_transform * Vector3(0.0, 0.2, -car.spec.length * 0.5 - 1.1)
	_world.player.set_facing_yaw(atan2(-car.global_basis.z.x, -car.global_basis.z.z))
	boot.begin(_world.player)
	assert_true(vw.spikes.carrying, "he carries one")
	assert_eq(SpikeKit.get_stock(car), 1, "one left")
	_world.player.global_position = STREET + Vector3(30.0, 0.2, 0.0)
	await _steps(2)
	assert_true(vw.spikes._spot.enabled, "here it can lie")
	vw.spikes._spot.begin(_world.player)
	assert_eq(vw.spikes.laid.size(), 1, "laid")
	var strip: SpikeStrip = vw.spikes.laid[0]
	assert_true(absf(strip.global_basis.x.dot(Vector3.BACK)) > 0.95, "across the street")
	# A gang car drives over it.
	var gang: DrivableVehicle = _world.spawn_vehicle(&"muscle_car", Transform3D(Basis(Vector3.UP, PI * 0.5), strip.global_position + Vector3(-7.0, 0.0, 0.0)), &"gang", false)
	gang.linear_velocity = Vector3(16.0, 0.0, 0.0)
	_world.player.global_position = STREET + Vector3(30.0, 0.2, 9.0)
	await _steps(90)
	assert_true(gang.damage.flat_count() >= 2, "%d tyres" % gang.damage.flat_count())
	vw.spikes.pick_up(strip)
	assert_true(vw.spikes.carrying and vw.spikes.laid.is_empty(), "picked up again")


## The whole way with the real parts: lights on behind a car, he pulls over, papers, a ticket, he drives on; Z asks the
## computer about a stolen car, he flees, and the chase is on.
func test_a_stop_and_a_runaway() -> void:
	var vw: VehicleWorld = await _spawn_world()
	var east: Basis = Basis(Vector3.UP, PI * 0.5)
	var car: DrivableVehicle = _world.spawn_vehicle(&"new_cruiser", Transform3D(east, STREET), &"beat_car")
	_world.player.global_position = car.get_exit_position(0)
	assert_true(_enter(car), "on patrol")
	var other: DrivableVehicle = _world.spawn_vehicle(&"pickup", Transform3D(east, STREET + Vector3(14.0, 0.0, 0.0)), &"other", false)
	other.seat_figures(1, VehicleModel.Who.CIVILIAN)
	RoadDriver.hire(other, DriverProfile.make(DriverProfile.CAREFUL)).patrol()
	vw.stops.rng.seed = 3
	car.set_siren(true)
	var begun: Array[bool] = [false]
	vw.stops.stop_started.connect(func(_v: DrivableVehicle) -> void: begun[0] = true)
	RoadDriver.hire(car, DriverProfile.make_officer(8.0), VehicleModel.Who.POLICE).follow(other, 7.0)
	for i: int in 900:
		await _steps(1)
		if vw.stops.current != null and vw.stops.current.standing:
			break
	assert_true(begun[0], "the lights mean him")
	assert_true(vw.stops.current != null and vw.stops.current.standing, "he waits at the side")
	RoadDriver.of(car).leave(false)
	_leave()
	var door: Interactable = other.get_node_or_null(^"StopDoor") as Interactable
	assert_not_null(door, "his window")
	door.begin(_world.player)
	assert_true(vw.stops.current.talking and vw.stop_panel.visible, "papers, please")
	vw.stops.current.violation = &"lamp"
	var trust: float = CrimeSystem.get_trust(0)
	var outcome: Dictionary = vw.stops.choose(TrafficStops.Choice.TICKET)
	assert_true(bool(outcome["right"]) and CrimeSystem.get_trust(0) > trust, "a fair ticket")
	assert_true(vw.stops.current == null and not vw.stop_panel.visible, "finished")
	await _steps(240)
	assert_true(other.get_speed_mps() > 1.5, "he drives on")
	other.free()
	# A stolen car in front; Z.
	_world.player.global_position = car.get_exit_position(0)
	car.global_transform = Transform3D(east, STREET + Vector3.UP * 0.1)
	_enter(car)
	var stolen: DrivableVehicle = _world.spawn_vehicle(&"hatchback", Transform3D(east, STREET + Vector3(16.0, 0.0, 0.0)), &"stolen", false)
	stolen.set_meta(&"criminal_type", CriminalCars.STOLEN)
	stolen.seat_figures(1, VehicleModel.Who.CRIMINAL)
	var answers: Array[Dictionary] = []
	vw.plates.checked.connect(func(record: Dictionary, _id: StringName, _radio: bool) -> void: answers.append(record))
	await _press(&"plate_check")
	await _steps(80)
	assert_true(answers.size() >= 1 and PlateRegistry.is_offence(answers[0]), "the computer knows it")
	assert_true(vw.hud.card.left_s > 0.0, "and shows it")
	vw.stops.begin(VehicleRadar.of_vehicle(stolen), CriminalCars.DECIDE_FLEE)
	assert_true(vw.chase.is_active() and vw.chase.target == stolen, "he runs, the chase is on")
	await _steps(200)
	assert_eq(vw.hud.meter.mode, &"chase", "the meter shows it")
	assert_true(stolen.get_speed_mps() > 5.0, "he is fast")
	# Boxed in: he gives up and gets out.
	stolen.damage.apply_damage(stolen.damage.max_points * 2.0 / stolen.spec.damage_factor)
	var results: Array[StringName] = []
	vw.chase.chase_ended.connect(func(_t: DrivableVehicle, r: StringName) -> void: results.append(r))
	for i: int in 600:
		await _steps(1)
		if not results.is_empty():
			break
	assert_eq(results, [ChaseDirector.STOPPED] as Array[StringName], "a dead engine ends it")
	var suspects: int = 0
	for node: Node in get_tree().get_nodes_in_group(&"suspects"):
		if (node as Node3D).global_position.distance_to(stolen.global_position) < 40.0:
			suspects += 1
	assert_true(suspects >= 1, "and a man stands in the street")


func _press(action: StringName) -> void:
	Input.action_press(action)
	await get_tree().process_frame
	await get_tree().process_frame
	Input.action_release(action)
	await get_tree().process_frame
