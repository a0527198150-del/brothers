# Hand-off: DISTRICT (South Quarter layout, chunk generator, HLOD, streaming)

> **Superseded by `docs/handoff/city.md`** (2026-12-30): layout format, generator, streaming and HLOD changed for the whole city.

Agent: DISTRICT, 2026-12-13. Godot 4.7.2, Compatibility. Worked in `/tmp/district/proj`, copied back only the
files below. Nothing committed. Spec: CLAUDE.md §7.2, §8.2 steps 5–6, partA "הרובע הדרומי", cameras.md.

## What was built

| Part | Files | What it does |
|---|---|---|
| Layout data | `data/districts/layout/district_layout.gd` (`DistrictLayout`, Resource), `south_quarter_layout.tres` | Streets, lots, landmarks, 6 camera points, mission locations of the South Quarter in **world coordinates** (x = east, z = south, north = −Z, ground y = 0). City grid: chunk (cx, cy) covers x ∈ [cx·500, cx·500+500), z ∈ [cy·500, …). The quarter = chunks (2,3) (3,3) (2,4) (3,4) = x 1000–2000, z 1500–2500 (a 7×6-chunk city, river north of z 1500). Helpers: `chunk_of`, `chunk_rect`, `chunk_origin`, `has_chunk`, `get_street/lot/location/camera`, `get_camera_transform(id)` (Camera3D convention), `get_camera_yaw_pitch(id)`, `street_rect`. |
| Layout builder | `world/generator/district_layout_south.gd` (`DistrictLayoutSouth.build(seed)`) | Streets 1–12 east-west, 82 m apart (Street 1 on the river bank z 1545, Street 12 z 2447 near the ring road); avenues north-south: Oaks x 1060, Cypress 1300, **Liberty 1560**, Cedars 1820. 864 lots (16–28 m wide, two rows per block, 4–6 floors). Landmarks: station lot (Street 4 × Liberty, NE corner, front on Street 4) + back yard, boys' club next to it, Shaul's grocery (Street 3, west of Liberty, front on Street 3, green awning, sign board), basketball court (Street 5, fenced, 2 hoops), 3 housing towers A/B/C (Street 6, 9 floors) + courtyard with a tree and benches, gang warehouse (Street 9) + back yard, the lookout building across Street 9 (5 floors, fire escape, roof = `loc_roof_st9`), abandoned garage (Street 11, under the elevated line, roll-up door), river-tunnel portal (Street 2, 200 m east of Liberty), elevated line over Cypress Avenue (whole length, 2 segments). |
| Generator | `world/generator/district_generator.gd` (`DistrictGenerator`), `world/generator/district_build.gd` (headless entry) | Builds each chunk with the existing kits (BuildingKit, StreetKit, PropKit, ElevatedTrainBuilder, WorldMeshBuilder, WorldCollision), then **merges** everything per 125 m tile (4×4 tiles per chunk) and per material into ≤ 3 meshes per tile: `flat` (roads, sidewalks, ground, yards – no shadow), `solid` (facades, roofs, glass, elevated steel), `detail` (trims, sills, metal, fire escapes, awnings, ties – ends at half the view distance). Surfaces are saved **without materials**, named by their `WorldMaterials` key; the chunk puts the shared cached materials back at runtime (so LampLightPool / weather uniforms reach them and nothing is duplicated). Lamps (every 30 m, both sides), hydrants and trash cans: their transforms are stored on the chunk (`lamp_transforms`, `hydrant_transforms`, `can_transforms`) because MultiMesh instance data cannot be baked headless (the dummy renderer keeps no buffers – found and fixed); the chunk builds the MultiMeshes when it enters the tree (lamps one MultiMesh per 125 m tile so their 200 m visibility range works per tile, no shadows; hydrants / cans on `RENDER_LAYER_SMALL_DETAILS` with the preset's small-detail range). Collision: ground box, sidewalks, corners, one box per building, lamp poles, tunnel walls. Camera poles at the 6 camera points. `plan_chunk(layout, coord)` = the deterministic building plan (same seed → same plan). |
| Chunk scenes | `world/chunks/chunk_2_3.tscn`, `chunk_3_3`, `chunk_2_4`, `chunk_3_4` + `world/chunks/meshes/*.res` (compressed binary meshes, 22 MB total), `world/chunks/district_chunk.gd` (`DistrictChunk`) | Root script: on enter-tree it restores materials, builds the prop MultiMeshes, builds the Hebrew street-name signs (two blades per intersection, one corner) and the grocery board through `WorldSignFactory` (text textures cannot be baked headless), applies the view distance from the quality preset, and **registers its camera points** (`CameraSystem.set_point_transform`) and its district mission locations (`MissionManager.register_location_position`); on exit it clears them. `register_with_systems = false` for previews. `StationLot` node (+ `StationAnchor` marker, meta `lot_size` 44×36 m, front facing +Z onto Street 4) in chunk (3,3) for the station agent; the lot itself is only a paved slab. |
| HLOD | `world/hlod/hlod_x_y_t<i>.res` (16 per chunk) | One box per building at its roof height (colour of its facade), ground and street quads, vertex colours only. |
| Streaming | `world/streaming/chunk_streamer.gd` (`ChunkStreamer`) | Follows `target` (any Node3D). Every 0.25 s: 3×3 chunks around the target + one chunk two steps ahead in the direction of travel (velocity measured from the target, above 2 m/s) → `ResourceLoader.load_threaded_request` (no sub-threads – sub-thread loading leaked 128 objects at exit); polls the status, adds at most one finished chunk per frame; frees chunks farther than `keep_radius` = 2 (hysteresis). HLOD tiles of every chunk are always there on `RENDER_LAYER_HLOD` (security cameras never draw it); while a chunk is loaded its HLOD tiles get `visibility_range_begin` = view distance (the chunk's tiles end there), otherwise 0. Night lights: the streamer owns one `LampLightPool` fed with the lamp heads of the loaded chunks (`get_lamp_light_positions()`), refreshed on every load / unload; `lamp_lights` = −1 → `WorldEnvironmentRig.get_pool_light_count()` (6 at REGULAR). API: `wanted_coords()` (static), `wanted_for()`, `update_now()`, `load_all_now()`, `get_loaded_coords()`, `set_velocity()`, `get_lamp_light_positions()`, signals `chunk_loaded(coord)`, `chunk_unloaded(coord)`, `use_threads`. |
| Test scene | `world/streaming/test/stream_test.tscn` + `.gd` | Environment rig + a camera flying north-west → south-east over the quarter at 32 m, streamer following it, prints loads / unloads. User args: `--load_all=1` (load everything at once, camera stays), `--view=<m>` (override the view distance, used only for the overview picture). Capture shots `district_overview`, `district_overview_night` (`get_capture_shots`). |
| Strings | `localization/parts/district.csv` | 17 keys: `DISTRICT_STREET_1..12` ("רחוב N"), `DISTRICT_AVE_OAKS/CYPRESS/LIBERTY/CEDARS` ("שדרת האלונים / הברושים / החירות / הארזים"), `DISTRICT_SIGN_GROCERY` ("המכולת של שאול"). |
| Tests | `tests/unit/test_district_layout.gd` (7), `test_district_generator.gd` (4), `test_district_streamer.gd` (3) | See "Verified". |

## Camera points (real poses; position → target, fov 62°)

| id | position (x, y, z) | looks at | chunk |
|---|---|---|---|
| `south_station_entrance` | 1584, 6.5, 1800 | station door 1599, 1.5, 1781 | (3,3) |
| `south_grocery_corner` | 1518, 6.0, 1700 | grocery front 1532, 1.2, 1720 | (3,3) |
| `south_basketball_court` | 1420, 6.0, 1864 | court 1420, 0.5, 1899 | (2,3) |
| `south_street_9` | 1490, 6.0, 2192 | warehouse front 1455, 1.5, 2213 | (2,4) |
| `south_rail_bridge` | 1316, 5.5, 2046 | under the line 1300, 1.0, 2021 | (2,4) |
| `south_tunnel_entrance` | 1790, 6.0, 1636 | tunnel portal 1760, 1.0, 1615 | (3,3) |

They are registered at runtime by the chunk that holds them. To also put them into the catalog
(`data/cameras/camera_points.tres`, cameras agent): `layout.get_camera_transform(id)` / `get_camera_yaw_pitch(id)`
give the pose (yaw 0 = looking −Z).

## Mission locations (world positions, registered by the chunks)

`loc_station_door` (1599, 0, 1781.5), `loc_station_garage` (1610, 0, 1732), `loc_grocery` (1532, 0, 1718.5),
`loc_grocery_inside` (1532, 0, 1726), `loc_noam_home` (tower B, 1407, 0, 1966.5), `loc_warehouse_st9_back` (1455, 0, 2256),
`loc_fire_escape_st9` (1446, 0, 2191.5), `loc_roof_st9` (1451, 17.1, 2182; the roof height of that building varies
±1 m with the seed – missions compare on the ground plane), `loc_garage_st11` (1325, 0, 2376.5),
`loc_garage_st11_inside` (1325, 0, 2388), plus `loc_court`, `loc_club`, `loc_tunnel_entrance`.
Inside the station (`provided_by = "station"`, NOT registered by the chunk – the station scene should register the
exact spots): `loc_station_staff_room`, `loc_station_cells`, `loc_station_basement`, `loc_monitor_corner` (fallback
positions inside the lot are in the layout). All 14 ids used by `data/missions/*.tres` exist (unit-tested).

## How to run / see it

```
godot --headless --path . -s res://world/generator/district_build.gd     # regenerate (≈ 6 s): layout .tres, 4 chunks, meshes, HLOD
godot --path . res://world/streaming/test/stream_test.tscn               # fly-over with streaming
godot --headless --path . -s res://tests/run_tests.gd -- district        # the district tests
# pictures (xvfb, merged strings needed for the signs):
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy --resolution 1280x720 \
  -s res://world/test/world_capture.gd -- --scene=res://world/streaming/test/stream_test.tscn --cam_name=district_street \
  --cam_from=1584,1.85,1700.5 --cam_to=1520,4.5,1716 --cam_fov=62 --out=/tmp/x/district_street.png --quality=low --load_all=1 --frames=40
  ... --shot=district_overview --load_all=1 --view=4000 --quality=low      # the overview
```
In the game: add a `ChunkStreamer`, set `target` to the player / car (the station lot is at about (1599, 0, 1790)).

## Verified (in `/tmp/district/proj`, with all `localization/parts/*.csv` merged)

- `--import`: no errors, no warnings. Generator: 4 chunks, 48 tile meshes each, 6.2 s.
- `godot --headless --path . --quit-after 400 res://world/streaming/test/stream_test.tscn`: loads (2,3) (3,3) (2,4) (3,4),
  no errors, no warnings (also with `--load_all=1`).
- District tests: **23 passed, 0 failed** (14 district + 9 others matching "district"): layout = builder output; streets
  1–12 + 4 avenues with translated names; **no overlapping lots** (864); lots off the streets and inside the quarter;
  landmarks present, station on Street 4 × Liberty; **every mission location id in `data/missions/*.tres` exists**;
  **6 camera points**, each inside a chunk, looking at its target, and every CameraSystem catalog point of district 0
  has a pose; layout and plan **deterministic** (same seed same, other seed different); built chunk twice → same tiles
  and vertex count, StationLot present; generated files exist; `wanted_coords` 3×3 / +1 ahead (E and SW); streamer in
  sync mode loads 4 near (2,3), nothing far away, HLOD of every chunk, HLOD far-only while loaded, all unloaded when
  the target leaves, HLOD back; the light pool gets one real, distinct lamp position per saved lamp; threaded
  requests finish.
- Final check in a fresh copy of the whole repo after the copy-back (01:24 UTC, all agents' files, parts merged):
  `--import` clean; `stream_test.tscn` headless clean; full suite **276 passed, 0 failed**; content check 0 / 0.
- `python3 tools/content_check.py`: 0 findings; `--strict` on all district files: 0 findings, 0 warnings.

## Numbers (xvfb + llvmpipe, 1280×720, low preset = 60 % 3D scale, sun shadows on, all 4 chunks loaded, one frame)

| Shot | Draw calls | Primitives | Notes |
|---|---|---|---|
| `district_street.png` (eye level 1.85 m, Street 3 at the grocery, looking west, day) | **316** | 106 186 | |
| `district_street_night.png` (same, night, wet street, lamps + pool lights) | **353** | 124 740 | |
| `district_liberty.png` (eye level, Liberty Avenue looking north from Street 5 – the longest view) | **307** | 201 376 | busiest view found |
| before the `detail` split / per-tile lamps (street, Liberty) | 374 / 377 | 230 566 / 363 066 | Liberty was over the 250 k low budget |
| `district_overview.png` (900 m up, view distance forced to 4 000 m, fog off) | 1 733 | 1.34 M | NOT a game view: in the game everything past 300 m (low) is HLOD |

Both eye-level views are within the §9 low budget (≤ 500 draw calls, ≤ 250 k triangles). Video memory 195–205 MB with
all four chunks loaded; static memory 104 MB.

## Placeholders / known problems

- **Liberty Avenue has the same width as the other streets** (14 m road + 4 m sidewalks). partA wants 3 lanes each way
  with a tree median; `StreetKit.build_intersection` uses one width for both directions, so a wider avenue needs a
  mixed-width intersection piece (not done).
- Station: only the lot (paved slab) + `StationLot` / `StationAnchor`; the station agent places the building there.
  Station interior locations are fallbacks only.
- No gas station (Street 10 × Liberty), bowling hall (Street 7), house on Street 11 as special buildings yet – they
  are ordinary lots. No ring road / river bank geometry; the quarter's edges are plain ground.
- Night lights work through the streamer's `LampLightPool`; a scene that instances chunks without a
  `ChunkStreamer` gets glowing lamp heads but no real lights.
- No camera bubbles were generated (`world/cameras/<id>_bubble.tscn`); `CameraBubble` uses its placeholder when a
  point's chunk is not loaded.
- Signs are built at runtime (SubViewport text textures): ~12–16 posts per chunk, a small cost when a chunk loads.
- Building boxes cross chunk borders when a lot straddles one (belongs to the chunk of its centre) – fine for
  rendering; collision follows the same rule.
- Generated data size: 22 MB of compressed meshes (`world/chunks/meshes/`). They can be regenerated at any time
  (≈ 6 s); the lead may prefer to generate them in the export step instead of committing them.
- Traffic / pedestrians / kids are not part of the chunks (other agents); `TrafficManager` lanes would follow the
  street centre lines in the layout.

## Lead: please merge

1. `localization/parts/district.csv` → `strings.csv` (`python3 tools/merge_strings.py`). Without it the street signs
   show key names.
2. No `project.godot` change, no new autoload, no input action. Uses `Constants` render layers / quality presets,
   `WorldMaterials`, the kits, `CameraSystem.set_point_transform / clear_point_transform`,
   `MissionManager.register_location_position / unregister_location` (looked up by node path, so `-s` scripts work).
3. Optional constants for `core/constants.gd` if gameplay wants them central: chunk size 500, keep radius 2, update
   interval 0.25 s, detail ratio 0.5 (now in the scripts as named constants).
