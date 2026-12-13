# Hand-off: WORLD (stage 0)

Agent: WORLD. Godot 4.7.2, Compatibility renderer only. Everything is procedural (no imported models,
no downloaded textures). All texts on signs come from `tr()` keys; no Hebrew in `.gd` / `.tscn` /
`.gdshader`. Pedestrians are stylized adult men only; no brands anywhere.

## What was built

1. **Reusable procedural kit** (`world/generator`, `world/roads`, `world/props`, `world/landmarks`,
   `world/traffic`, `actors/civilians`, `shaders/world_*`), typed GDScript with `class_name`s:
   - `WorldMeshBuilder` - merges boxes, quads, cylinders, spheres and free hexahedra into one
     `ArrayMesh` with one surface per material key (this is what keeps draw calls low).
   - `WorldMaterials` - cached materials by key (facades, trims, roof, metal, glass, lit shop
     windows, awnings, asphalt, sidewalk, curb, paint, lamp glow, signal lamps, car paints, light bar).
     Procedural noise textures (`NoiseTexture2D`) for road variation and puddles.
   - `BuildingKit` - American brick / stone walk-ups, 2-6 floors: window grid in the facade shader
     (windows lit at night by `night_factor`, warm and cool rooms, blinds), cornice, parapet with
     coping, water tank on some roofs, fire escapes (platforms, rails, zig-zag stairs, drop ladder),
     shop fronts (pilasters, bulkhead, lit display window with shelves or a closed shutter, door,
     sign board with Hebrew text, striped awning) or a residential ground floor with stoop.
   - `StreetKit` - roads in 40 m chunks: asphalt, double yellow centre line, dashed lines, curbs,
     slab sidewalks; 4-way intersection with zebra crosswalks and stop lines; ground plane.
   - `PropKit` - cobra-head street lamps, hydrants, trash cans, mailboxes, news boxes, parking meters,
     all as `MultiMeshInstance3D` (one draw call per prop type); green street-name signs (two blades).
   - `LampLightPool` - only 6-7 real `OmniLight3D` (no shadows) move to the lamps nearest the camera
     (weighted to what is in front of it); the next 12 lamps are drawn as fake light pools and wet
     reflection streaks inside the road shader (`fake_lamps[12]` uniform). Stays under the 8 point
     light limit near the camera (CLAUDE.md section 9).
   - `TrafficLight` - two corner masts, sagging span wire, four hanging heads with visors; cycle
     green 9 s / yellow 2.5 s / all-red 1.5 s per axis; `get_state(axis)`, `is_go(axis)`,
     `can_cross(street_axis)` for pedestrians; signal `phase_changed`.
   - `TrafficManager` + `CarKit` - kinematic cars on `Curve3D` lanes, keep a gap, brake to the stop
     line on red / yellow (commit rule on late yellow), wrap at the lane end, switch brake lights
     (`set_brake_lights`) while slowing. The stage-0 street uses the VEHICLE agent's
     `res://vehicles/traffic_car.tscn` (`TrafficCar`, front +Z, sedans in CarKit paint colours and
     cabs) through `add_car_node()`; when that scene is missing it falls back to the CarKit box
     sedans / cabs (`add_car()`). CarKit also has the black-and-white patrol mesh with
     `add_patrol_lightbar()` (used by the preview). No drivers modelled.
   - `PedestrianKit` + `PedestrianCrowd` - stylized men (skin tones, jackets, long coats, trousers,
     hats: flat cap / fedora / ball cap / beanie / none, some beards), walk the sidewalks with swinging
     arms and legs, wait at the corner and cross on the walk phase.
   - `WorldCollision` - one `StaticBody3D` on `PHYSICS_LAYER_WORLD` (mask 0) built from boxes and
     cylinders only: ground box (top at y = 0), raised sidewalks and intersection corners
     (`StreetKit.add_street_collision` / `add_intersection_collision` / `add_ground_collision`),
     one box per building, lamp posts and the camera pole. The player car drives on it.
   - `WorldSignFactory` + `WorldEmblemDrawing` - text and emblem textures through a one-shot
     `SubViewport` with the `UIManager` fonts, RTL text, shown on unshaded glowing quads.
   - `WorldEnvironmentRig` - `WorldEnvironment` (procedural sky, Filmic, fog, glow) + sun / moon
     `DirectionalLight3D` + rain `CPUParticles3D` box that follows the camera; reads `TimeWeather`
     (`night_factor`, `rain_intensity`, `fog_amount`, sun elevation) every 0.2 s; shadow distance and
     rain density come from `Constants.get_quality_preset(GameState.quality_level)`.
   - `PoliceStationBuilder` - the old red-brick station: 3 floors, stone base, quoins, belt course,
     lintels with keystones, cornice with brackets, parapet, arched recessed entrance with voussoirs,
     double door, lit fanlight, steps, two green globe lamps, name sign (`WORLD_SIGN_POLICE_STATION`),
     emblem plaque (silver shield with a police cap and star, crossed pistol and rifle), radio mast.
   - `ElevatedTrainBuilder` - elevated line on green steel (I-beam columns, knee braces, girders,
     stiffeners, deck, ties, two tracks) with an optional 3-car red train with lit windows.
   - Shaders: `world_facade` (bricks / stone with anti-aliased mortar, window grid, wetness),
     `world_road` (asphalt / concrete / paint, puddles from the global `wetness`, sky sheen, fake lamp
     pools + reflections), `world_glow` (emissive signs / lamps / shop windows / blinking light bar),
     `world_awning` (stripes). No decals, no SSR / SSAO / volumetric fog.

2. **`res://world/test/stage0_street.tscn`** (`Stage0Street`, CLAUDE.md section 8.1): about 300 m of
   Street 4 (`SIGN_STREET_4`) along X crossing Liberty Avenue (`WORLD_SIGN_LIBERTY_AVE`) along Z,
   intersection with the hanging light, 20 buildings (corner buildings deeper and taller), the grocery
   sign `SIGN_SHAUL_GROCERY`, MultiMesh lamps every 30 m on both streets, small props on the
   `small_details` render layer, 10 traffic cars (3 cabs), 15 pedestrians, occluders in the buildings,
   security camera pole at the south-east corner, collision (ground, sidewalks, buildings, posts),
   environment rig following `TimeWeather`.
   Runs alone with a free-fly debug camera (`FreeFlyCamera`: W A S D, Q / E down / up, Shift fast,
   hold right mouse to look; physical keys, debug only, no input actions added). The debug camera is
   created only when the street is the current scene, so `stage0_main` (which instances it) gets none.

3. **`res://world/test/station_corner_preview.tscn`** (`StationCornerPreview`): the corner of Street 4
   and Liberty Avenue at night after rain: the station, 11 neighbouring buildings with fire escapes,
   shops and water tanks, the elevated line with a train on the next avenue, lamps, wet street, a
   parked patrol car with a red / blue blinking light bar (2 small blinking omni lights), 5 parked
   cars, no people. Clock paused at night, wetness 1.0.

## File list (all new)

```
shaders/world_facade.gdshader  shaders/world_road.gdshader  shaders/world_glow.gdshader
shaders/world_awning.gdshader  (+ .uid)
world/generator/world_mesh_builder.gd   world/generator/world_materials.gd
world/generator/building_kit.gd         world/generator/world_sign_factory.gd
world/generator/world_emblem_drawing.gd world/generator/world_environment_rig.gd
world/generator/world_collision.gd
world/roads/street_kit.gd
world/props/prop_kit.gd  world/props/lamp_light_pool.gd  world/props/blinking_light.gd
world/landmarks/police_station.gd  world/landmarks/elevated_train.gd
world/traffic/traffic_light.gd  world/traffic/traffic_manager.gd  world/traffic/car_kit.gd
actors/civilians/pedestrian_kit.gd  actors/civilians/pedestrian_crowd.gd
world/test/stage0_street.tscn + .gd   world/test/station_corner_preview.tscn + .gd
world/test/free_fly_camera.gd   world/test/world_capture.gd (debug capture tool)
localization/parts/world.csv
docs/screenshots/world_corner_1.png ... world_corner_4.png
docs/screenshots/world_street_day.png  docs/screenshots/world_street_night_rain.png
docs/screenshots/world_stage0_drive.png (integration: stage0_main + police car on this street)
```
(`.uid` files next to every script / shader.) Nothing outside these paths was changed.
`world/test/stage0_main.*` (TOOLS agent) was not touched.

## How to run / see it

```
godot --path . res://world/test/stage0_street.tscn            # free-fly camera
godot --path . res://world/test/station_corner_preview.tscn   # night corner preview
# screenshots + render numbers (xvfb):
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy \
  --resolution 1280x720 -s res://world/test/world_capture.gd -- \
  --scene=res://world/test/station_corner_preview.tscn --shot=all --out=/tmp/world/world.png [--shadows=0]
# a shot may set its own cull_mask and far (the security_camera shot uses the camera screen values)
```

## Stage-0 street API (`Stage0Street`, all used by `stage0_main` with `has_method` guards)

| Method | Notes |
|---|---|
| `set_night(bool)`, `set_rain(bool)`, `set_fog(bool)` | forward to `TimeWeather` (rain wets the road slowly through its `wetness`). |
| `set_shadows(bool)` | sun / moon shadows on the rig's `DirectionalLight3D`. |
| `set_occlusion(bool)` | `viewport.use_occlusion_culling` + shows / hides the building occluders. |
| `get_spawn_transform() -> Transform3D` | parking lane of Street 4, west of the junction, `(-45, 0.6, 4.7)`. **basis.z points along the driving direction (+X)**, as the TOOLS hand-off asks (car +Z down the street). `get_spawn_driving_direction()` returns `Vector3.RIGHT`. |
| `get_camera_path() -> Curve3D` | 13-point loop over the street and junction, baked at 0.5 m; `get_camera_path_duration()` = 60 s. |
| `get_security_camera_transform() -> Transform3D` | Camera3D convention (-Z looks at the junction), 7 m up on the pole at the south-east corner. |
| `get_intersection_position() -> Vector3` | junction centre (origin). |
| `get_capture_shots()` | shots used by `world_capture.gd` (`street_day`, `street_night_rain`, `security_camera`). |

Render layers: buildings, roads, lamps, cars, people are on `RENDER_LAYER_WORLD` (default layer 1);
small props (hydrants, cans, mailboxes, meters, news boxes) are on `RENDER_LAYER_SMALL_DETAILS` with
`visibility_range_end` = `QUALITY_SMALL_DETAIL_DISTANCE_M`, so the security camera screen hides them.

## Verified (in `/tmp/world/proj`, commands and results)

- `godot --headless --path . --import` - no errors, no warnings.
- `godot --headless --path . --quit-after 60 res://world/test/stage0_street.tscn` - clean.
- `godot --headless --path . --quit-after 60 res://world/test/station_corner_preview.tscn` - clean.
- `godot --headless --path . -s res://tests/run_tests.gd` - `36 passed, 0 failed`.
- `python3 tools/content_check.py` - OK; `--strict world actors shaders localization/parts/world.csv` - 0 findings.
- Extra strict pass (a throw-away copy with the unsafe-cast / unsafe-call / shadowing / integer
  division warnings set to error): both world scenes load with no warning. (In that copy the
  foundation autoloads fail only on `return_value_discarded`, which the project does not enable -
  FYI, nothing to do.)
- Integration with the TOOLS free-drive scene and the VEHICLE police car, in a fresh copy of the
  current repo (00:16 UTC): `godot --headless --path . --quit-after 200 res://world/test/stage0_main.tscn -- --camera-screen --panel`
  clean; rendered under xvfb with `--write-movie` (`docs/screenshots/world_stage0_drive.png`): the
  real `police_car.tscn` stands in the parking lane of Street 4 facing east at 0 km/h (before the
  collision was added it fell through the street), traffic is `TrafficCar`, pedestrians walk, the
  security camera screen shows the junction. In that picture the HUD and the shop sign show key
  names only because the part CSVs are not merged into `strings.csv` yet (see "Lead: please merge").
- Final check in a fresh copy of the whole repo at 00:20 UTC (all agents' files so far): `--import`
  clean; no duplicate `class_name` in the repo; `stage0_street`, `station_corner_preview` and
  `stage0_main` run headless with no error; `tests/run_tests.gd`: 182 passed, 2 failed - both in
  `test_tools` ("numbers in the report", "voice button text is Hebrew"), caused by the TOOLS strings
  not being merged yet, not by WORLD files.
- Traffic probe: all 10 cars are `TrafficCar` instances, model front along the lane direction
  (dot = 1.00), moving and braking.
- Screenshots looked at and tuned (sign text right-to-left and readable, emblem, lit windows, wet
  reflections, lamp pools, traffic stopping at red, pedestrians waiting and crossing).

## Numbers (xvfb + Mesa llvmpipe, 1280x720, `RenderingServer.get_rendering_info`, one frame)

| Scene / shot | Draw calls | Primitives | Objects | Video mem |
|---|---|---|---|---|
| preview `corner_1` (street level, night, wet) | 350 | 63 460 | 350 | 64 MB |
| preview `corner_2` (entrance close-up) | 267 | 64 414 | 267 | 64 MB |
| preview `corner_3` (high view of the corner) | 386 | 69 014 | 386 | 64 MB |
| preview `corner_4` (towards the elevated line) | 324 | 57 400 | 324 | 64 MB |
| stage 0 `street_day` | 440 | 57 806 | 440 | 68 MB |
| stage 0 `street_night_rain` | 446 | 64 314 | 446 | 68 MB |

Same shots with `--shadows=0` (no sun / moon shadow pass):

| Shot | Draw calls | Primitives |
|---|---|---|
| preview `corner_1` | 219 | 31 960 |
| preview `corner_2` | 115 | 21 154 |
| preview `corner_3` | 230 | 33 788 |
| preview `corner_4` | 191 | 31 190 |
| stage 0 `street_day` | 317 | 36 968 |
| stage 0 `street_night_rain` | 295 | 38 020 |

Security camera view (stage 0 shot `security_camera`: the pose of `get_security_camera_transform()`,
cull mask `SECURITY_CAMERA_CULL_MASK`, far `CAMERA_FAR_M` = 180 m, measured on the main viewport):
**323-329 draw calls / 43 k primitives with the sun shadow pass, 206 / 22 k without**. CLAUDE.md
section 9 asks for at most 150 draw calls per camera render ("to check"), so the camera render is
over that today. Ways to get under it (not done): no sun shadow pass in the camera render (the TOOLS
hand-off notes Godot 4.7 has no per-viewport switch for the directional shadow; a camera-only
`Environment` / light setup or a shorter camera `far` helps), fewer surfaces per building (one atlas
material per building), pedestrians as one mesh each at camera distance.

All budgets of section 9 for the player view are met even at Low (500 draw calls, 250 k triangles).

The first table includes the sun / moon shadow pass (2 splits); the shadow pass costs roughly 100-150 draw calls. Static memory about 87 MB. FPS on llvmpipe (CPU
rendering) was 10-14 and says nothing about a real GPU; the TOOLS benchmark should measure it on the
real target. Most draw calls are per-building surfaces (each building = 1 mesh with ~6-9 materials)
plus traffic cars and pedestrian limbs; see "Next steps" for how to cut them.

## Known problems / limits

- Sign textures are rendered once with `tr()` at build time; a language switch at runtime does not
  redraw them (Hebrew is the only language now).
- Fake lamp pools are drawn only on road / sidewalk / curb materials, not on facades or cars.
- Pedestrians do not avoid each other or cars (they only obey the walk phase); traffic cars do not
  change lanes and wrap around at the lane ends. Traffic cars and pedestrians have no collision yet
  (the player car passes through them); `Constants.TRAFFIC_PHYSICS_RADIUS_M` is meant for giving
  nearby traffic bodies later. Traffic does not react to the player car.
- The station corner preview has no collision (it is a look-only scene) and still uses the CarKit
  patrol car mesh, not `vehicles/police_car.tscn`.
- The stage-0 street depends softly on `res://vehicles/traffic_car.tscn` (methods `set_variant`,
  `set_paint_color`, `set_brake_lights`, front +Z); if that API changes, traffic falls back to the
  CarKit meshes only when the scene file is missing.
- Pedestrian limbs are separate `MeshInstance3D`s (5 per man) - fine for 15, not for crowds; a
  MultiMesh / skinned version will be needed for the full city.
- Rain particles are `CPUParticles3D` (Compatibility-safe); density follows the quality preset.
- No HLOD / chunk streaming yet: the stage-0 street is built whole in `_ready()`.
- Puddles are a world-space noise mask; they may show on a slope (no slopes exist yet).

## Lead: please merge

1. `localization/parts/world.csv` -> `localization/strings.csv` (15 keys: `WORLD_SIGN_LIBERTY_AVE`,
   `WORLD_SIGN_POLICE_STATION`, 13 `WORLD_SHOP_*`). Already used existing keys: `SIGN_STREET_4`,
   `SIGN_SHAUL_GROCERY`. Until this merge the shop signs, the avenue sign and the station sign show
   their key names.
2. No `project.godot` change, no new autoload, no input action, no bus. Uses the existing global
   shader uniforms `wetness` and `night_factor`, `Constants` (render layers, quality presets,
   `STAGE0_*` counts, `RAIN_BOX_SIZE_M`) and `GameState.quality_level`.
3. Optional: move the traffic light timings (`TrafficLight.GREEN_S`, `YELLOW_S`, `ALL_RED_S`) and the
   traffic gap / speed constants into `core/constants.gd` if gameplay wants to tune them.
4. `Constants.STAGE0_STREET_SCENE_PATH` already points at `res://world/test/stage0_street.tscn`.

## Next steps (suggested)

- Fewer surfaces per building: one atlas material for facade + trims + roof (the windows are already
  drawn by the facade shader, not geometry) would cut the 6-9 surfaces per building to 2-3.
- Merge buildings of one block into one mesh per material (HLOD for far blocks).
- Pedestrian MultiMesh with vertex animation for crowds.
