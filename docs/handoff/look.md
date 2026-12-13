# Hand-off: LOOK (graphics look + two graphics levels)

Agent: LOOK, 2026-12-13. Godot 4.7.2. Everything still procedural (no downloads). All work was done and
rendered in `/tmp/look/proj`; only the files below were copied back.

## Honest summary

- **REGULAR ("רגילה", Compatibility, low preset)** got a real, shippable improvement: a city night sky
  (gradient, warm light-pollution band, clouds, faint moon), long wet-asphalt reflection streaks of every
  street lamp, soft halos around lamp heads and the patrol light bar, a low mist over wet streets at night,
  softer puddles, grimier walls (splash zone, rain stains under sills, faint vertical streaks), mortar
  depth by bump mapping, darker glass for shop windows by day, a bit more contrast by day and a slightly
  higher night exposure. Everything is in the shaders / materials the game already uses, so the
  stage-0 street, `stage0_main` and the slice (`world/slice/slice_main`, through `Stage0Street`) get it
  too. Cost: +1 to +14 draw calls per frame on the static preview (see numbers); no new textures besides
  one 256² cloud noise.
- **HIGH ("גבוהה", Forward+)** is implemented (settings, renderer switch on next start, automatic
  fallback, Forward+-only effects in the environment rig) but **could NOT be rendered on this build
  machine**: it has the Vulkan loader but no Vulkan driver (no lavapipe ICD, `vulkaninfo` not installed).
  Godot itself says `Required Vulkan instance extension VK_KHR_surface not found` and
  `Your video card drivers seem not to support the required Vulkan version, switching to OpenGL 3`.
  So there are **no `look_high_*.png` pictures** - nothing was faked. The fallback path was verified for
  real (see "Verified").
- Glow: the Compatibility glow in 4.7.2 does run (a full-screen blur is visible with bloom), but its
  threshold works on an LDR buffer, so lamps and windows get almost no visible halo from it (tested with
  soft-light, screen and additive blend). That is why lamps get cheap billboard halos instead (one
  MultiMesh draw call for all lamps), which look the same in both renderers.

## Screenshots (all 1280×720, eye level, label burned into the bottom-left corner, nothing else added)

| File | What | Camera |
|---|---|---|
| `docs/screenshots/look_regular_1.png` | station corner, night after rain | 1.7 m, on the corner (`StationCornerPreview` shot `look_corner`) |
| `docs/screenshots/look_regular_2.png` | Street 4 by day | 1.85 m (1.7 m + curb) on the sidewalk of the stage-0 street |
| `docs/screenshots/look_regular_3.png` | Street 4, night, rain | 1.85 m on the sidewalk of the stage-0 street |
| `docs/screenshots/look_regular_4.png` | behind the parked patrol car, light bar on, at the station | 1.9 m chase-camera height (`look_patrol`) |
| `docs/screenshots/look_before_1.png`, `look_before_3.png` | the same two night views with the code from before this work (same capture script, same preset, same label) | for comparison |
| `docs/screenshots/look_option_reflection_probe.png` | **an option, NOT in the game yet**: `look_regular_1` plus one reflection probe (see "Tested option") | same as 1 |

Label text = level name (`tr()`), the renderer that is **really** running
(`RenderingServer.get_current_rendering_method()`), quality preset name (`tr()`), window size, e.g.
"רגילה · Compatibility · נמוך · 1280×720". The 3D is rendered at the low preset's 60 % scale and
scaled up, exactly as the game does at "נמוך". Rendered by Mesa llvmpipe (CPU OpenGL), so fps numbers say
nothing about the target PC.

To make the pictures again (in a copy of the repo, with `localization/parts/*.csv` merged into
`strings.csv`, otherwise the label shows key names):
```
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy \
  --resolution 1280x720 -s res://world/test/world_capture.gd -- \
  --scene=res://world/test/station_corner_preview.tscn --shot=look_corner --out=/tmp/x/look_regular_1.png \
  --quality=low --label=1 --frames=60
# stage-0 street at eye level (its own shots are higher up), day:
  ... --scene=res://world/test/stage0_street.tscn --cam_name=look_street_day \
      --cam_from=-44,1.85,7.4 --cam_to=8,3.2,-1.5 --cam_fov=62 --out=/tmp/x/look_regular_2.png --quality=low --label=1
# night + rain: add --cam_night=1 --cam_rain=1 --cam_wet=1, --cam_from=-36,1.85,7.4 --cam_to=10,3.4,-2.5
# patrol car: --scene=res://world/test/station_corner_preview.tscn --shot=look_patrol
```
New capture options: `--quality=low|medium|high`, `--label=1`, `--cam_from/--cam_to/--cam_fov/--cam_night/
--cam_rain/--cam_wet/--cam_name` (custom shot), `--glow_test=1 --glow_mode --glow_i --glow_t --glow_b`
(debug only). It also prints `renderer=` in its `RENDER_INFO` line.

## Numbers (draw calls / primitives, `RenderingServer.get_rendering_info`, one frame, sun shadows on)

Low preset ("נמוך", what REGULAR ships with on the family PC), same cameras before and after.
The station preview has no traffic and no people, so its numbers are exact:

| Station preview shot | Before | After |
|---|---|---|
| `look_corner` (eye level, night, wet) = `look_regular_1` | 328 / 60 974 | 329-331 / 60 850-61 022 |
| `look_patrol` (chase height, light bar) = `look_regular_4` | 270 / 42 670 | 279-281 / 42 838-43 010 |
| `corner_1` | 323 | 324 |
| `corner_2` | 244 | 258 |
| `corner_3` (high view) | 316 | 327 |
| `corner_4` | 276 | 289 |

Real cost: +1 draw call for the lamp-halo MultiMesh, +2 for the light-bar halos when the patrol car is in
view, the rest (up to +14) follows the blinking light bar / which lamps carry the 6 real lights.

| Stage-0 street, eye level | Before | After (3 runs) |
|---|---|---|
| day = `look_regular_2` | 372 / 48 542 | 384-401 / 50 158-52 092 |
| night + rain = `look_regular_3` | 406 / 58 660 | 407-425 / 58 720-61 144 |

The street has moving traffic and pedestrians (about 6 draw calls per car, 5+ per man), so it changes by
about ±20 between runs even with the same code; by day nothing new is drawn (halos are hidden by day).
Everything stays under the §9 low budget (500 draw calls, 250 k triangles).
Medium preset, the WORLD hand-off shots (before = WORLD hand-off table, after = now): corner_1 350 → 353,
corner_3 386 → 389, corner_4 324 → 339, street_day 440 → 420, street_night_rain 446 → 441,
security_camera 323-329 → 323. Static memory unchanged (84-93 MB). Video memory 48-113 MB (varies with
what is loaded at the moment of the frame).

Shader cost added per pixel (REGULAR): road / sidewalk: one more noise lookup and, at night on wet
ground only, a loop over up to 18 lamps (about 20 ALU ops each, early `break` at the real count);
facade: 4 screen-space derivatives for the bump; sky: 2 lookups of one 256² noise texture (the sky
does not animate, so its radiance map is only rebuilt when the weather changes). Halos are small
additive quads. On a weak Intel iGPU the road loop is the most expensive part; if the benchmark shows a
problem, lower `LampLightPool.FAKE_LAMPS` (fewer lamps in the loop) before anything else; if
`STREAK_SLOTS` is lowered too, change the array size `fake_lamps[18]` in `world_road.gdshader` to the
same number.

## Tested option for REGULAR: reflection probes on wet streets (not built in)

`ReflectionProbe` works in the Compatibility renderer of 4.7.2 (tested here): one box-projected probe
over the corner, `UPDATE_ONCE`, makes the wet road mirror the station's lit windows
(`look_option_reflection_probe.png`). It is not in the shipped look because no world builder places
probes yet, and the four `look_regular_*` pictures must show only what the game really has. Costs:
- With the engine default atlas (64 probes × 256²) video memory jumps by about **265 MB** (58 → 329 MB
  measured) - far too much for the family PC. With
  `rendering/reflections/reflection_atlas/reflection_count=4` (and `reflection_size=256`) it was
  **+15 MB** (77 MB) and looked the same.
- Each probe re-render draws the scene 6 times in one frame (a one-off spike, about 6 × 300 draw calls);
  it has to be re-rendered when night / wetness changes (re-set `update_mode` from the rig), never every
  frame.
The experiment code (station preview): `ReflectionProbe` with `size = (90, 24, 40)`, `box_projection = true`,
`update_mode = UPDATE_ONCE`, `max_distance = 120`, `enable_shadows = false`, centred 3 m above the
junction. A good use later: one probe per junction / block, placed by the city generator, only at night
and when wet.

## Graphics levels (`core/graphics/graphics_level.gd`, `class_name GraphicsLevel`, static helpers only)

| Level | Name key | Renderer | Default |
|---|---|---|---|
| `GraphicsLevel.Level.REGULAR` (0) | `GRAPHICS_LEVEL_REGULAR` "רגילה" | `gl_compatibility` | yes |
| `GraphicsLevel.Level.HIGH` (1) | `GRAPHICS_LEVEL_HIGH` "גבוהה" | `forward_plus` | no |

How the switch works (verified with Godot 4.7.2 here):
1. The choice is saved in `user://settings.cfg`, section `[graphics]`, key `level` (0 / 1; other sections and
   keys of the file are kept).
2. `GraphicsLevel.write_override(level)` writes `user://graphics_override.cfg`:
   ```
   [rendering]

   renderer/rendering_method="forward_plus"
   ```
   The engine loads this file at start-up, before the renderer starts, through the project setting
   `application/config/project_settings_override` (needs the line below in `project.godot`). It goes to
   `user://` on purpose: the folder of the exe may not be writable (and `override.cfg` next to the exe
   would be the alternative).
3. On the next start Godot tries Forward+ (Vulkan; on Windows it can also fall back to D3D12). If no
   driver can start it, Godot falls back to OpenGL by itself (`rendering_device/fallback_to_opengl3`,
   default true) - the game runs normally at REGULAR. `GraphicsLevel.get_running_method()` then returns
   `gl_compatibility`, and `GraphicsLevel.is_fallen_back(requested, running)` is true, so the settings
   screen can show `GRAPHICS_LEVEL_FELL_BACK`.

API for the settings screen / boot code (no autoload needed):
- `GraphicsLevel.sync_at_startup() -> Dictionary` - call once at start (e.g. from the settings code);
  repairs a missing or stale override file and returns `{requested, running, running_method, fallen_back}`.
- `GraphicsLevel.apply_choice(level) -> Dictionary` - when the player picks a level: saves it, writes the
  override, returns `{saved, override_written, restart_needed}`. Show `GRAPHICS_LEVEL_RESTART_NOTE` when
  `restart_needed`.
- `GraphicsLevel.load_requested_level()`, `save_requested_level(level)`, `get_running_level()`,
  `is_forward_plus_running()`, `needs_restart(level, method)`, `get_method_display_name(method)`,
  `LEVEL_NAME_KEYS`. All paths are parameters (tests use temp files).

What HIGH adds (only in `WorldEnvironmentRig`, and only when `GraphicsLevel.is_forward_plus_running()`;
`apply_high_features(true)` under Compatibility leaves everything off - unit-tested):
SSR (wet streets reflect the real buildings, lit windows and lamps), SSAO, SDFGI (with occlusion,
4 cascades), volumetric fog (thicker in rain), sun shadows with 4 splits up to 140 m and a soft
penumbra (`light_angular_distance` 0.6° + soft shadow filter quality "high", set from code so the
Compatibility default is not touched), more glow levels, and `WorldEnvironmentRig.get_pool_light_count()`
= 14 real lamp lights instead of 6 (the station preview uses it; the stage-0 street can too). The fake
road streaks are halved under HIGH because SSR reflects the lamps for real. Not verified visually (no
Vulkan here) - the first person with a Vulkan PC should look at it once.

Assets / materials in both: every shader here is a plain spatial / sky shader without renderer-specific
features (no screen texture, no depth texture, no compute), so they compile and look the same in both;
HIGH only adds post effects and lights on top.

## Lead: please apply

1. `project.godot` (exact lines; keep the existing renderer lines as they are):
   ```
   [application]
   config/project_settings_override="user://graphics_override.cfg"

   [rendering]
   renderer/rendering_method="gl_compatibility"
   renderer/rendering_method.mobile="gl_compatibility"
   renderer/rendering_method.web="gl_compatibility"
   rendering_device/fallback_to_opengl3=true
   rendering_device/fallback_to_d3d12=true
   ```
   (`fallback_to_opengl3` / `fallback_to_d3d12` are already the engine defaults; writing them makes sure
   nobody turns them off. The `.web` / `.mobile` lines must stay `gl_compatibility`: the override file only
   sets the base key, which is what the Windows build uses.)
2. Merge `localization/parts/look.csv` (7 keys: `GRAPHICS_LEVEL_TITLE`, `GRAPHICS_LEVEL_REGULAR`,
   `GRAPHICS_LEVEL_HIGH`, `GRAPHICS_LEVEL_REGULAR_HINT`, `GRAPHICS_LEVEL_HIGH_HINT`,
   `GRAPHICS_LEVEL_RESTART_NOTE`, `GRAPHICS_LEVEL_FELL_BACK`).
3. Settings UI (owner of the settings screen, e.g. the slice / menu agent): a two-option control
   "רמת גרפיקה" with the hints, calling `GraphicsLevel.apply_choice()`; call `GraphicsLevel.sync_at_startup()`
   once at boot and show `GRAPHICS_LEVEL_FELL_BACK` when `fallen_back` is true. Not built here (not my area).
4. `CLAUDE.md` / `docs/AGENT_BRIEF.md` still say "Compatibility only, never Forward+, no SSAO/SSR/SDFGI/
   volumetric fog". With the user's new decision that holds for REGULAR only; the rule text should say so,
   or the next agent will remove the HIGH code. Also §11 ("לעבור ל-Forward+ ... בלי אישור") - the approval
   is the user's decision for the HIGH level.
5. Export: nothing to add for Forward+ (the official Windows template contains both renderers). The first
   start at HIGH compiles Forward+ pipelines, so the first minute can stutter.

## Files changed / added (copied back)

```
core/graphics/graphics_level.gd (+ .uid)            new
tests/unit/test_graphics_level.gd (+ .uid)          new, 12 tests
shaders/world_sky.gdshader (+ .uid)                 new: city sky
shaders/world_halo.gdshader (+ .uid)                new: additive billboard halo
shaders/world_road.gdshader                         streaks for all near lamps, softer puddles, grain, stains, slab shades
shaders/world_facade.gdshader                       grime / rain stains / splash zone, mortar bump
world/generator/world_environment_rig.gd            sky shader, fog + mist, exposure, glow, HIGH features, pool light count
world/generator/world_materials.gd                  make_halo(), `lamp_halo`, fewer asphalt puddles, darker shop glass by day
world/test/station_corner_preview.gd                eye-level shots look_corner / look_patrol, light-bar halos, pool light count
world/test/world_capture.gd                         --quality, --label, custom camera, glow test, renderer in output
world/props/lamp_light_pool.gd                      SMALL change outside my list (world/props, owned by WORLD):
                                                    the road shader array is now 18 slots: the lamps with a real
                                                    light come first with w = 0 (streak only), then 12 fake ones
                                                    with w = 1 (pool + streak) - before, near lamps had no streak;
                                                    plus one MultiMesh `LampHalos` (all lamps, night only)
localization/parts/look.csv                         new, 7 keys
docs/screenshots/look_regular_1..4.png, look_before_1.png, look_before_3.png, look_option_reflection_probe.png
docs/handoff/look.md
```
No `.tscn` changed. No new autoload, input action, bus or constant. `localization/strings.csv` and
`project.godot` untouched.

## Verified

- In `/tmp/look/proj`: `--import` clean; `tests/run_tests.gd` 196 passed, 0 failed (12 new in
  `test_graphics_level`); `python3 tools/content_check.py` OK; `--strict core/graphics shaders world/generator
  world/test world/props localization/parts/look.csv` 0 findings, 0 warnings.
- Strict GDScript pass (throw-away copy with unsafe_* / untyped / shadowing / integer-division / unused
  warnings as errors): all my scripts and the test load clean. This pass found one real bug that the
  normal run cannot see (HIGH code never runs here): `Environment.glow_levels_normalized` does not exist in
  4.7.2 - fixed to `glow_normalized`; every other HIGH property / method name was checked to exist on
  4.7.2 by a probe script (SSR, SSAO, SDFGI, volumetric fog, glow, `light_angular_distance`,
  `SHADOW_PARALLEL_4_SPLITS`, `SHADOW_QUALITY_SOFT_HIGH`).
- Integration copy = current repo (00:41 UTC, with the slice agent's new files) + my files: `--import`
  clean; 200 passed / 3 failed before merging the part CSVs (the 3 are `test_slice_*`, they expect the
  Hebrew default names from `localization/parts/slice.csv`), **203 passed, 0 failed** after
  `tools/merge_strings.py` in that copy. `slice_main.tscn`, `stage0_main.tscn`, `stage0_street.tscn`,
  `station_corner_preview.tscn` run 120 frames headless with no error or warning.
- HIGH code path (script level): the station preview run headless with `--rendering-method forward_plus`
  (the dummy renderer then reports `forward_plus`): rig `high_features` true, SSR / SSAO / SDFGI /
  volumetric fog on, volumetric density 0.012, 4 shadow splits, shadow distance 140 m, angular distance
  0.6°, 14 pool lights, no script error. The same run without the flag: everything HIGH off, 2 splits,
  60 m (medium preset), 6 pool lights. (This checks the code, not the pixels.)
- Renderer switch: a scratch project with `config/project_settings_override="user://graphics_override.cfg"`
  and the override file asking for `forward_plus`: headless reports `forward_plus` (the override is read);
  under xvfb Godot tries Vulkan, fails, falls back to OpenGL and `get_current_rendering_method()` returns
  `gl_compatibility` -> `is_fallen_back(HIGH, ...)` true. Without the file it starts in Compatibility.
- Every screenshot was looked at, and the look was iterated on (sky colour, puddles, glow, exposure,
  halos, shop glass, day contrast) until it read as a real night street.

## Known limits (honest)

- HIGH not seen in a picture. SSR / SDFGI / volumetric-fog values are reasonable starting values, not
  tuned by eye.
- A hard crash of the graphics driver at the very first frame of Forward+ (not a clean "no Vulkan") cannot
  be caught from GDScript: the game would not reach the menu again until the override file is deleted.
  Godot's own fallback covers the normal case (no Vulkan / D3D12). A small safety net the lead can add
  later: a `.bat` next to the exe that starts it with `--rendering-method gl_compatibility`, or a
  `קרא_אותי` line on how to delete `graphics_override.cfg` from the game's user folder.
- Lit windows, shop windows and the patrol car's own lights are not mirrored by the wet road at REGULAR
  (only lamps get streaks; the light bar lights the road with its two real lights). Real mirroring of
  everything is what SSR gives at HIGH.
- Halos are drawn through thin geometry close to the lamp (no soft depth fade at REGULAR).
- Low preset rain is sparse (`QUALITY_RAIN_DENSITY` 0.4) - visible as single long drops.
- At a distance the buildings are still simple boxes with painted windows; the look work here is light,
  materials and atmosphere, not new geometry.
- The clouds do not move (a moving sky would rebuild the sky radiance every frame); the moon is drawn in
  the sky shader but is not inside any of the four views.
