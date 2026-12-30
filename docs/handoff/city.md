# Hand-off: CITY CORE (whole city frame, layout format, roads, traffic, weather, map)

Agent: CITY-CORE, 2026-12-30. Godot 4.7.2. Replaces `docs/handoff/district.md` (kept for history: chunk `.tscn` files,
`DistrictLayoutSouth`, per-tile HLOD files are gone).
Coordinates everywhere: world metres, x = east, z = south, north = −Z, street level y = 0. Yaw 0 = front looks south (+Z),
`PI` = north, `PI/2` = east, `-PI/2` = west. Master plan: `data/city/city_plan.gd` (`CityPlan`).

## 1. For a district agent: the short way
1. Your files: `world/generator/layouts/layout_<id>.gd` (`static func build(seed_value: int = SEED) -> DistrictLayout`),
   your landmark scripts (`world/landmarks/<...>.gd`, extend `Landmark`), your strings `localization/parts/<area>.csv`.
   What is there now is a simple base layout. Replace what you like, **keep the streets that reach the district border
   at the same coordinates** (they join the neighbours and the frame, `CityPlan` "connect" values).
2. Rebuild: `tools/build_city.sh harbor` (layout + chunks; several ids or none = all, whole city ≈ 30 s), or
   `godot --headless --path . -s res://world/generator/district_build.gd -- --district=harbor`
   (`--chunk=0,1` one chunk, `--layout-only`, `--bake-only`, `--props`). Then commit `world/chunks/*.res`, `world/hlod/*.res`,
   `data/districts/layout/<id>_layout.tres`. **If your streets changed at a border, rebuild the neighbour too.**
   After a merge of several districts: `tools/build_city.sh` once (`test_district_generator` fails while chunks are stale).
3. Check: `godot --headless --path . -s res://tests/run_tests.gd -- district` and `-- city_`;
   `godot --headless --path . -s res://tests/play/city_ground.gd` (every lane has ground under it: must say `0 bad`);
   `godot --headless --fixed-fps 30 --path . -s res://tests/play/city_drive.gd -- [legs] [--traffic] [--rain] [--log]`
   (the police car is driven over all bridges and through the tunnel to every district: 11 legs, ≈ 70 s).
4. Budget at street level, quality low, with traffic and people: ≤ 500 draw calls, ≤ 250 k triangles. The base city uses
   the numbers in section 9, so a view has about 150–300 draw calls left for landmarks.

## 2. DistrictLayout: every field
Dictionaries, written by hand or (better) through `LayoutKit` (`world/generator/layouts/layout_kit.gd`).

| Field | Content |
|---|---|
| `district_id, district_index, chunks, bounds, chunk_size, seed` | Filled by `LayoutKit.start(index, seed, style, ground)`. |
| `style` | DistrictStyle id of ordinary buildings (section 4). |
| `sidewalk_width` | For every street without its own `sidewalk`. 0 = country roads. |
| `ground` | Ground between lots: a ground key (section 6). |
| `streets` | Straight streets: `LayoutKit.street_x / street_z(lay, id, name_key, z or x, from, to, half, options)`. |
| `paths` | Curved / sloped roads: `LayoutKit.path(lay, id, name_key, points, half, options)`: Catmull-Rom smoothed, a point every 6 m; y follows `CityPlan.ground_height` unless `keep_y`. |
| `lots` | Everything that fills land (section 3): `LayoutKit.lot(lay, id, kind, rect, facing, options)`. |
| `landmarks` | Runtime places (section 5): `LayoutKit.landmark(lay, id, script, front centre, yaw, options)`. |
| `props` | `{kind, position, yaw, scale}`: `LayoutKit.prop`. Kinds: section 6. |
| `fences` | `{kind, points, height, lift}`: `LayoutKit.fence`. Kinds `chain, barbed, iron, wood, wall, concrete, hedge, rail` (promenade railing). Solid. |
| `power_lines` | `{points, spacing}` wooden poles with wires on the ground. |
| `signs` | Hebrew boards `{text_key, position (centre), yaw, size (m), style}`: `LayoutKit.sign_board`. Styles `shop shop_red shop_green shop_white grocery works highway road police industrial wood stone neon_blue neon_red`. All boards of a chunk share an atlas (1–2 draw calls). |
| `custom` | `{script, rect}`: your own geometry (section 7). |
| `cameras` | Security camera points `{id, position, target, fov_deg, pole}`: `LayoutKit.camera`. **Ids and count are fixed** by `data/cameras/`; ≥ 4 m up; the pole is built unless `pole: false` (camera on a wall). |
| `locations` | Mission places `{id, position, provided_by, yaw}`: `LayoutKit.location`. Registered city-wide at world start whether the chunk is loaded or not. |
| `hot_spots` | `{id, name_key, position}` (partA). Data only: dispatch / crime owners read them. |
| `kid_zones` | `{id, kind (&"court", &"club", &"school"), rect}`: boys by day only (until 19:30). A `court` zone gets the basketball game; its lot must be longer in x than in z. |
| `lookout_posts` | Array of Vector3: gang lookouts (boys who whistle and run) stand there while crime ≥ 25. |
| `elevated` | `{from, to}` elevated metro deck along Z or X. |
| meta `terrain_cell` | Terrain grid of sloped chunks (default 10 m). |

### Street and path options
| Key | Default | Meaning |
|---|---|---|
| `half_road` | 7 | Half the asphalt, curb to curb. Usual: 7 street, 12.5 Liberty, 8.6 coast road, 5–6 lane. |
| `sidewalk` | layout's | Width each side. Streets of different widths meet in one junction without further data. |
| `lanes` | 1 | Traffic lanes **per direction**. |
| `median` | 0 | Half width of a planted median (`trees` true by default when > 0.5). |
| `parking` | lanes 1, half ≥ 6, sidewalk > 0 | A parked lane at the curb (2.4 m). |
| `kind` | `street` | `highway` (90 km/h), `avenue` (50), `street` (40), `lane` (30), `track` (30), `alley` (5). Decides rank (who yields), default speed, furniture. `alley` carries no traffic. `lane` and `track` lie on earthworks: the terrain is raised or cut to meet them; every other kind on a slope gets concrete sides and, high up, pillars. |
| `surface` | `asphalt` | `asphalt, asphalt_new, asphalt_old, cobble, gravel, dirt`: look **and** grip. |
| `speed_kmh` | by kind | Speed limit (traffic, `CityRoads.get_speed_limit`). |
| `signals` | true | false = no traffic light at its junctions (stop / yield signs instead). Lights only appear where **all** arms are town streets with sidewalks. |
| `lamps` | sidewalk > 0 | Lamps; without a sidewalk one side, every 42 m. |
| `cars` | true (alley false) | false = pedestrian street, no lanes. |
| `guard_rail` | none | `both, left, right` (seen in point order). |
| `shoulder` | 1.2 without sidewalk | Gravel strip of country roads. |
| `keep_y` | false | Path only: use the y of your points (ramps, cuttings). |
| `dead_end` | `barrier` | What closes a free end: `barrier` (concrete blocks + "road works") or `open` (a gate, yard, look-out). Country roads get a turning circle of 10 m inside their last 20 m; town streets with sidewalks only a barrier (avoid them: AI cars turn on the spot). |
| `gate` | none | Traffic gate id that can close it (`CityRoads.set_gate_closed`). |
| `furniture` | {} | Overrides of the style's `street` table for this road, e.g. `{"trees": 12.0, "parked": 0.0}`. |
| `no_mesh` | false | You build the surface **and its collision** yourself (bridges, tunnel); lanes and map stay. |

Streets meet by themselves: crossing or touching centre lines (an end may stop up to the other road's half width +
sidewalk + 2 m before it). Two ends at the same spot (district border) become one road. Junction pads, rounded corners,
crosswalks, stop lines, lights / signs, street-name blades and lane connectors follow. Keep at least 30 m between junctions.

### Block helpers
`fill_block(lay, prefix, rect, options)` rows of buildings facing the four streets: `depth, min_w, max_w, sides (["n","s","e","w"]), center`
(kind of the lot in the middle), `center_options`, `lot` (options for each building). `fill_grid(lay, xs, zs, options, skip)` fills all
blocks between the named streets, returns the block rects by `"i_j"`. `row(...)` one row, `along_path(...)` villas along a curved
road. All of them skip whatever `is_taken()` (lots, streets, paths, landmarks, frame strips): **add landmarks and special lots
first, fill afterwards.** `CityFrame.reserved_rects()` = strips nobody may build on (frame roads, ramps, tunnel cuts, rail, promenades).

## 3. Lots
Common keys: `id` (unique; also the seed of its random choices), `kind`, `rect` (world Rect2), `facing` (yaw), optional `position` + `size`
(front centre + (width, depth)) instead of a rect for turned lots, `clear: true` (no parked cars in front), `hole: true` / `holes: [Rect2 …]`
(no ground there: cellars, stairs down; world rects).

| kind | Result | Options |
|---|---|---|
| `building` | Ordinary building of the style | below |
| `grocery, club, tower, warehouse, lookout, garage` | South Quarter variants of a walk-up | as `building` |
| `landmark` (or key `landmark: "<id>"`) | Paved slab; `LandmarkManager` fills it | `ground` |
| `station` | The police station's slab | – |
| `court` | Basketball court with hoops and fence | – |
| `yard` | Paved yard | `clutter: true` (crates, barrels, dumpster along the edge) |
| `grass, gravel, dirt, concrete, sand, planks` | Plain ground | – |
| `park` | Lawn, crossing paths, fountain, benches, lanterns, trees | `density` 1, `tree` kind |
| `forest` | Trees on a grid of 7 m / √density | `density`, `tree` (default pine) |
| `plaza` | Stone paving, planters, benches, fountain | – |
| `parking` | Marked bays, parked cars | `density` (0–2, ×45 %) |
| `field_wheat, field_corn` | Fields | – |
| `containers` | Container stacks (solid) | `high` 3, `density` 0.85, `aisle` 7 |
| `tanks` | Storage tanks (solid) | `radius` 7, `height` 11, `key` colour |
| `reserved`, `tunnel` | Nothing built, nothing else put there | – |

Open kinds also take `ground` (other ground key), `lift` (height of the surface), `fence` (kind) + `fence_height`.
Building options: `type` (`walkup, office, tower, industrial, villa, house, barn, shed`), `style`, `facade` (key), `floors` or `floors_min` /
`floors_max`, `floor_h`, `ground_h`, `shop` (true / false / share), `awning, fire_escape, water_tank, cornice` (bool or share), `graffiti` (0–1),
`sign_key` + `sign_y, sign_size, sign_style` (a board on the front), `base_y`. On slopes the building stands level at its highest
corner on a stone plinth. Towers of 18 floors and more may step back. Shop signs of ordinary shops come from the shop list.

## 4. Styles (`world/generator/district_style.gd`)
`south_brick, market_old, industrial_metal, harbor_sheds, harbor_town, downtown_tower, downtown_office, hill_villa, farm`. Entry: `type, facades,
floors [min,max], floor_h, ground_h, shop, awning, fire_escape, water_tank, cornice, graffiti` and `street`: `lamp` (0 cobra, 1 lantern),
`lamp_step, trees, tree, meters, benches, mail, news, trash, hydrants` (metres between, 0 = none), `parked` (share of the parked lane), `steam`
(share of junctions), `power` (poles with wires). Add your own style there (one entry), e.g. `market_square`. Pick it per lot with `style`.

## 5. Landmarks
`LayoutKit.landmark(lay, "bank", "res://world/landmarks/downtown/bank.gd", Vector3(1610, 0, 820), PI, {"name_key": "..."} )`
- `position` = middle of the front edge, `yaw` = where the front looks; the building goes back from there (`Landmark` local frame).
- Options: `name_key` (shown on the map), `size`/`height` (only until the script exists), `slab: false`, `ground` (slab key, default concrete),
  `far_color`, `holes` (world Rect2 list).
- From the script the generator takes `get_size()`, `get_height()` and, when present, `static func get_far_boxes() -> Array[Dictionary]`
  (`{center: Vector3 local, size: Vector3, facade: key}`; else one box) and `static func get_ground_holes() -> Array[Rect2]` (local x/z
  rects without ground: cellars, stairs).
- Every spot of `get_spots()` is registered at world start as `loc_<landmark id>_<spot>` (position and yaw), loaded or not.
- A landmark agent who does not own the layout file: `data/districts/landmarks_<district_id>.gd` with `static func apply_lots(lay)` and
  `apply_locations(lay)`; call them with `LayoutKit.call_extra(lay, LayoutKit.landmark_list_path(lay), &"apply_lots")` (before filling blocks) and
  `&"apply_locations"` at the end (see `layout_south_quarter.gd`; **add the two calls to your layout** if you use such a list).
- `LandmarkManager` (other agent) builds / frees them. Without it there is a slab and, from afar, a box.

## 6. Keys
Ground: `asphalt asphalt_new asphalt_old cobble gravel dirt sidewalk curb ground concrete plaza grass dry_grass wheat corn sand planks rock ballast court_red court_green paint_white paint_yellow`.
Facades: `facade_` + `brick_red brick_brown brick_dark brick_orange stone_beige stone_grey stone_light concrete plaster_white plaster_cream plaster_blue metal_grey metal_blue metal_rust metal_green glass_blue glass_green glass_dark wood_red wood_brown wood_white`.
Flat parts (all in **one** material, no extra draw call): the `KIT` table in `world/generator/material_palette.gd` (steel_*, wood_*, container_*, roof_tiles_red, light_warm / white / orange / red, neon_*, window_dark, copper_green, …; add a line for a new colour).
Props (`PropCatalog`): `hydrant trash_can mailbox news_box meter bench planter bollard cone stop_sign bus_stop barrier dumpster power_pole flagpole crates pallets barrel tires table_umbrella picnic_table hay_bale no_parking road_work kiosk cable_drum sign_post clothes_line fountain_small gate_post tree_round tree_street tree_tall cypress pine bush hedge palm tree_bare`. New kind: one entry in `DEFS` + one branch in `_build()`.

## 7. Custom geometry
`lay.custom.append({"script": "res://world/generator/custom/harbor_piers.gd", "rect": Rect2(150, 300, 100, 900)})`, and in the script
`static func build_chunk(ctx: ChunkContext, layout: DistrictLayout) -> void` (called for every chunk that touches the rect). World coordinates; build a thing only in
the chunk where `ctx.owns(its centre)`, so nothing is built twice. Same input, same output (random: `ctx.rng`).
- `ctx.flat` (ground, no shadow), `ctx.solid` (buildings), `ctx.detail` (small parts, end at half the view distance): `WorldMeshBuilder` calls
  `add_box(key, Transform3D, size, tint)`, `add_cylinder(key, base, r_bottom, r_top, height, sides)`, `add_quad_auto(key, a, b, c, d, normal, tint)`.
  Boxes are stored as 14 bytes each and merged into one mesh per tile at load: prefer boxes to cylinders and quads.
- `ctx.col.add_box(center, size, yaw)`, `add_box_between(a, b)`, `add_pole(base, radius, height)`, `add_quad(a, b, c, d)`. **Nothing is solid without this.**
- `ctx.far_box(center, size, colour, yaw)` (alpha 1 = lit windows, 0.5 = glass, 0 = plain), `far_quad`, `far_rect`: what one sees from beyond the view distance.
- `ctx.add_lamp(pos, yaw, kind)`, `add_light(pos)` (a place for one of the few real lights), `add_prop`, `add_parked_car(pos, yaw, body, colour)`, `add_board`,
  `add_graffiti`, `add_steam`, `add_kit(func() -> Node3D: ..., xform)` (bakes any code-built node tree).
- Moving things, doors, interactables, water toys: not here; a `Landmark` or a runtime scene.
Water has no ground: `CityFrame.ground_holes()`; piers need their own `col`.

## 8. APIs
- **`GameWorld`**: `city: CityLayout`, `layout` (South Quarter, older users), `district`, `get_district_at(pos)`, `get_district_layout(index = -1)`, signals
  `district_changed(district)`, `rescued_from_water()`, `get_dry_place(at, for_car)`, `is_in_water(p)`, `frame: CityFrameRuntime`, `streamer`.
- **`CityLayout`** (`CityLayout.get_city()`): `get_layout(i)`, `layout_of_chunk(c)`, `district_at(p)`, `get_location(id)`, `get_location_ids()`, `get_lot(id)`, `get_network()`,
  `build_district(id, seed)`, `clear_cache()` (tests).
- **`ChunkStreamer`**: 3×3 + one ahead, `load_around_now(at)` (teleports), `load_all_now()`, `is_idle()`, signals `chunk_loaded / chunk_unloaded`. Missing files are tolerated.
- **`CityRoads`** (static; the traffic graph of the whole city): `find_route(from, to, heading, avoid_closed) -> PackedVector3Array` (a point about every 14 m on the
  right lanes), `find_lane_route(...)`, `lane_path(a, b)`, `nearest_lane(pos, heading) -> {lane, offset, point, direction, distance}`, `curb_lane`, `lanes_near(pos, r)`,
  `random_point_on_road(near, min, max, rng)`, `get_street_name_key_at(pos)`, `get_next_junction_name_keys(pos, dir)`, `next_junction`, `get_junction_position`,
  `get_speed_limit(pos)`, `get_surface(pos)`, `get_street_table()` + `get_lane_streets()` (for driver AIs with an own graph class), `route_length`, gates:
  `add_gate(id, centre, half)`, `set_gate_closed(id, closed)`, `is_gate_closed`, `get_gate_ids`; rail: `get_freight_track()` (polyline as built, y = top of rail),
  `get_rail_crossings() -> [{id, position, yaw, road_id, link, half}]` (**the rail agent puts `BarrierGate`s there and closes the gate**). First call builds the graph
  (some 100 ms): `warm_up()`.
- **`CityLaneGraph`** (`CityRoads.get_graph()`): `sample(lane, off)`, `nearest_offset`, `lanes_of_link`, arrays `lane_left / right / link / turn / rule / length / district`. No lane is dead.
- **`TrafficManager`**: group `traffic_managers`; `find_car(id)`, `find_car_of(node)`, `get_car_forward`, `change_lane`, `spawn_model(lane, off, model)`, `notify_air_horn(at)`; real vehicles
  must be in group `vehicles` (or `traffic_obstacle`, `traffic_hazards`) so that traffic brakes for them. What drives when: `data/traffic/traffic_mix.tres` (`TrafficMix`), people:
  `people_mix.tres` (`PeopleMix`), clothes per district `StreetLooks`, bus lines `BusLines` (1–3).
- **`HarborBridge`** (`frame.bridge`): opens every 4 game hours from 02:00; `request_open()`, `close_now()`, `force(up)`, `hold_open`, `is_open`, `is_passable()`,
  `seconds_to_next_opening()`, signals `opened`, `reopened_to_traffic`. Waits until the leaves are clear. `BarrierGate`: `set_closed(bool)`, `is_down()`, `arm_down`.
- **`CityFrameRuntime`**: `in_tunnel`, `radio_static`, signals `tunnel_changed`, `radio_static_changed` (the radio agent mutes speech), `sea_limit_reached`, `sea_push(p)`
  (add it to **every** boat's acceleration), `tunnel_depth(p)`, `harbor_factor(p)`.
- **`WaterSurface`**: `get_height(x, z, WaterSurface.now())`, `get_normal(x, z)`, `is_water(p)`. The same five waves as the shader; storm from TimeWeather.
- **`TimeWeather`**: `Weather {CLEAR, CLOUDY, RAIN, FOG, STORM}`, `get_weather()`, `set_weather(state, blend_s)`, `hold_weather` / `release_weather` (missions), `get_grip_factor(surface, puddle)`,
  `get_visibility_m(harbor)`, `get_pedestrian_factor()`, signal `weather_state_changed`. New state every 3 game hours by partA's table, fog only 04–10, storm ≤ 6 h, 90 s blends,
  roads dry in one game hour. `auto_weather` is on in GameWorld.
- **Map**: districts, water, streets, rail, lots and landmarks come from the layouts at start; nothing to register. A landmark's `name_key` becomes its label.

## 9. Measured (this machine, software GL; low preset, 17:00, with traffic and people)
| District | draw calls | k triangles | | |
|---|---|---|---|---|
| South Quarter | 283–318 | 214–237 | Harbour | 194–307 / 118–147 |
| Old Market | 158–325 | 144–168 | Hill | 188–270 / 131–163 |
| Industrial | 165–309 | 76–118 | Outskirts | 89–117 / 71–86 |
| Downtown | 196–345 | 147–193 | Minimap | 8–9 draw calls (was 15–125) |

Repo: 44 chunks = 15 MB (four chunks used to be 22 MB), far meshes 0.7 MB. Boxes and props are stored as numbers and merged into meshes at load; only roads, ground and facades are
meshes. Load: read 1–12 ms + cook 5–60 ms on a worker thread, then ≤ 2.5 ms per frame on the main thread. **Real frame rate on the target PC was not measured** (no GPU here).

Verified: 523 unit tests pass; `city_ground` 69,825 points, 0 bad; `city_drive` 11 of 11 legs, dry and with rain + traffic; content check 0 findings.

## 10. Traps
- Headless runs load chunks on the main thread: the dummy renderer's mesh storage is not thread-safe. Never create meshes on a worker when `DisplayServer.get_name() == "headless"`.
  Use `ResourceLoader.load_threaded_request`; `ResourceLoader.load` with `CACHE_MODE_IGNORE` inside a `WorkerThreadPool` task returns null the second time.
- Terrain chunks: ground dips 0.45 m under roads, so roads carry their own collision (automatic). Sloped = any chunk where `CityPlan.ground_height` ≠ 0.
- A script started with `-s` cannot name autoloads or classes that use them: start a second script (see `tests/play/city_drive.gd`).
- After changing the generator or a layout, tests that read saved chunks fail until you rebuild.

## 11. The frame as built (differences to partA / CityPlan)
- River tunnel: 386 m covered, 511 m with ramps (partA: 450 m). Road under the rail line at Water Junction.
- A fourth river crossing: the ring road's east side (x 2970) crosses the river, so it has a plain concrete bridge.
- The airport road ends at the ring road (x 2970, z 1722) and closes a loop with Highway 9. Highway 9's west end is a closed road.
- Map limits: sea current + message in the west and at the river's end, wooded hills with barriers elsewhere; no invisible walls round the South Quarter any more.
- Not built here, by the brief: trains and barriers on the rails, metro stations, LandmarkManager, piers, boats.

## 12. Changed outside `world/`
`autoload/time_weather.gd` (states, grip, visibility), `core/constants.gd` (`WETNESS_DRY_SECONDS` 120), `actors/civilians/pedestrian_crowd.gd`, `actors/kids/basketball_court.gd`, `gang_lookout.gd` (look pools),
`ui/map/*`, `ui/tablet/tablet.gd`, `missions/dispatch/test/dispatch_demo.gd`, `localization/parts/city.csv`, tests: `test_city_*` (new), `test_district_*`, `test_gameworld_*`, `test_tablet_*`.

## 13. Merge notes for the lead (seen read-only in the other worktrees)
- **cars**: it has its own class `RoadNetwork` (mine is `CityRoadNet`, no clash) and rewrote `world/traffic/traffic_manager.gd` + `life_tuning.gd`: a real conflict. Take mine and port `spawn_car(…, type)`, `set_criminal(car, value, kind)`,
  `take_over / let_go / keep`, meeting real vehicles. Its graph: `RoadNetwork.from_graph(CityRoads.get_graph(), CityRoads.get_street_table(), [], CityRoads.get_lane_streets())`; grip: `VehicleSurface.set_provider(CityRoads.get_surface)`.
- **landmarks**: merges with my `district_generator.gd`, `layouts/`, `roads/` kept; then `tools/build_city.sh south_quarter`.
- **station** has `PeopleLooks` (mine `StreetLooks`); small hunks in tablet, map, `district_life.gd`. **officers**: `traffic_manager.gd` (31 lines), `traffic_light.gd`. **stage**: `game_world.gd`, map files. **combat**: `pedestrian_crowd.gd`. **marine** uses CityRoads gates.
  All of them edit `data/world/game_world_extensions.tres`.
- **dispatch** still reads `world.layout` (South Quarter only): no calls in other districts until it follows `district_changed` / `get_district_layout()`.
- `docs/build/BRIEF.md` is ignored by git (`.gitignore` has `build/`; `/build/` would keep it).
