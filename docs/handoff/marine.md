# Hand-off: boats, trains, helicopter, drone, planes (w/marine)

Everything hangs on one GameWorld extension, `vehicles/special/special_vehicles_link.tscn`; `game_world.gd` is untouched.
**Every mission below has a short, working, tested example in `tests/unit/test_marine_missions.gd` – copy from there.**

## What the player can do
- **Boats** (9 kinds, `BoatCatalog.KINDS`): police boat (rank 13, bought = `police_boat`, tied up at `SpecialVehiclesLink.MARINA`),
  harbour police boat, smuggler boat, fishing boat, tour boat (elderly men), dinghy, barge, yacht "הגל השחור", escort boat. Keys as in
  a car (W/S/A/D, F siren, R tone, H horn, L searchlight, C camera, T mark). **E at the helm** does what fits: throw the life ring, fish
  something out, jump to the boat alongside, take in tow / cast off, moor, step ashore, walk on deck.
- **A partner takes the wheel** beside a boat that sails: first E = he holds hull to hull, second E = the jump, when a wave lifts both.
  Too early = a splash, wet, back on board. Nobody drowns: overboard passengers are pulled out by their crew, swimmers wait for the ring.
- **Freight train**: every 8 real minutes, night cars, stop at the Water Junction, level crossings with barriers, bells and lights,
  walkable roofs, ladders (E), beam before the bridge (Ctrl), empty cars on the track are pushed aside.
- **Red line**: 6 stations, 3-car trains by timetable, passengers (men, by day boys too), "סליחה, משטרה" (E), stairs, street doors of the
  underground stations, service walkway and service room. Under the ground the streets are not drawn (a ride: ~290 draw calls).
- **Helicopter** (rank 17): Space/Ctrl up/down, W/S, A/D turn, Shift+A/D slide, E lands / gets out, L light, Z belly camera, C view,
  T marks and follows. Hands off = it hovers. No storm, no fog in the harbour. **Drone** (rank 10): camera, thermal X, T marks, battery
  180 s, range 400 m, lands by itself when empty (then it has to be fetched).
- Saved: own boat and helicopter, timetables, drone battery, and where the officer was (at the helm, in the air, on the platform).

## API in one look
```gdscript
var link: SpecialVehiclesLink = SpecialVehiclesLink.find(get_tree())
link.spawn_boat(BoatCatalog.SMUGGLER, at, yaw, &"m35_fast", false)   # last: may the player take it?
link.give_boat(BoatCatalog.HARBOR_POLICE, &"harbor_loan")            # tied up in the marina
link.spawn_swimmer(at, &"n1_sailor"); link.spawn_plane(PlaneBuilder.DARK, at); link.spawn_ship(at, yaw)
link.call_helicopter(at, target, true, 5.0)                          # borrowed, in 5 s; send_helicopter_home()
link.launch_drone(true)                                              # borrowed
link.enter(node); link.leave(); link.hand_over_wheel(other_boat); link.jump_to(boat); link.get_vehicle_by_id(id)
BoatDriver.attach(boat).flee(from, along)  # travel_to, patrol, follow, chase, block, hold_alongside, drift_silently, stop_boat
```
Forward is **+Z** (people and places look along -Z). Events reported to MissionManager (subject): `vehicle_entered` (id),
`boat_docked` / `boat_docked_perfect` (mooring id), `passenger_overboard`, `boat_engine_stopped`, `boat_in_tow`, `boat_boarded` (boat id),
`collected` (swimmer id), `object_picked_up` (object id), `ride_done`, `metro_street`, `metro_platform` (station), `drone_launched`,
`drone_spotted`, `target_marked`, `photo_taken` (id), `helicopter_landed` (pad id).
Weather for tests and missions: TimeWeather, or `SpecialWeather.force_state(SpecialWeather.STORM)`. Shallows: `WaterProbe.add_shallow()`.

## Example per mission (function names in tests/unit/test_marine_missions.gd)
| Mission | What to use |
|---|---|
| 2.5 freight train | `link.freight.take_control(&"chase", s)`, `speed_limit`, `RoofRunner.start(suspect, train, 8, 4.3, 2)`, signals `junction_reached`, `train.rider_hit_beam` |
| 3.4 first boat | `give_boat(HARBOR_POLICE, &"harbor_loan")`, event `boat_docked_perfect` for the optional goal |
| 3.5 river chase | `ships.call_ship(true)` moves the bridge, `BoatDriver.flee(player, route)`, `add_shallow`, barrel = `FloatingObject`, tour boat reports `passenger_overboard` |
| 3.6 lighthouse | `Searchlight` + `is_lit(boat)`, `drift_silently()`, police boats with `BoatDriver.chase` |
| 3.8 storm | `fishers.damage_engine(9999)`, E = rope (`TowRope`, signal `parted`), event `boat_in_tow`, then mooring |
| 3.10 yacht | escorts: shots into the engine; `hand_over_wheel(yacht)`, event `boat_boarded`; bag = `FloatingObject` with `can_pick_up=false`, `bag.pick_up(raam)` |
| 4.7 metro | `metro.call_train(station, dir, s)`, `show_run`, `train.get_inside(car, z)`, `car.point_the_way(player, hale_pos)`, `metro.hold_at(run, MetroPlan.CITY_HALL)`, `MetroStructure.get_walkway(z)`, `get_service_room()` |
| 4.10 roof | `HelicopterPilot.attach(fox).start_and_take_off(40)`, `call_helicopter(roof, fox, true, s)` blocks it, signal `gave_up` |
| 5.4 radio tower | `launch_drone(true)`, people in group `drone_targets`, `drone.get_seen(&"drone_targets")` |
| 5.6 airfield | `plane.land(a, b)`, signals `stopped`, `pilot_reached` (E at the door), `take_pilot_out()`; `RunwayLamps` |
| 5.9 bunker | `call_helicopter` again = "go there"; `HelicopterPilot.orbit(at, r, h)`; `HeliRope.lower(heli).slide(person)` |
| 5.10 runway | `plane.take_off(to)` stops for anything on the vehicles layer: `way_blocked`, `pilot_gave_up` |
| נ1 נ5 נ6 נ7 | `spawn_swimmer` · empty boat with `set_engine(false)` · a `Mooring` at the lighthouse · tour boat with a dead engine, tow |
| מ2, call 20 | suspects at `train.get_inside(i, z)` · `hold_at` + an `Interactable` in the car, then `release(run)` |
| ת6 | `RunawayWagon.create(track, s)`, `let_go()`, wheel by E or `set_brake()`, `wagon_stopped`, `crossed_open_road` |
| שו4 | `plane.land_in_emergency(a, b)`, `landed_safely` |
| call 23 | as 3.4: a fishing or smuggler boat with `BoatDriver`, stop beside it, E |
| א10 | five cars in group `drone_targets`, `drone.get_seen`, `battery_empty` |
| א11 | rings are the mission's Area3D; `ships.call_ship(true)` when he starts, `HarborBridge.is_open` |
| א12 | `LandingPad.create(id)`, event `helicopter_landed` |

**Mission stage**: `SpecialStage` makes the same calls as `StageVehicles`. In `StageVehicles.build()`: `if SpecialStage.has_model(entry.model): return
SpecialStage.build(entry.model, entry.id, at, entry.params)`; in `drive_route / drive_towards / stop / flee`: when
`SpecialStage.is_special(node)` call the function of the same name (`report` = `stage.report`). Driver's place on deck after
`car_broke_down`: `SpecialStage.get_give_up_point(boat)`.

## Joining the city (done by `special_city_hooks.gd`, nothing to wire)
Tried in a throw-away merge with w/city (9c65c4f + its baked chunks): boats float on `WaterSurface` with its own clock; trains
follow `CityFrame.freight_track()`; the three `rail_crossings` close the `CityRoads` gates; the Harbor Bridge rises for the ship and waits
for it; GameWorld's water rescue leaves an officer on a deck, at a helm or in the metro alone; bullets (`CombatBus.shot_fired`) stop engines.

## Requests
- **Lead, merging**: `data/world/game_world_extensions.tres` – keep both the cars' `vehicle_world.tscn` and `special_vehicles_link.tscn`.
  Regenerate `strings.csv` with `tools/merge_strings.py`.
- **City**: no trees or props in `MetroPlan.PORTAL_RECT` (two trees grow through the ramp's roof), open ground in `PORTAL_HOLE`.
- **Landmarks**: halls of the two underground stations: `link.metro.structure.register_hall(MetroPlan.CENTRAL_SQUARE, hall)` (platform = `MetroPlan.
  get_platform(id, dir)`, +Z = way of the trains, origin on the edge at floor height). Station roof: a `LandingPad` with id `station_roof`.
- **Combat**: using the gear item `drone` should call `SpecialVehiclesLink.find(tree).launch_drone()`.
- **Officers**: `AirSupport` can use `link.call_helicopter(at, target)` instead of its own small model.

## Run and look
- Pictures: `godot --path . res://vehicles/special/test/special_gallery.tscn -- --show=heli_police --out=x.png [--night --cam= --look=]`;
  in the real world: `res://vehicles/special/test/special_in_world.tscn -- --do=boat|heli|drone|thermal|freight|ship|station|metro_ride --out=x.png
  [--night --storm --at=x,y,z --yaw=deg --station=metro_river_gate --skip=45]`.
- Tests: `godot --headless --fixed-fps 60 --path . -s res://tests/run_tests.gd -- test_marine_boats` (also `_rail`, `_metro`, `_aircraft`, `_link`,
  `_missions`).

## Verified
- `tools/ci/test_parallel.sh 3`: 560 passed, 0 failed, no script or engine errors. `content_check.py`: 0 findings. 81 of the tests are
  this area's: boats 17, rail 11, metro 8, aircraft 11, link 17, missions 17.
- The same 81 tests pass in the trial merge with w/city. There also by script, in the real city: the stairs of all 8 high platforms
  reach the sidewalk on foot, a ride River Gate -> under the river stays in the car, the ship passes the bridge in 128 s.
- Pictures of every type looked at, day and night, storm; three are in `docs/screenshots/marine_*.png` (taken in the trial merge).
- Measured there: boat on the river 664 draw calls / 320k triangles, helicopter over the city 430-530 / 210-350k, level crossing
  520 / 317k, platform 506 / 391k, underground platform 173 / 89k, crowded underground car 291 / 151k. Physics 1.3-8 ms per step here.
- Not verified: a gamepad in the hand, sound by ear, a real graphics card, the merge with cars / combat / stage (only read their APIs).

## Limits
- Measured with the software renderer only: draw calls and triangles are real, frame rates on the family's computer are not known.
- A crowded car on the elevated line costs up to ~800 draw calls together with the city (low preset: 60 % of the passengers).
- A train far from the viewer has no nodes. `show_run()` returns a train that is freed when nobody is near: check `is_instance_valid`.
- Helicopter and drone are assisted flight (they never crash); there is no damage model for them.
- Cars pushed by the freight train are moved aside, not wrecked. The cargo ship is an outside hull with a deck, no interior.

## Files outside my area
`core/input_bindings.gd` (appends `SpecialInput.get_rows()`), `actors/common/human_model.gd` (joins group `human_models`, for the thermal
picture), `data/world/game_world_extensions.tres`, `localization/strings.*` (generated), `CREDITS.md` (one line), `tools/audio_synth/
synth_marine_audio.py`.
