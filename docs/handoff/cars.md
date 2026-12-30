# Hand-off: land vehicles (area "cars")

Everything on wheels: 40 vehicle types, driving, damage, drivers (AI), chases, traffic stops, tailing, races, the
station's fleet. Runs in `res://world/game/game_world.tscn` through the extension `vehicles/world/vehicle_world.tscn`.
`docs/handoff/vehicle.md` (stage 0) is still right about sounds and the driving model; its parts about
`PoliceCarBuilder` and the old `TrafficCar` look are replaced by this file.

Conventions: car forward = +Z, +X = the driver's (left) side, origin on the ground. Vehicle ids = `VehicleCatalog.IDS`
(`old_cruiser new_cruiser prisoner_van motorcycle k9_vehicle jeep pursuit_cruiser unmarked_car armored_cruiser
command_vehicle hq_car sedan old_sedan hatchback pickup small_van luxury_sedan limousine sports_car taxi city_bus
long_hood_truck box_truck tow_truck refrigerated_truck flour_truck garbage_truck money_transport race_car meir_race_car
muscle_car baron_limousine black_suv tractor ambulance fire_engine forklift civil_motorcycle dirt_bike bicycle`).
Numbers per type: `data/vehicles/<id>.tres` (`VehicleSpec`; regenerate with `vehicles/tools/build_vehicle_data.gd`).

## Quick start for mission authors

```gdscript
var world: GameWorld = ...                      # the running world
var vw: VehicleWorld = VehicleWorld.find(get_tree())
var truck: DrivableVehicle = world.spawn_vehicle(&"flour_truck", xform, &"truck_1", false)  # false = he may not get in
truck.seat_figures(2, VehicleModel.Who.CRIMINAL)     # people seen inside (CIVILIAN POLICE CRIMINAL RAFI MEIR PRISONER)
truck.model.set_window_tint(0.8); truck.set_paint(a, b); truck.set_plate("482-ק17")
```

**Getting in and out.** `world.enter_vehicle(v, seat := 0)` (seat 1.. = passenger while a RoadDriver drives), `world.exit_car()`,
`world.get_player_vehicle()`, `world.register_vehicle(v)` for one you built yourself. Signals
`player_entered_vehicle / player_exited_vehicle`. Partners take free seats by themselves; on a motorcycle they stay behind.
Prisoners: `v.seat_person(suspect, VehicleModel.Who.PRISONER, true)`, `get_prisoner_capacity()`; E at the rear door does it.
Civilian cars of the street have no door for the player (the police take no cars). Input off for a cut-scene:
`v.set_controlled(false)` or drive by script: `v.set_drive_input(gas, brake, steer, handbrake)`.

**Drivers** (`vehicles/ai/road_driver.gd`). Hire one, give one order; `behaviour_done(id, result)` tells the end.
```gdscript
var driver: RoadDriver = RoadDriver.hire(truck, DriverProfile.make(DriverProfile.HEAVY), VehicleModel.Who.CRIMINAL)
driver.go_to(point, siren, arrive_radius)   # "arrived"           driver.patrol(area)
driver.follow(target, 8.0)                  # convoy, unit        driver.tail(target, 60.0)      # keeps lights, distance
driver.flee([police_car])                   # "gave_up"/"arrived" driver.hunt(prey, &"pit")      # follow pit ram box_front box_side
driver.block(point, street_heading)         # parks across        driver.escort(car, threats, side)
driver.pull_over()                          # right side, waits, hands on the wheel; .release(driver) = drives on
driver.race(course, slot)                   # rubber band; .pace = skill      driver.leave() # gets off the wheel
```
Profiles: civilian careful heavy officer nervous criminal getaway tail convoy racer sleepy, `make_officer(skill 1..10)`.
Faults for missions: `profile.drift_m` (falling asleep), `wobble_deg` (loose wheel), `brake_share` (worn brakes),
`mistakes_per_min`, `nerve`. Far from the player (110 m) drivers run on rails without physics, within 75 m physically
(`driver.always_physics = true` forces it). Waypoints of your own: `driver.set_path_points(points, limit_mps)`.

**Chase** (`vw.chase`, `ChaseDirector`): `vw.chase.start(v, {options})`, results by `chase_ended(v, result)`:
`stopped` (the people get out: hands up or on foot as `Suspect`s, signal `suspects_out`), `escaped`, `reached` (his hideout),
`cancelled`. Options: `kind` (`CriminalCars` id), `profile`, `pace` 0..1, `hideout` Vector3, `area` Rect2, `rams`,
`stress_factor`, `hesitation`, `wrong_turns`, `units` false = no backup, `mission` true = no open-world effects and the
car stays, `silent`, `suspect` {config of the people}, `surrender` 0..1. During it: `order_roadblock(at, standing)`,
`order_spikes(at, standing)`, `lay_strip`, `add_unit(style)`, `air_support = true` (drone, helicopter), `heat`, `state`, `cancel()`.
Mission events: `chase_started chase_stopped chase_escaped chase_reached car_stopped car_fled traffic_stop_done plate_checked`
with the vehicle id. Rules: seen within 250 m (170 at night), 20 s unseen and 250 m away = search circle 300 m, 75 s.
PIT up to 110 km/h with 25 km/h difference. A driver gives up boxed in, spun, on his rims, with a dead engine or out of nerve.

**Traffic stop**: siren behind a car for 1.6 s, or `vw.stops.begin(VehicleRadar.of_vehicle(v), &"stop" | &"flee" | &"ram")`.
Then E at his window, panel (1-4 / mouse / pad), `resolved(outcome)`. `vw.stops.enabled = false` while a mission does not want it.
Make a criminal car: `v.set_meta(&"criminal_type", CriminalCars.STOLEN)` (stolen_car gang_car smuggling_van counterfeit_truck getaway_car).
**Plates**: `PlateRegistry.get_shared().register("482-ק17", CriminalCars.PLATE_WANTED, "name", &"baron", &"box_truck")`; Z, 2 s behind, or radio.

**Tail** (missions 2.1, 2.3): `vw.tail.start(target, vw.get_lead)`; signals `warned` (first time full: change his way), `blown`,
`lost`, `losing(seconds)`; `alertness`, `lose_distance_m`, `add(x)`. Meter shown by itself. Lights off: `v.set_lights_off(true)`.

**Race** (5.2, challenges):
```gdscript
var course := RaceCourse.new(); world.world_root.add_child(course)
course.setup(PackedVector3Array([start, gate, ..., finish]), laps, closed, over_streets)
var mine := world.spawn_vehicle(&"meir_race_car", course.get_grid_transform(0)); course.add_racer(mine, true)
RoadDriver.hire(rival, DriverProfile.make(DriverProfile.RACER), VehicleModel.Who.CRIMINAL).race(course, 1); course.add_racer(rival, false, tr("KEY"))
vw.start_race(course, 3.0)                  # countdown, HUD; course.finished(results: [{racer, place, time, name, player, out}])
```

**Damage**: `v.damage.apply_damage(points, VehicleDamage.Zone.FRONT)`, `apply_bullet(world_point)`, `burst_tire(1..4)`, `repair()`,
`stage` 0-4 (4 = engine dead), signal `damage_stage_changed`. Armoured types ignore bullets. No explosions.
**Loads**: `car.load_onto(tow_truck)` / `unload(xform)`; a Node3D child of the vehicle is fine for goods.
**Surfaces**: ground body meta `surface` = asphalt old_asphalt cobble gravel dirt rail grass puddle, or
`VehicleSurface.set_provider(func(position) -> StringName)`; grip, dust and shaking follow.

## The fleet (garage terminal, shop UI)

`VehicleFleet.find(tree)` / `vw.fleet`. Buying an item of `equipment_prices` with a vehicle id orders it (1 game hour to the yard).
`get_owned_vehicles()` -> rows {id, type, name_key, number, where, stage, flats, repair_cost, repair_hours, upgrades, paint, hours_left, job};
`bring_out(id)`, `put_away(id)`, `repair(id)`, `get_upgrade_block(id, upgrade)`, `buy_upgrade(id, upgrade)`, `use_paint(id, paint)`,
`tow(vehicle)`; they answer &"" or the reason (`no_money rank previous owned away in_use fine unknown`). Upgrades with texts and
prices: `GarageCatalog.get_default()` (22: engine, brakes, tyres, armour 1-2, push bar, side light, computer, sirens, paints).
Signals `fleet_changed`, `vehicle_ready(id, reason)`. Yard places: `data/vehicles/fleet_settings.tres` (station's local frame; 4 free, 10 / 20 with
the items `parking_1` / `parking_2`). When the yard is full a new car waits in the garage: `bring_out(id)` later.
Saved in `GameState.flags["vehicle_fleet"]`: place, damage, tyres, upgrades, paint, orders, repairs, the car he sat in.

## Player keys that work

W/S/A/D, Space, F lights and siren, R tone, H horn (hold = air horn), C near / far / hood / driver's seat, Z plate, T mark,
Q wheel (`pursue roadblock spikes plate_check call_tow` with a mark), E out, E at the boot of a police car = spike strip,
E on the road = lays it, E on it = picks it up (rank 6 and bought, or `vw.spikes.lent = true`).

## After the merge with the city roads (CityRoads)

All drivers use `RoadNetwork.get_active()`. Only `VehicleWorld._build_network()` builds it: give the city's lanes as one
`TrafficLaneGraph` to `RoadNetwork.from_graph(graph, streets, junctions, lane_streets)` (streets = [{id, name_key, half_road}],
`lane_streets` = street id per lane, for roads that are no straight grid) and set `network.lights`. Street traffic
(`TrafficManager.load_graph`) uses the same graph. Alleys for fugitives: `network.add_shortcut(points)`.

## Checked

- `tests/unit/test_cars_*.gd`: every drivable type is entered and left in the real GameWorld; partner and prisoner seats; tail
  meter; decisions and plates by seed; judging a stop; damage; upgrades; fleet orders / repair / save; tow; own spikes; race rules.
- Long simulations, `godot --headless --path . --fixed-fps 60 -s res://tests/run_tests.gd -- --dir=res://tests/play/cars/ [filter]`:
  all 40 types drive 100 m, brake and turn; drivers; chase (escape, spikes, roadblock, PIT, boxed in, hideout); a street
  race; a stop, a plate check and a runaway in the GameWorld.
- Draw calls (Compatibility, low preset, same street view, own car): 4 instead of 61; a street car 1-2 instead of 6.
  The whole view stays at 545-766 draws, 325k-395k triangles: the district itself (514-716 / 285k-368k) is over the budget.
- Pictures looked at: line-up near / back / side / far / night, chase day and night rain, stop panel, yard, tow truck with a car,
  motorcycle leaning, cockpit day and night, roadblock with spikes, race. Saved: `docs/screenshots/cars_*.png`.
- See it: `xvfb-run ... godot --path . res://vehicles/test/lineup.tscn -- --out=/tmp/x.png [--types=a,b] [--back|--side|--night|--far|--hurt=0.6]`.

## Not done / limits

- Only the South Quarter has roads for the drivers until the merge. Boats, helicopter, train: other areas.
- Sounds were not heard on a real sound card. Speeds and durations of chases were tuned in simulation, not by a player.
- `score +100` for a PIT and the shop's price rows are data only (`ChaseTuning.pit_score`, `pit_done` signal): a mission adds it.
- Prisoners in the van sit on the seats, they do not walk to them; the player gets in and out without a door animation.

## Edited outside my area (please keep when merging)

`world/traffic/traffic_manager.gd` + `life_tuning.gd` (vehicle types by hour and district, criminal kinds, sirens, bus stops,
real vehicles and spikes on the road, `take_over`), `world/game/game_world.gd` (`car: DrivableVehicle`, seats, `spawn_vehicle`...),
`world/game/district_life.gd` (view distance), `data/world/game_world_extensions.tres` (+1), `actors/officers/partner.gd` +
`ai_world_link.gd`, `actors/criminals/suspect.gd` (flight by car = a chase) + `rear_door_point.gd`, `actors/actor_factory.gd`,
`actors/common/test/human_gallery.gd`, `data/radio/commands.json` (pursue / roadblock / spikes also to the dispatcher; the tow
truck needs no free officer), `tools/audio_synth/synth_vehicle_audio.py`, `tests/run_tests.gd` (`--dir=`), five existing tests. Deleted:
`vehicles/police_car_builder.gd`, `shaders/vehicle_light.gdshader`.
