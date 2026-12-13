# Hand-off: LIFE (street life – traffic, criminal cars, pedestrians, kids)

Agent: LIFE, 13.12.2026. Godot 4.7.2, Compatibility. Everything procedural, men and boys only, no text on
screen (no new strings), no downloads. Took over `world/traffic/` (from WORLD) and `actors/civilians/`.

## What was built

| Piece | File | What |
|---|---|---|
| Numbers | `world/traffic/life_tuning.gd` (`LifeTuning`, Resource) | every street-life number [proposal]; caps come from `Constants` |
| Lane graph | `world/traffic/traffic_lane_graph.gd` (`TrafficLaneGraph`, Resource) | lanes as polylines + axis, stop line, light index, next lanes, yield lanes, junction flag, speed. `build_cross()` makes a 4-way junction: 4 approach lanes (end at the stop line), 4 exit lanes, 12 connectors (straight, right turn, left turn as Bezier curves). Left turns yield to the oncoming approach / straight / right-turn lanes. Right-hand traffic. |
| Traffic | `world/traffic/traffic_manager.gd` (`TrafficManager`, rewritten, legacy API kept) | see below |
| Light | `world/traffic/traffic_light.gd` | added `force_phase(phase, hold)` + `hold_phase` (tests, cut-scenes); nothing else changed |
| Drop-in | `world/traffic/street_life.gd` (`StreetLife`) | builds graph + TrafficManager + PedestrianCrowd for one junction and wires them |
| Pedestrians | `actors/civilians/pedestrian_crowd.gd` (`PedestrianCrowd`, rewritten, legacy API kept) | HumanModel men (varied `random_civilian` looks), boys with a man by day, crossing on walk, step aside for siren / shout, AI LOD |
| Court | `actors/kids/basketball_court.gd` (`BasketballCourt`) | procedural half court (slab, painted key, lines, 3-point arc, hoop pole + arm, backboard with square, rim, see-through net, fence posts + rail with a gate gap, bench) + 5 boys + a ball that is dribbled, shot at the rim, bounces and is picked up |
| Lookout | `actors/kids/gang_lookout.gd` (`GangLookout`), `actors/kids/whistle.wav` | boy on a corner; whistles and runs away when a police car comes within 35 m; comes back after 60 s |
| Test scene | `world/traffic/test/life_test.tscn` + `.gd` | stage-0 street (its own legacy traffic and crowd removed) + StreetLife + court at (186, 0, 30) + lookout at the east end + parked police car |
| Tests | `tests/unit/test_life_traffic.gd` (9), `tests/unit/test_life_kids.gd` (7) | see "Verified" |
| Screenshots | `docs/screenshots/life_street.png`, `life_court.png`, `life_pair.png` | eye level, 16:00 (street: cars waiting at the red, a dark criminal sedan with brake lights, taxis, men walking; court: 5 boys, ball at the rim; pair: a boy walking beside a man) |

`PedestrianKit` (`actors/civilians/pedestrian_kit.gd`, the old 5-mesh men) is no longer used by anything;
left in place, can be deleted. `CarKit` stays (station preview uses it).

### TrafficManager behaviour
- Cars follow lane curves, pick a random next lane at each lane end (straight / right / left), stop the car
  centre `stop_margin_m` (3.3 m) before the stop line on red, on yellow when they can still stop
  (commit rule), keep `car_min_gap_m` (7.5 m centre to centre) to the car ahead on this lane and the next two
  lanes, give way before a left turn while an oncoming car is moving within 28 m of the junction.
- Brake for the player car (cone 30 m × ±2 m in front) and for people crossing (`obstacle_provider`).
  Blocked by the player car for 1.5 s → honk (`audio/sfx/horn.wav`, 0.45 s, bus Vehicles, 8 s cooldown,
  signal `honked`). Not while the siren is on.
- Siren (`player.is_siren_on()`): cars within 45 m (not inside the junction) move 1.7 m to the right and
  stop; back in lane when the siren is off or the police car is 60 m away (partE behaviour).
- Spawn / despawn ring: with `start_auto()` the count follows `Constants.QUALITY_TRAFFIC_CAP` (or
  `max_cars_override`); new cars enter at entry lanes 60–400 m from the player; cars beyond 400 m or at the
  end of a dead-end exit lane are removed. All cars are kinematic on curves; cars within 60 m of the
  player get an `AnimatableBody3D` box on `PHYSICS_LAYER_VEHICLES` (the police car bumps into them).
- Criminal cars: `CrimeSystem.get_criminal_car_count(district, TimeWeather.is_night, quality)` (=
  ceil(crime × 0.08) by day / × 0.12 at night, ≤ half the cap, 0 at crime 0), refreshed every 2 s; only
  cars outside the 60 m radius change (no paint swap in view). Look: ordinary sedans in dark paints (no taxi).
  35 % have `wanted = true`. Drive ×1.25 faster, 0.6 × the gap, never stop for yellow, run a red with
  15 % (day) / 30 % (night) chance per approach. Running a red / speeding inside the player's view (70 m and
  inside the active camera frustum, no occlusion ray) → `traffic_crime_witnessed(car_id, plate, crime, pos)`
  (`&"red_light"` / `&"speeding"`, 10 s cooldown per car).
- CameraSystem feed every 0.2 s: `CameraSystem.update_vehicle(car.id, car.plate, pos)`, and
  `remove_vehicle` on despawn – only for graph traffic with auto spawn (the legacy stage-0 street is fed by
  its owner, e.g. the monitor wall test, so no car is reported twice). Plates: US style `7ABC123` (no I, O, Q).

### PedestrianCrowd behaviour
- Walk both sidewalks of the X street, wait at the curb, cross on `TrafficLight.can_cross()` (or cross the
  X street at the crosswalk, 50 %). Siren within 25 m: people crossing hurry (×1.8), people near the curb
  step back 3.6 m from the road and look at the car for 2.5 s. `notify_shout(origin, radius)` (StreetLife
  connects `PlayerController.shouted`): everybody in range steps aside.
- AI LOD by distance to the active camera (else the player): ≤ 40 m think every 0.1 s, animate every frame;
  ≤ 120 m think every 0.5 s, `HumanModel.anim_interval_s` 0.1; beyond: model hidden, moved every 0.5 s.
- Cap: `Constants.QUALITY_PEDESTRIAN_CAP` (men + boys). Every 4th man (index 1, 5, 9 …) has a boy at his side
  while `KIDS_FIRST_HOUR` ≤ hour < `KIDS_CURFEW_HOUR` (07:00–19:30). At 19:30 the boy walks into the building
  line and is removed within 6 s. A boy joins again in the morning only while his man is not near the
  camera. Boys carry an `ArrestableComponent` with `is_child = true` and are in group `kids`.

### Kids
- Court: boys only between 08:00 (`court_open_hour`) and 19:30; at 19:30 they walk out of the gate and are
  removed (at the latest after 25 s). Signals `boys_arrived`, `boys_went_home`.
- Lookout: in group `kids` (node and model), `ArrestableComponent.is_child = true`; police = nodes in group
  `police_vehicle` or `watch_targets`. States WATCH → ALERT (whistle, SHOUT pose 0.5 s) → RUN (5 m/s, 40 m)
  → AWAY (hidden; back after 60 s when no police is near and kids are allowed). Not on the street after 19:30.
  Signals `whistled(pos)`, `fled`, `returned_to_post`.

## API for the slice / station (how to drop street life into a scene)

```gdscript
var life: StreetLife = StreetLife.new()          # at the world origin
life.light = junction_light                      # TrafficLight of the junction (TrafficLight.new() + half_road)
life.center = Vector3.ZERO                       # junction centre
life.half_x = 170.0; life.half_z = 90.0          # lane ends from the centre (X street / Z street)
life.lane_offset = layout.lane_half_offset       # 1.75
life.half_road = layout.half_road                # 6.0 (crowd)
life.stop_distance = StreetKit.stop_line_distance(layout)
life.sidewalk_half_length = 140.0                # crowd walks x in ±this
life.pedestrian_count = 15                       # capped by quality
life.district = 0                                # South Quarter (criminal-car count)
add_child(life)                                  # builds everything in _ready()
life.set_player(police_car)                      # or the PlayerController; again when he enters / leaves the car
life.traffic.traffic_crime_witnessed.connect(dispatch_handler)
add_child(BasketballCourt.new())                 # set position; hour_override < 0 = TimeWeather
var lookout: GangLookout = GangLookout.new()     # position = his post; flee_direction optional (local)
police_car.add_to_group(&"police_vehicle")       # so lookouts see it
```
Other layouts: build a `TrafficLaneGraph` yourself (`add_lane`, `connect_lanes`, `add_yield`, or several
`build_cross` graphs), then `traffic.load_graph(graph, lights)` + `traffic.player = …` + `traffic.start_auto()`.
The graph is a Resource and can be saved as `.tres` by the South Quarter generator.
TrafficManager public: `step(delta)`, `spawn_car(lane, offset, criminal)`, `despawn_car(car)`,
`set_criminal(car, on)`, `refresh_criminals(force)`, `apply_criminal_target(n, force)`,
`get_criminal_target()`, `static compute_criminal_target(crime, night, quality)`, `get_car_count()`,
`get_criminal_count()`, `static make_plate(rng)`, `player_can_see(point, player_pos)`; signals
`traffic_crime_witnessed`, `car_spawned`, `car_despawned`, `honked`. Exports `tuning`, `district`,
`auto_spawn`, `feed_cameras`, `report_wanted_plates` (off: wanted plates are not pushed into
CameraSystem's saved wanted list), `max_cars_override`. Legacy (unchanged signatures, the stage-0 street
still uses them): `light`, `add_lane()`, `add_car()`, `add_car_node()`, `lanes`, `cars`, `Lane`, `Car`.

## How to run / see it

```
godot --path . res://world/traffic/test/life_test.tscn -- --hour=16 [--siren]
godot --headless --path . res://world/traffic/test/life_test.tscn -- --quit=300   # prints counts
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy \
  --resolution 1280x720 res://world/traffic/test/life_test.tscn -- --shot=street|court|lookout|pair --frames=150 --out=/tmp/x.png
```

## Verified (in `/tmp/life/proj`)

- `godot --headless --path . --import`: clean.
- `godot --headless --path . res://world/traffic/test/life_test.tscn -- --quit=300`: no error, no warning,
  no leak; prints `cars 25 (criminal 7), people 19 (boys 4), court boys 5` (medium preset, South Quarter
  crime 85 by day → 7 criminal cars, as the formula says).
- `godot --headless --path . --quit-after 120 res://world/test/stage0_street.tscn`: clean (legacy API path,
  now with HumanModel men; the 10 leaked instances it printed before are gone too).
- `godot --headless --path . -s res://tests/run_tests.gd`: all pass (240 at 01:08 UTC, 16 of them LIFE):
  lane graph shape (20 lanes, 4 entries, right-hand side), red light stop (stops ≤ the stop line, waits,
  drives on at green), following distance (never closer than the gap), left turn yields to an oncoming car,
  siren pull-over (1.7 m right, stops, returns) + stops behind the player car and honks, criminal count =
  formula = CrimeSystem for every preset / crime / day-night and ≤ half the cap, criminal flags follow the
  target (faster, shorter gap), red-light crime signal, plate format and ids, court hours (boys at 16:00,
  0 after 19:30 / at night / at 06:00, back at 09:00), the ball is played and never under the court, kids
  never tackled / cuffed / forced out of FREE (court boys + lookout), lookout watches → whistles once →
  runs away from the car → gone, no lookout after 19:30, crowd = 15 men + boys only by day, 0 boys after
  19:30 (men stay), shout → step aside, LOD near / mid / far.
- `python3 tools/content_check.py`: OK (260 files, 0 findings).
- Strict pass (throw-away copy with untyped declaration, unsafe property / method / cast / call argument,
  shadowing, integer division, unused variable / parameter set to error): all 11 LIFE scripts load.
- Fresh copy of the whole repo at 01:16 UTC (after copy-back, other agents' files included): import clean;
  tests 274 passed, 2 failed – both not LIFE (`test_district_layout` street names and
  `test_menus_settings`, their strings are not merged yet); all 16 LIFE tests pass; `life_test` runs clean.
- Also checked headless: `world/test/stage0_main.tscn`, `ui/monitors/test/monitor_wall_test.tscn`,
  `world/slice/slice_main.tscn` (all use the stage-0 street = the legacy TrafficManager / crowd path): no error.
- Night run (`--hour=22`): 11 criminal cars (ceil(85 × 0.12)), 0 boys anywhere. `--siren` run: clean.
- Screenshots looked at: street, court, pair (and a lookout shot that was too far away to be useful – not kept).

## Known problems / limits (honest)

- The test scene's court stands beyond the east end of Street 4 on the bare ground plane (no buildings
  there); in the South Quarter it belongs next to Street 5 (generator's job to place it).
- Cars never collide with each other at merges (two connectors into one exit lane only see cars already on
  the exit lane); with the light phases and the left-turn yield this is rare. No lane changes, no overtaking.
- "Near cars are physics bodies" is done as kinematic `AnimatableBody3D` boxes (the player car bumps them;
  they do not get pushed or damaged). A real `VehicleBody3D` swap for crashes is not built.
- Pull-over moves the car 1.7 m right even where a parked car or the curb would be (no checks).
- Player sight for traffic crimes = distance + camera frustum, no occlusion ray.
- Pedestrians only know the stage-0 shape (one X street with sidewalks, one crossing street at the origin).
  The South Quarter needs a sidewalk graph (same idea as the lane graph) – not built.
- People do not avoid each other; no idle groups, no benches, nobody enters shops.
- The court boys do not avoid each other; the ball does not hit the rim / board (it falls through the rim
  area). No sound for the ball yet.
- The lookout does not hide or avoid walls while running (straight line 40 m).
- Criminal cars by night use `TimeWeather.is_night` at the time of the 2 s refresh; switching day → night
  raises the count only as cars leave the 60 m radius.

## Lead: please merge

1. No new autoload, no input action, no project setting, no strings (`localization/parts/life.csv` has only
   the header).
2. `vehicles/police_car.gd` (VEHICLE): please `add_to_group(&"police_vehicle")` in `_ready()` so lookouts
   react to every police car without the scene doing it (the test scene adds the group itself).
3. Optional: move `LifeTuning` defaults into `data/` as a `.tres` when gameplay wants to tune them.
4. The weapon / fire code should block the trigger when a node in group `kids` is in the line of fire
   (CLAUDE.md §2); LIFE puts every boy (court, lookout, crowd) in that group.
