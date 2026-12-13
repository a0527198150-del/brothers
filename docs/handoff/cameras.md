# Hand-off: cameras (CameraSystem, monitor wall, camera points)

Author: cameras agent, 2026-12-13. Godot 4.7.2, Compatibility renderer. Worked in `/tmp/cameras/proj`, copied back
only the files listed below. Nothing committed. Spec: CLAUDE.md §7.11, partG §8.2 step 18, partD/partE camera
sections (partE 5.3 "camera investigation", monitor wall), partF monitor UI.

## What was built

| Area | Files | What it does |
|---|---|---|
| Camera points | `data/cameras/camera_point.gd` (`CameraPoint`), `camera_catalog.gd` (`CameraCatalog`), `camera_settings.gd` (`CameraSettings`), `camera_points.tres`, `camera_settings.tres` | The 42 fixed points, 6 per district, in district order (0 South … 6 Outskirts). Each: `id`, `district`, `number` (1–6), `name_key` (`CAM_POINT_*`), `location_id`, `position`, `yaw_deg`, `pitch_deg`, `fov_deg`, `opens_in_chapter`, `free_from_mission`, `used_by_missions`, `build_stage`, `full_data`. Full data for the South Quarter (the four of mission 0.4 are `south_station_entrance`, `south_grocery_corner` (רחוב 3), `south_basketball_court` (רחוב 5), `south_street_9`, then `south_rail_bridge`, `south_tunnel_entrance`). Mission cameras: `ind_mack_diner` (2.2), `downtown_parking` (4.6), `downtown_metro_square` + `downtown_metro_city_hall` (4.7), `out_tower_road` (5.4). **Positions/angles are placeholder data poses** until the generator knows the streets (see "For the lead"). Every tunable number (prices are not here – they come from EconomySystem) is in `camera_settings.tres`. |
| CameraSystem | `autoload/camera_system.gd` (replaces the stub; the 4 stub signals kept) | Data only, no world nodes. States: not installed / installed / broken (+ pinned list). Install = hold E 10 s, repair = hold E 20 s; **money is taken only when the hold ends** (`EconomySystem.purchase(&"security_camera")` $1,000 / `&"camera_repair"` $200), a released key pays nothing. Breakage: per game hour, in a district with crime > 50, chance 1/48 → on average one camera per two game days, never one installed or repaired in the last game day. Mission grants (`cameras_granted` + points that list the mission): at mission start, except 0.4 which grants at its end; the end of 0.4 also hands out the free `monitor_corner` item (camera purchases need it). Data checks every 1 s: a reported crime within 40 m of a working camera → one dispatch call (RadioSystem Y/N request) with a thumbnail id; with the camera room, wanted plates within 25 m → radio alert. Position samples 5×/s in a ring buffer (20 s, a game day with the camera room) = the "recording" (data, not video). Evidence clip (Z) = the last 20 s of samples near the camera, also written to `user://saves/clips/clip_N.json`. Manual plate reading from the samples (projection math, sharp/blurry by distance × zoom, night, rain, speed). One-render-per-frame guard shared with the stage-0 `SecurityCameraScreen`. Save contract. |
| Monitor wall | `ui/monitors/monitor_wall.tscn` + `monitor_wall.gd` (`MonitorWall`), `monitor_tile.gd` (`MonitorTile`), `monitor_zoom_view.gd` (`MonitorZoomView`) | Full-screen RTL wall (partF look: dark police-room panel, header with title, district page "הרובע הדרומי – 1 / 1" in gold, status "פעילות: 3 · שבורות: 1 · קופת התחנה: $5,000", big game clock; footer with key hints by device). 3×3 grid: the 6 points of the page's district + 3 pinned places; pages = districts that are open or have a camera. Each screen: name "דרום 2 – המכולת של שאול, רחוב 3", clock, number, LED; working = picture through `shaders/security_cam.gdshader`; broken = red frame, "אין אות" over the last picture + noise; not installed = "אין מצלמה" + "נקודה פנויה · התקנה במקום – $1,000". **Exactly one live screen** (the selected one): one 320×180 SubViewport, `UPDATE_ONCE` every 0.1 s; every other screen is a 192×108 still SubViewport (`UPDATE_DISABLED`), one still refreshed every 2 s in turns (fair scheduler: after a live render a due still goes first). Every request goes through `CameraSystem.claim_render_frame()` → never two camera renders in one frame. No `get_image()`. Enlarged view: rotate ±90° (mouse / right stick), pitch ±20°, zoom ×1–×4 (wheel), crosshair, T marks (vehicle under the crosshair, else the ground) and the marks follow tracked cars, hold T clears marks, hold Q opens the radio wheel with the nearest unit pre-selected, Y / N answer requests, Z saves a clip, Space pauses (picture frozen), ←/→ step frames of the data log, drag a rectangle on a paused picture = manual plate read, R / F scrub with the camera room, hold Space = back to live, right click / Esc = back to the grid, Esc on the grid = stand up. |
| Bubbles | `world/cameras/camera_bubble.gd` (`CameraBubble`) | For a page camera whose point is outside the loaded chunks (no world pose registered): loads `res://world/cameras/<id>_bubble.tscn` if the generator made one, else a placeholder (ground disc 150 m, road cross, 10 blocks) on `Constants.RENDER_LAYER_CAMERA_BUBBLE`, no shadows, no physics. Only the open page's bubbles exist; freed on stand-up. |
| Test scene | `ui/monitors/test/monitor_wall_test.tscn` + `.gd` | Instances `world/test/stage0_street.tscn`, places the four 0.4 cameras along it (station entrance = `get_security_camera_transform()`), feeds the traffic cars to CameraSystem with made-up plates, breaks `south_street_9`, reports a crime near the court, opens the wall. Arguments after `--`: `--shot=wall|zoom`, `--out=<png>`, `--frames=<n>`, `--fast`, `--night`, `--rain`. |
| Strings | `localization/parts/cameras.csv` | 108 keys: `CAM_POINT_*` (42), `CAM_DISTRICT_SHORT_0..6`, `CAM_SCREEN_NAME_FORMAT`, `CAM_BLOCK_*`, `CAM_CALL_CRIME`, `CAM_RADIO_*`, `CAM_WHAT_*`, `CAM_PROMPT_INSTALL/REPAIR`, `CAM_WALL_*`, `CAM_ACT_*`, `CAM_KEY_*`. |
| Tests | `tests/unit/test_camera_system.gd` (15), `tests/unit/test_camera_wall.gd` (5) | See "Verified". |
| Screenshots | `docs/screenshots/cameras_wall.png`, `cameras_zoom.png` | Real rendering under xvfb (llvmpipe), 1280×720. |

## CameraSystem API (autoload, no class_name)

Signals: `camera_alert(camera_id, event_id)`, `camera_broken(camera_id)`, `plate_spotted(camera_id, plate)`,
`live_camera_changed(camera_id)` (stub signals, kept), `camera_installed(camera_id, paid)`, `camera_repaired(camera_id, paid)`,
`camera_state_changed(camera_id, state)`, `hold_progress(camera_id, action, progress)`, `hold_cancelled(camera_id, action)`,
`hold_failed(camera_id, action, reason)`, `pinned_changed(ids)`, `clip_saved(clip)`, `plate_read(camera_id, plate, sharp)`,
`camera_call_created(call)`, `wanted_plate_added(plate)`.

States `STATE_NOT_INSTALLED / STATE_INSTALLED / STATE_BROKEN` (`&"not_installed"`, …), actions `ACTION_INSTALL / ACTION_REPAIR`.

- Data: `get_point(id) -> CameraPoint`, `get_district_point_ids(district)`, `get_state(id)`, `is_working(id)`, `get_screen_name(id)` (translated), `get_point_transform(id)`, `get_point_position(id)`, `is_district_open(district)` (`GameState.chapter >= opens_in_chapter`).
- World poses (runtime, not saved): `set_point_transform(id, Transform3D)`, `clear_point_transform(id)`, `has_world_pose(id)`.
- Install / repair at the point (player holds E): `begin_hold(id, ACTION_INSTALL|ACTION_REPAIR) -> bool` (false + nothing changes when blocked), `cancel_hold()` on release, progress via `hold_progress` / `get_hold_progress()`; the hold advances in `tick()`. Why not: `get_install_block_reason(id)` / `get_repair_block_reason(id)` (own ids or EconomySystem purchase reasons) → `get_block_reason_key(reason)` (`CAM_BLOCK_*` or `PURCHASE_FAIL_*`). Prices: `get_install_price()`, `get_repair_price()`. Prompts: `tr("CAM_PROMPT_INSTALL").format({"price": MonitorWall.format_money(price)})`.
- By a unit ("התקן מצלמה" / "תקן מצלמה" when it arrives) or by a mission: `install_camera(id, free)`, `repair_camera(id, free)`, `grant_cameras(ids)`. `break_camera(id)`, `pin_camera(id)`, `unpin_camera(id)`, `claim_monitor_corner()`.
- Breakage: runs on `TimeWeather.hour_changed`; `get_break_chance_per_hour(district)`, `get_breakable_cameras(district, now_days)`, `roll_breakage(district, now_days, roll, pick)` (deterministic, for tests).
- World data feed: `update_vehicle(vehicle_id, plate, world_pos)`, `remove_vehicle(vehicle_id)`, `report_crime(crime_id, world_pos, district, what_key)` (`what_key` e.g. `CAM_WHAT_CAR_BREAK_IN`), `set_unit_position(unit_id, world_pos)`, `find_nearest_unit(pos, candidates)`, `get_cameras_seeing(pos, range_m)`.
- Calls: `calls` (array), each `{id, camera_id, crime_id, district, what_key, thumbnail_id, day, minute, request_id}`; the RadioSystem request is `open_request(&"dispatch", "CAM_CALL_CRIME", {camera, what})` – Y/N goes through RadioSystem as usual.
- Recording: `samples`, `record_sample()`, `get_buffer_seconds()`, `save_clip(id) -> Dictionary`, `clips`, `read_plate_in_rect(id, transform, fov, zoom, screen_size, rect, sample_index)`, `is_plate_sharp(distance, speed, zoom)`, static `project_point(...)`, static `blur_plate(plate)`, `wanted_plates`, `add_wanted_plate(plate)` (a sharp manual read adds it – partE 5.3), `has_camera_room()` (`EconomySystem.owns(&"camera_room")`).
- Render guard: `claim_render_frame(frame = -1) -> bool` (shared with `SecurityCameraScreen.last_render_request_frame`). Any new camera SubViewport must call it before `UPDATE_ONCE`.
- Save: `get_save_state() -> Dictionary` (JSON-safe; `state_version`, installed, broken, pinned, serviced_at, broken_at, wanted_plates, clip metadata, next ids, live_camera) / `apply_save_state(state)`. SaveSystem already maps the `"cameras"` section to CameraSystem. Clip samples stay in their own files.
- Tests: `reset_state()`, `tick(delta)`, `processing_enabled`, and `economy` / `crime_system` / `time_weather` can be replaced by fresh instances.

## MonitorWall API

`open()` (sit down), `close()` (stand up; emits `stood_up`), `enlarge()`, `return_to_grid()`, `select_slot(i)`, `go_to_page(i)`,
`rotate_view(dyaw, dpitch)`, `set_zoom(z)`, `set_paused(b)`, `step_frames(n)`, `mark_at_crosshair()`, `open_radio_wheel()`,
`save_clip()`, `read_plate(picture_rect)`; signals `stood_up`, `camera_enlarged(id)`, `returned_to_grid`;
`disable_main_3d_while_open` (default **false**, see problems); static helpers `MonitorWall.isolate_ltr(text)` (wraps
Latin/digits in U+2066…U+2069 so they keep their order inside Hebrew) and `MonitorWall.format_money(amount)` ("$1,000").

## Input actions used (all already in the Input Map – nothing new needed)

`wall_select_1..9`, `wall_page_prev` / `wall_page_next` (on the grid: pages; enlarged: previous / next camera), `wall_zoom_in` /
`wall_zoom_out` (grid: pages; enlarged: zoom), `wall_pause`, `wall_frame_prev` / `wall_frame_next`, `wall_rewind` / `wall_forward`
(camera room only), `wall_save_clip`, `wall_stand`, plus `mark`, `radio_wheel`, `radio_yes`, `radio_no`, `look_up/down/left/right`
(pad), `ui_accept`. Mouse: click = select / enlarge, right click = back, drag on a paused picture = plate. The wall reads input in
`_unhandled_input` and marks what it uses as handled.

## For the lead (what I could not do from my files)

1. Merge strings: `python3 tools/merge_strings.py` (adds the 108 `CAM_*` keys; no conflicts with the parts present now).
2. Station: put `ui/monitors/monitor_wall.tscn` in a CanvasLayer of the station scene; E at Shalom's chair (`monitor_chair` in
   m_0_4) → `wall.open()` and disable the player controller / HUD wheel; on `stood_up` enable them again. Make sure the pause
   menu does not also react to Esc while the wall is open (Esc is both `wall_stand` and `pause`).
3. World (stage-1 South Quarter): when a chunk with camera points loads, call `CameraSystem.set_point_transform(id, xf)` for its
   points (and `clear_point_transform` when it unloads) – or write the real poses into `data/cameras/camera_points.tres` once the
   generator knows the streets (plain data: `position`, `yaw_deg`, `pitch_deg`, `fov_deg`). The generator may also build
   `world/cameras/<id>_bubble.tscn`; `CameraBubble` picks it up automatically.
4. Feed data: TrafficManager → `update_vehicle` / `remove_vehicle` (with the car's plate); crimes the world stages →
   `report_crime`; officer / partner positions → `set_unit_position`. Without this feed the wall works but sees no cars or crimes.
5. In-world install / repair at a point: E-hold prompt `CAM_PROMPT_INSTALL` / `CAM_PROMPT_REPAIR`, `begin_hold` / `cancel_hold`,
   progress bar from `hold_progress`, failure text from `hold_failed` → `get_block_reason_key`. Radio commands "התקן מצלמה" /
   "תקן מצלמה" → `install_camera(id, false)` / `repair_camera(id, false)` when the unit arrives.
6. Dispatch: decide what an accepted camera call does (read `CameraSystem.calls` / `camera_call_created`, `request_id` is the
   RadioSystem request). The thumbnail id is a name only – no image is captured (no `get_image()`).
7. Later stages (not built): tablet "מצלמות" tab, camera-room recording playback (the picture of a paused/past frame is the frozen
   live frame; R/F/arrows move the data, marks and plate reads, not the picture), REC overlay is shown only with the camera room.

## Verified

- Fresh copy of the repo after the copy-back (00:51 UTC, other areas' work in progress included), `tools/merge_strings.py`
  (147 keys added incl. other parts), `--import`: clean. Full suite `godot --headless --path . -s res://tests/run_tests.gd`:
  **224 passed, 0 failed** (warnings only from other areas' expected tests: AudioDirector missing.wav, MissionManager m_9_9,
  RadioSystem no_such_dialogue).
- Camera tests (`-- camera`): 21 passed – catalog 42 / 6 per district; screen name; install pays only at the end of the 10 s hold;
  cancelled hold pays nothing; needs monitor corner + money; closed district; repair 20 s / $200; breakage rule (crime > 50,
  not in the first day); breakage average ≈ one per two days over 400 days (fixed seed); one render per frame (incl. the shared
  `SecurityCameraScreen` guard); crime near a camera → exactly one call, broken camera sees nothing; 0.4 grants the four at its
  end + hands out the monitor corner, 2.2 grants the diner at its start; plate read (sharp near, blurry far, zoom ×3 sharp,
  night blurry, moving blurry, empty rect); clip = 20 s ≈ 100 samples + file; save round trip; wall page layout; never two
  renders in a frame with the wall running; stills take turns and skip the live screen; enlarged limits (yaw 90, pitch 20,
  zoom 4, plate needs pause); empty point is never live.
- `godot --headless --path . --quit-after 90 res://ui/monitors/test/monitor_wall_test.tscn`: no errors, no warnings. Main scene
  `--quit-after 30`: clean.
- Strict copy (untyped / inferred / unused / shadowed / narrowing / integer-division warnings as errors): my scripts compile and
  run clean (the only strict failure was another area's `tests/unit/test_radio_system.gd`, a local named `log`).
- `python3 tools/content_check.py`: 0 findings, 0 warnings.
- Screenshots (xvfb): `cameras_wall.png` – page of the South Quarter, 3 working (live one with white frame "● חי"), 1 broken
  ("אין אות" over its last picture), 2 free points with price, 3 pin places. `cameras_zoom.png` – enlarged station-entrance
  camera, zoom ×1.5, marks A and B, crosshair, paused, blurry plate message.

## Known problems / open points

- Camera point poses are placeholders (only the test scene places the four 0.4 cameras on the stage-0 street).
- `disable_main_3d_while_open` (CLAUDE.md "לבדוק") is off by default: with the main 3D disabled the shared-World3D SubViewports
  may still render in 4.7.2, but it was not tested on the real station scene; turn it on there and check the screens still update.
- In the enlarged view a mark near the top-left can overlap the "תמונה עצורה" label (cosmetic).
- Beyond the camera far plane (180 m) the sky shows dark in some views (no environment in the SubViewport; it uses the world's).
- No benchmark numbers for the wall on the target PC yet (§7.11 fallback 5 fps / 4 s is not implemented; the intervals are the
  `Constants.CAMERA_LIVE_INTERVAL_S` / `CAMERA_SNAPSHOT_INTERVAL_S` values, so the fallback is a constants change).
- Shared files I did not touch: `localization/strings.csv` (merge needed), `project.godot`, `core/constants.gd`,
  `ui/monitors/security_camera_screen.gd`, `shaders/security_cam.gdshader`.
