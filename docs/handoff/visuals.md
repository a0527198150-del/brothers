# Hand-off: VISUALS (people, cars, buildings, street dressing)

Agent area `visuals`, sessions 2 (13.12 night) and 3 (13.12 morning). Goal: the game must look like a real
game, not a cheap app, with everything built in code (no downloadable models on this machine). Default
graphics level "רגילה" (Compatibility); every change also works under Forward+ (plain StandardMaterial3D /
the existing world shaders, no Compatibility-only tricks).

## What changed

| Part | What it looks like now | Files |
|---|---|---|
| People | Smooth lofted torso and capsule limbs (no boxes), shaped head with jaw, eyes, brows, nose, lips, ears, hair shells with a hairline, hands with fingers and thumb, shoes with soles, seams at collar / cuffs / belt / hems, a little baked ambient occlusion. Police uniform carries the emblem: shoulder patches, chest badge and cap badge drawn in code into a small atlas (silver badge, police cap on top, crossed pistol and rifle in their own colours, text band). Men and boys only, same looks as before (HumanLook unchanged). | `actors/common/human_mesh_builder.gd` (rewritten, same public API), `actors/common/human_emblem_atlas.gd` (new) |
| Traffic cars | Rounded body panels (outline smoothed and extruded with rounded edges), four body shapes: sedan, hatchback, van, pickup (a plain sedan picks one from its node name, so streets get a mix with no change in the traffic code), taxi with roof sign, alloy wheels with tires, glass, emissive lamps, plates; no brand badges. Mesh LODs, `lod_bias` 0.5. | `vehicles/car_shape_builder.gd` (new), `vehicles/traffic_car.gd` |
| Police car | Same rounded body: black hood / fenders / trunk, white doors and roof, tinted glass, push bar, light bar (red driver side, blue passenger side), the silver police emblem on both front doors and on the trunk, steel wheels with chrome hubcaps. | `vehicles/police_car_builder.gd` |
| Buildings | Window air conditioners, small balconies, downpipes with hoppers (deterministic per building). Facade shader: recessed windows (lintel and reveal shading), curtains / blinds / sheers per window, sky reflection at grazing angles, patchy dirt and hairline cracks, cheap "street canyon" shading of the lower floors. Shop windows: shelves with goods, mullions, warmer top, sky reflection. Roll-up shutters with ribs. | `world/generator/building_kit.gd`, `world/generator/world_materials.gd`, `shaders/world_facade.gdshader`, `shaders/world_glow.gdshader` |
| Street | Asphalt: manhole covers, patched repairs, hairline cracks; sidewalks: some cracked / stained slabs. All in the shader (no extra draw calls). | `shaders/world_road.gdshader`, `world/generator/world_materials.gd` |
| South Quarter chunks | Regenerated with the new building kit: **only `world/chunks/meshes/*.res` changed (64 of 192 files, the `*_detail.res` tiles)**. The four `chunk_*.tscn` files are byte-identical to the repo (same node names, node structure, collision shapes and transforms, ext_resource ids). | `world/chunks/meshes/` |
| Dev tool | Close-up gallery of people and cars. | `actors/common/test/human_gallery.gd` |

Chunk size: `world/chunks/meshes/*.res` 22,382,473 → 24,216,888 bytes (+1.8 MB, +8 %); `world/chunks/` total
23 MB → 25 MB. Regenerating with `godot --headless --path . -s res://world/generator/district_build.gd`
(≈ 6 s) reproduces the same mesh files byte for byte (checked); it rewrites the `.tscn` files with new
`unique_id` values only, so there is no need to run it again.

## Draw calls before / after (low preset, "רגילה" = Compatibility, 1280×720)

Before = the repo without these changes, after = the same repo with them; same cameras, same frames
(Mesa llvmpipe here, so fps is not meaningful; draw calls and primitives are). Primitives include the shadow pass.

| View (ordinary eye-level / game cameras) | Draw calls before | after | Primitives before | after |
|---|---|---|---|---|
| South Quarter street by day (`stream_test`, chunks) | 318 | 318 | 115,798 | 106,358 |
| South Quarter, night and rain | 356 | 356 | 138,204 | 126,672 |
| Liberty Avenue | 276 | 276 | 205,048 | 190,476 |
| Shop front (Shaul's grocery) | 384 | 384 | 220,702 | 202,366 |
| Street with traffic and pedestrians (`life_test` "street", frames 100–180) | 427–450 | 422–451 | 123K–129K | 120K–149K |
| Slice on foot (`slice_main --shot=onfoot`) | 321–328 | 322–328 | 90K–95K | 109K–113K |
| Slice driving, chase camera, settled (frames 50–60) | 330–381 | 331–382 | 88K–90K | 82K–86K |
| Probe: 16 traffic cars | 240 | 240 | 32,320 | 98,546 |
| Probe: 25 pedestrians from 4 m to 100 m | 67 | 67 | 229,372 | 119,694 |

- Draw calls do not change: a person is still 1 skinned mesh with 2 surfaces (matte + detail), a traffic car
  still ≤ 6 surfaces, the police car still 21 surfaces in 5 meshes, chunks still ≤ 3 meshes per tile.
- Triangles (LOD 0): officer 3,880 → 8,320, civilian average 3,476 → 7,293; traffic car 808 → 3,472–3,784;
  police car 2,016 → 7,246 (body 2,894 + 4 wheels × 1,088). Mesh LODs (people and cars) make far ones cheap:
  the 25-person crowd costs about half of what it did. Everything stays under the low budget of 250K
  primitives per frame.
- Pre-existing, not from this work: in the slice's stage-0 street, the driving shot shows 483–540 draw calls
  for a few frames while the shot is being staged (frames 10–40), before **and** after these changes (+1 after,
  a shadow-split difference; surface counts are identical). Then it settles at 330–380. Worth a look by the
  slice / stage-0 owner; the district chunks themselves stay at 276–384.

## Screenshots (`docs/screenshots/`)

Before / after stacks, low preset, "רגילה", ordinary cameras: `visuals_ingame_driving.png` (slice, chase
camera behind the police car, with HUD), `visuals_street_day.png`, `visuals_street_night_rain.png`,
`visuals_liberty.png`, `visuals_shop_front.png` (district chunks, eye level), `visuals_life_street.png`
(traffic and pedestrians), `visuals_police_car.png` (vehicle test scene), `visuals_people_close.png`
(player test scene). Close-up test galleries, labelled as such on the picture: `visuals_people_lineup.png`,
`visuals_partner_uniform.png`, `visuals_civilian_cars.png`. The street "before / after" pictures of moving
traffic are not the same moment, so cars and people stand in other places.

## How to see it

```
godot --path . res://world/slice/slice_main.tscn                       # the slice: people, police car, street
godot --path . res://world/traffic/test/life_test.tscn                 # traffic body mix and pedestrians
godot --path . res://world/streaming/test/stream_test.tscn             # the regenerated South Quarter
xvfb-run -a godot --path . --rendering-driver opengl3 -s res://actors/common/test/human_gallery.gd -- \
    --out=/abs/x.png --shot=lineup|faces|officer|back|cars|cars_back|cars_police|cars_far
```

## Verified (in a copy of the current repo with these files, 13.12 06:10–06:20 UTC)

- `godot --headless --path . --import`: clean.
- `godot --headless --path . -s res://tests/run_tests.gd`: **407 passed, 0 failed** (16 of them are the new
  `tests/unit/test_visuals_people.gd`, `test_visuals_cars.gd`, `test_visuals_buildings.gd`: limb continuity and
  joint blending, 2 surfaces + LODs per person, boy proportions, the emblem on the uniform and in the atlas,
  mesh cache per look, car outline smoothing and outward normals, body types / sizes, triangle budgets and LODs,
  police livery with three badges, deterministic buildings within budget, street materials).
- `python3 tools/content_check.py`: 0 findings, 0 warnings.
- Headless, exit 0, no errors or warnings: `stream_test.tscn` (400 frames), `stage0_street.tscn`,
  `station_corner_preview.tscn`, `life_test.tscn -- --quit=300` (25 cars, 19 people, court boys 5),
  `player_test.tscn`, `vehicle_test.tscn`; `slice_main.tscn -- --demo --fast --quit` → `SLICE_DEMO COMPLETED`
  (score 1100, good, clean). The slice prints "2 ObjectDB instances leaked / 1 resource still in use" at exit
  in the repo without these changes too (pre-existing).
- Content: men and boys only (looks unchanged), no brands on cars, emblem as decided, no text on cars except
  the emblem drawing.

## Known limits

- Building a person's mesh takes about 13 ms here (was 3 ms); meshes are cached per look, and every random
  pedestrian has its own look, so a crowd of 40 adds about 0.5 s at load here (maybe 1–1.5 s on the family PC).
  A boy spawned later during play costs one build (one longer frame). If that shows on the family PC: build
  the crowd's meshes during the loading screen, or spread spawns over frames (crowd owner).
- Faces are simple at very close range (small eyes, no textures); fine at game distances.
- Not looked at under Forward+ ("גבוהה") here (no Vulkan); materials are standard ones and the shaders were
  already used by both levels.

## For the lead

- Nothing to merge: no new autoloads, project settings, input actions, constants or strings.
- Files changed outside a pure "visuals" folder: `shaders/world_facade.gdshader`, `shaders/world_glow.gdshader`,
  `shaders/world_road.gdshader` (world look shaders; every new uniform has a default, and the street
  asphalt details are off unless `street_details` = 1, which only the asphalt material sets; every slab
  material, `slab_size` > 0, gets the few cracked / stained slabs; the other users of these
  shaders – chunks, stage-0 street, station corner – get the new facade look and were run headless and
  photographed), `vehicles/traffic_car.gd` (new body types appended to the enum, `set_body_type()` /
  `get_body_type()` / static `build_body_mesh()`; old values and API unchanged),
  `world/generator/building_kit.gd`, `world/generator/world_materials.gd`, `world/chunks/meshes/*.res`.
