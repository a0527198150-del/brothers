extends StationWorldCase
## The yard's books and the real fleet of the vehicles area (FleetBridge). Without that area there is nothing to check.

const FLEET_SCRIPT: String = "res://vehicles/world/vehicle_fleet.gd"


func test_bought_fitted_dented_and_repaired_on_the_real_car() -> void:
	if not ResourceLoader.exists(FLEET_SCRIPT):
		assert_false(FleetBridge.new().connect_to(get_tree()), "no fleet, no bridge")
		return
	await spawn_world()
	set_rank(20)
	give_money(500000, 100000)
	StationOps.buy(&"garage")
	pass_hours(7.0)
	var vehicle_link: VehicleLink = link.find_children("*", "VehicleLink", false, false)[0] as VehicleLink
	var bridge: FleetBridge = vehicle_link.bridge
	vehicle_link.step()
	assert_eq(bridge.ids.get(StationOps.fleet.active_id), &"police_car", "the station's own car")
	assert_eq(StationOps.buy(&"new_cruiser"), &"")
	assert_eq(StationOps.buy(&"old_sedan"), &"")
	var cruiser: int = StationData.i(StationOps.fleet.vehicles[1]["id"])
	var sedan: int = StationData.i(StationOps.fleet.vehicles[2]["id"])
	await _hours(vehicle_link, 1.5)
	var car: Node3D = bridge.fleet.call(&"get_vehicle", bridge.ids[cruiser]) as Node3D
	assert_not_null(car, "the new car stands in the yard")
	var private_car: Node3D = bridge.fleet.call(&"get_vehicle", bridge.ids[sedan]) as Node3D
	assert_true(private_car != null and not private_car.is_in_group(FleetBridge.POLICE_GROUP), "his own car too, and it is no police car")
	assert_eq(StationOps.fleet.buy_upgrade(cruiser, &"upg_engine_1"), &"")
	vehicle_link.step()
	assert_true(bridge.fleet.call(&"get_vehicle", bridge.ids[cruiser]) == null, "away in the workshop")
	await _hours(vehicle_link, 13.0)
	car = bridge.fleet.call(&"get_vehicle", bridge.ids[cruiser]) as Node3D
	assert_true(car != null and bool((car.get(&"upgrades") as Object).call(&"has", &"engine_1")), "back with the engine")
	(car.get(&"damage") as Object).call(&"apply_damage", 60.0, 0)
	vehicle_link.step()
	var stage: int = StationData.i((car.get(&"damage") as Object).get(&"stage"))
	assert_true(stage > 0 and StationData.i(StationOps.fleet.get_vehicle(cruiser)["damage"]) == stage, "dents are in the books")
	assert_eq(StationOps.fleet.repair(cruiser), &"")
	vehicle_link.step()
	await _hours(vehicle_link, 5.0)
	assert_eq(StationData.i((car.get(&"damage") as Object).get(&"stage")), 0, "whole again")
	assert_eq(StationData.i(StationOps.fleet.get_vehicle(cruiser)["damage"]), 0)


func _hours(vehicle_link: VehicleLink, hours: float) -> void:
	pass_hours(hours)
	for _n: int in 4:
		vehicle_link.bridge.fleet.call(&"_process", 10.0)
		await frames(2)
		vehicle_link.step()
