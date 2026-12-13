# Hand-off: tablet (Tab), city map (M) and HUD minimap

Author: tablet agent, 2026-12-13. Godot 4.7.2, Compatibility renderer. Built in `/tmp/tablet/proj` (a copy of the
repo taken 03:56 UTC), then finished and verified in `/tmp/tablet/final` (a fresh copy of the repo taken 06:10 UTC,
with every other agent's work copied back by then, plus these files; checked once more on a 06:31 copy); copied back only the files listed under
"Files". Nothing committed. Spec: CLAUDE.md §7.3–§7.5,
§7.11 (cameras tab), §7.12 (Tab / M); partF (tablet, map, minimap, colour-blind patterns); partD (officers, quota);
the lead's tablet brief (tabs list, speed lock, GameWorld extension contract).

## What was built

| Area | Files | What it does |
|---|---|---|
| Tablet | `ui/tablet/tablet.tscn` + `tablet.gd` (`Tablet`, CanvasLayer 40, group `police_tablet`) | Opens with Tab (pad: View **tap**). Thick black frame, emblem (`WorldEmblemDrawing`) + "משטרת טרומדוור / טאבלט ניידת", note "המשחק מואט בזמן שהטאבלט פתוח", day, game clock, battery; tab column on the right (RTL), content on the left, key hints at the bottom by device. While open: `Engine.time_scale = min(current, 0.25)` (restored exactly on close), mouse visible, `player.input_enabled = false` (restored to what it was), optional `world.set_gameplay_input_enabled(false/true)`, `UIManager.push_screen(&"tablet")`. Refuses to open (`opening_refused(&"busy")`) while the tree is paused, another UIManager screen is up, or the world says so (see "GameWorld"); refuses in a vehicle above 20 km/h (`opening_refused(&"speed")`, toast "הטאבלט נפתח רק כשהניידת עומדת או נוסעת עד 20 קמ״ש"); if the car speeds up while it is open, a "האט כדי להשתמש בטאבלט" overlay covers it. Refreshes every 0.5 s real time. |
| Tabs | `ui/tablet/tabs/*.gd` (`TabletTab` base + 8 tabs) | **מפה** (CityMapView + legend + "אליי" / "מחק יעד"), **משימות** (active mission: number, title, place, "עכשיו: …" hint, "סמן במפה"; open missions with place, day/night note, XP and money, "לתדריך" → `MissionManager.request_briefing`; completed with "ציון: …"), **דרגה** (rank number + name, XP "x / next" bar, XP to go, weekly salary, officer cap, next rank and what it unlocks from RankSystem data), **קופה וחנות** (both wallets, debt banner, daily wages, sections ציוד ונשק / רכבים / חדרי התחנה / קניות אישיות from EconomySystem price tables; rows: price, wallet, buy / take-for-free button, "ברשותך", lock line "מדרגה 5 – סמל" or "צריך לקנות קודם: נשקייה"; rows you can still buy first, owned rows last; donation personal → station $100 / $500 / $1,000 / all), **שוטרים** (quota "x / cap" by rank, partners רפי / מאיר not counted and not paid from the station, recruit $2,000 with reasons, $100 a day each, list: name, unit "סיור 11", source, status בתפקיד / מגיע מחר / בבית החולים N ימים), **שכונות** (7 districts: crime and trust bars with tier name in tier colour (§7.3), floor marker at 35 while the boss is free, "נקייה" note; closed districts grey "ייפתח בפרק N"), **מצלמות** (locked until the camera room: "מדרגה 12 – פקד, במחיר $30,000"; then per open district the counts and each camera's state; never a live picture – the one live screen stays on the monitor wall), **יומן קשר** (newest-first log lines with time, speaker colour, text; button "ליומן המלא – J" closes the tablet and sends `radio_log`). |
| City map | `ui/map/city_map.tscn` + `city_map.gd` (`CityMap`, CanvasLayer 12) | Owns the HUD minimap and the marker feeds. **M** opens the tablet on its map tab (partF: "M = הטאבלט ישר על לשונית המפה"; M again closes); without a tablet in the world it opens its own full-screen map. Every 0.5 s it updates markers: station (`loc_station_door`), the active mission's current objective (`MissionManager.get_current_step().location_id` → `world.get_location`), gold stars where open story missions start (only while no mission runs), camera points of open districts (grey free / blue working / red broken) – at the pose the loaded world registered, else at the point in the district's street layout (so South Quarter cameras stay on the map when their chunk is unloaded), else at the catalog position only when it lies inside that district on the map (the catalog's placeholder positions for districts without streets yet are elsewhere on the grid, so those cameras get no marker until their district is built). Waypoint: cleared when the officer gets within 15 m, "הגעת ליעד" for 3 s, signal `waypoint_reached`. |
| Map drawing | `city_map_painter.gd` (`CityMapPainter`), `city_map_view.gd` (`CityMapView`), `map_icons.gd` (`MapIcons`), `map_projection.gd` (`MapProjection`) | Pure 2D `_draw`, no 3D render. City drawn from `DistrictLayout` data (streets with Hebrew names, avenues, lots as blocks, landmarks with icons and names), plus sea, river, bridges, coast and ring roads, tunnel; districts tinted by crime tier with partF colour-blind patterns when zoomed out (green plain, yellow thin stripes, orange dots, red thick stripes) and the crime number; closed districts grey with their name and "עוד לא נפתח". District names shrink to fit their area and break into one word per line when it is narrow ("אזור / התעשייה"); a district's name goes on its main (first-listed) area, so the Outskirts are named south of the ring road (§7.2). Zoom up to 3 px/m; zooming out stops when the whole map fills the view (wheel at the cursor, +/-, pad right stick), pan (drag, pad left stick), right click / pad A = waypoint (again on it = clear), compass, player arrow, police car (also on foot), markers; names drawn after the markers so they stay readable. |
| Minimap | `mini_map.gd` (`MiniMap`) + `mini_map_mask.gdshader` | Round, bottom-right, 168 px at the 1280×720 base (18 px margin). Heading-up (turns with the camera), "צ" on the rim, zooms out with speed (0.8 px/m standing → 0.37 px/m at 90 km/h), lots, markers (objective / dispatch / marks pinned to the rim when outside), waypoint diamond with a straight blue line and the distance "471 מ׳". Redraws 10×/s real time, 2D only. |
| Marker registry | `map_markers.gd` (`MapMarkers`) | Shared registry any system can feed (see API). |
| Data / settings | `ui/tablet/data/tablet_settings.tres` (`TabletSettings`), `ui/map/data/map_settings.tres` (`MapSettings`), `ui/map/data/city_map_data.tres` (`CityMapData`) | Every number: 25% speed, 20 km/h, lock scope, refresh times, zoom limits, minimap size and zoom, waypoint radius. City geography outside the South Quarter (district rectangles, sea, river, bridges, ring and coast roads) is **a proposal** from CLAUDE.md §7.2 until those districts are generated; the South Quarter is drawn from its real layout. |
| Models (no UI) | `tablet_model.gd` (`TabletModel`), `tablet_speed_lock.gd` (`TabletSpeedLock`), `tablet_text.gd` (`TabletText`), `officer_roster.gd` (`OfficerRoster`), `tablet_context.gd`, `tablet_kit.gd`, `tablet_bar.gd`, `map_world_probe.gd` (`MapWorldProbe`) | Tab data as pure functions (quota, lock reasons, shop rows, district rows and tier names, rank info, mission lists, camera lock and counts, donation steps), speed lock, bidi helpers (LRI…PDI islands for numbers / money / key names), the duck-typed world reader. |
| Officer roster | `officer_roster.gd` | **Interim** data owner until an officers system exists: list in `GameState.flags[&"tablet_officer_roster"]` (saved with GameState). Free officers arrive with ranks (`RankSystem.get_free_officers_at`), recruits cost $2,000 (`EconomySystem.purchase(&"officer_recruit")`) and arrive the next morning, hospital days, unit numbers from 11. Names: 16 boys' first names + 12 family names (`TABLET_OFFICER_FIRST_*` / `_LAST_*`). Writes `EconomySystem.paid_officers` (wages $100/day) when the tablet opens. |
| Demo | `ui/tablet/test/tablet_demo.tscn` + `.gd`, `tablet_fake_world.gd` (`TabletFakeWorld`) | Real South Quarter chunks (ChunkStreamer), default graphics, street-level camera, a fake GameWorld implementing the contract, a plausible stage-1 save (chapter 1, rank 4, 0.1–0.4 done with grades, armory bought, 4 cameras with one broken, crime 62, demo dispatch call + unit 11 + waypoint). |
| Strings | `localization/parts/tablet.csv` | 158 keys `TABLET_*` / `MAP_*`. |
| Tests | `tests/unit/test_tablet_map.gd` (10), `test_tablet_model.gd` (13), `test_tablet_ui.gd` (11) | See "Verified". |

## GameWorld (extension contract)

`bind_world(world)` on both scenes. Everything is read duck-typed through `MapWorldProbe`, so nothing breaks if a
getter is missing: `player` (+ `input_enabled`, `model` for the facing), `get_player_position()`, `get_player_vehicle()`
(speed via `get_speed_kmh()`, front = +Z), `car` (or `police_car`) for the car icon on foot, `get_location(id)`
(`Transform3D.IDENTITY` = unknown → falls back to the layout / MissionManager registry). Optional hooks:
`is_tablet_blocked() -> bool`; without it the tablet and the map refuse while `monitor_seat.blocks_pause()` is true or
`briefing` is visible; `set_gameplay_input_enabled(enabled: bool)` (called on open / close).

**Checked against the real, in-progress GameWorld** (GameWorld is not in the repo yet: a copy of
`/tmp/gameworld/proj` taken 06:30 UTC – its 05:02 state, with the dispatch and AI work – in `/tmp/tablet/gw2`, with
`game_world_extensions.tres` listing `ai_world_link.tscn`, `tablet.tscn` and `city_map.tscn`): it loads both
extensions, its own `test_default_extension_list_scenes_exist` passes with them listed, the minimap sits in the real
HUD on foot and while driving, the tablet refuses over the new-game briefing card and opens after it, on the map and
missions tabs. Whole suite there: **457 passed, 0 failed**. Screenshots `tablet_ingame_*.png`. No script errors in
the logs.

## API for other systems

- `MapMarkers` (static, shared): `add_marker(id, kind, world_position, label := "")`, `remove_marker(id)`,
  `move_marker(id, world_position)`, `set_waypoint(p)`, `clear_waypoint()`, `has_waypoint()`, `get_waypoint()`,
  `shared()` (signals `marker_added/removed/moved`, `markers_cleared`, `waypoint_changed`). Kinds: `KIND_STORY`,
  `KIND_SIDE`, `KIND_DISPATCH`, `KIND_SPY`, `KIND_UNIT` (label = unit number), `KIND_MARK` (label A/B/C),
  `KIND_CAMERA` / `_BROKEN` / `_FREE`, `KIND_STATION`, `KIND_HOSPITAL`, `KIND_GARAGE`. Example for dispatch:
  `MapMarkers.add_marker(&"call_%d" % id, MapMarkers.KIND_DISPATCH, pos)` and `remove_marker` when the call ends.
  Ids CityMap owns: `station`, `mission_objective`, `mission_<id>`, `camera_<id>`.
- `Tablet`: `open(tab_id := &"") -> bool`, `close()`, `toggle()`, `show_tab(id)`, `cycle_tab(step)`, `get_tab(id)`;
  signals `opened`, `closed`, `opening_refused(reason)`, `tab_changed(id)`; tab ids in `TabletModel.TAB_IDS`.
- `CityMap`: `open_map()`, `refresh_markers()`, `set_full_map_open(bool)`; signals `waypoint_reached(p)`,
  `full_map_opened`, `full_map_closed`.

## Keys

Tab / pad View tap → tablet (map the first time, then the last tab). Inside: Tab, Esc, pad B → close; M → map tab
(M again closes); 1–8 → tab; PgUp / PgDn, pad LB / RB → previous / next tab; arrows / left stick move the focus (on the
map the left stick pans). Map: wheel zoom, drag pan, right click waypoint, + / -; pad: left stick pan, right stick
zoom, A = waypoint at the centre cross. M outside the tablet → tablet on the map tab. Game keys (Q, J, G, F…) are
kept from the game while the tablet is open. No new input actions.

## For the lead (merge steps and requests)

1. `python3 tools/merge_strings.py` (adds the 158 `TABLET_*` / `MAP_*` keys), then `--import`.
2. Register the two scenes in `data/world/game_world_extensions.tres` (GameWorld's file) – add them to the list,
   e.g. with the AI link: `scenes = Array[String](["res://actors/officers/ai_world_link.tscn",
   "res://ui/tablet/tablet.tscn", "res://ui/map/city_map.tscn"])` (this exact list was tested, see "GameWorld").
3. **Car keys while the tablet is open.** `PoliceCar` polls `Input` (throttle / brake / steer in `_physics_process`;
   siren, siren tone, camera, exit (E) and horn in `_process` while `controlled`), so the tablet cannot keep those keys
   from the car; `set_controlled(false)` is not usable (it drops the car camera). Needed: GameWorld implements
   `set_gameplay_input_enabled(enabled)` and, in the car, mutes the car's input without touching its camera (e.g. a
   small `PoliceCar.input_muted` flag that clears the drive input and skips `_read_toggles`). On foot nothing is needed.
4. **Pad View tap / hold.** `RadioHud` toggles the radio log on the View **press** (`radio_log` shares View with
   `tablet`); the tablet opens on a View **tap** (released within `INPUT_HOLD_THRESHOLD_S`). With both, one tap opens
   both. partF: View tap = tablet, View hold = radio log → the radio HUD should open the log only after the hold time on
   the pad (J stays as it is).
5. **Speed lock scope** – needs a decision (see "Open questions"); one line in `tablet_settings.tres`.
6. Minimap size was chosen to clear the radio subtitle panel (900 px wide, centred, at the 1280×720 base). If the
   subtitles get narrower, `minimap_size_px` can grow (`map_settings.tres`).
7. Officers: `OfficerRoster` is interim and writes `EconomySystem.paid_officers` (overwrites it). When a real officers
   system arrives it should own that list; the tab reads only `count / get_state / sync_*`.
8. No autoload, `project.godot`, constants or other agents' files were changed. `WorldEmblemDrawing` is reused read-only
   for the emblem until `assets/emblem/emblem_1024.png` exists.

## Open questions (for Elchanan)

1. **Speed lock: whole tablet or only the cameras tab?** The lead's brief says the tablet works only when the car is
   stopped or at ≤ 20 km/h – built that way (`speed_lock_scope = &"all"`). The plan says it for the cameras tab only
   (CLAUDE.md §7.11: לשונית "מצלמות" … רק כשהניידת עומדת או עד 20 קמ"ש; partF the same). Switching is
   `speed_lock_scope = &"cameras"`; then the other tabs work at any speed and the cameras tab shows "האט…".
2. **Slow-down on foot.** partF slows the game to 25% when the tablet is open in a vehicle; the brief says "slowed /
   paused per plan". Built: 25% on foot and in the car. Say if on foot it should stay at full speed or pause.

## Verified

Last check in `/tmp/tablet/final2`: a fresh copy of the repo taken 06:31 UTC (after the visuals, dispatch and audio
copy-backs) + these files, `merge_strings.py` run there: import clean, whole suite **446 passed, 0 failed**,
content_check 437 files 0 findings 0 warnings; the demo screenshots were taken there.

Before that, in `/tmp/tablet/final` (fresh copy of the repo at 06:10 UTC + these files):
- `godot --headless --path . --import` – OK, no errors.
- `godot --headless --path . -s res://tests/run_tests.gd` – **425 passed, 0 failed**, no SCRIPT ERROR / Parse Error.
  (Earlier runs of the same suite twice showed failures in *other* areas only: 3 × `test_audio_voice_bank` and chunk
  streamer RID errors in `test_district_streamer`. They come and go between runs: several agents run Godot at the
  same time and all copies share one `user://` folder (same project name). Not related to the tablet; none of the
  tablet files use `user://`.)
- `python3 tools/content_check.py` – 431 files, 0 findings, 0 warnings.
- Tablet tests (34): marker registry and signals, waypoint, projection north-up / round trip / heading-up / zoom at a
  point / clamp / speed zoom / circle clamp, city data; district names fit their area (one line → smaller → one word
  per line, never below the smallest size, no word lost) and go on the main area (Outskirts south of the ring road);
  quota by rank (partD), free officers, recruit ($2,000, next morning, wages, quota full, no money), roster save
  round trip and names, shop rows / rank lock / item lock line / owned rows last, debt and donations, district tier
  names / colours / floor, rank info, mission lists, cameras lock, speed lock, vehicle speed; UI: open slows the game
  and close restores speed / mouse / input (also a slower game and input that was already off), fast car refuses
  (also reversing, at the limit opens, cameras-only scope), busy screen and world block refuse, every tab builds with
  Hebrew and no raw `TABLET_` / `MAP_` key, tab cycling wraps, cameras tab locked until the camera room, map markers
  follow game state (station, cameras free → working → broken, closed district none, start star, objective while
  running), camera markers only where the map knows the point (South Quarter from the layout without a chunk, moves
  to the registered pose; Old Market placeholders outside its area get none), map zoom stops at the whole city,
  waypoint clears within 15 m and signals once, M opens the tablet map tab or the full map (not over a blocked
  world), minimap centred on the officer and zooming out with speed.
- In the GameWorld integration copy (see "GameWorld"): 457 passed, 0 failed.
- Screenshots under xvfb (llvmpipe), 1280×720, default graphics, nothing staged beyond the demo save. Every Hebrew line
  with a number or a key name was checked for bidi order (zoomed crops): "משימה 1.1", "עכשיו: סע למוסך הנטוש ברחוב 11",
  "5,350 / 7,000", "עוד 1,650 נקודות ניסיון…", "$1,100", "גיוס: $2,000 מקופת התחנה. שכר: $100 ליום.",
  "מדרגה 12 – פקד, במחיר $30,000", "300 ניסיון", "471 מ׳" (number right, unit left), "רחוב 5", "עד 20 קמ״ש",
  "Tab – סגירה · PgUp / PgDn – …", "ליומן המלא – J", "פעילות 3 · שבורות 1 · נקודות 6". (Labels are forced RTL;
  numbers / money / key names are LTR islands; map labels are drawn RTL.)
- When the demo quits while music / ambience play, Godot sometimes prints "N resources still in use at exit"
  (`audio/music/*.wav`, ambience loops – the audio directors' players; exit only, also noted by GameWorld).

## Known problems / not built

- The waypoint line on the minimap is straight, not along the streets.
- partF tabs not built: evidence board, team, station, spies, statistics, guide, settings. The minimap has no
  health / vest arcs and no crime / trust meters next to it (the status HUD shows crime).
- Dispatch calls, units and A/B/C marks appear only when their systems call `MapMarkers.add_marker`; in the demo the
  dispatch call and unit 11 are fake demo markers.
- The cameras tab lists states only (no picture) – by design, to keep the single live camera render on the wall.
- Big labels can overlap icons at some zooms (e.g. "התחנה" with the car icon next to the station; on the whole-city
  view the unit / dispatch icons sit on "הרובע הדרומי 62"). The player and the car are drawn last on purpose.
- City geography outside the South Quarter is still the proposal in `city_map_data.tres` (§7.2). The Outskirts have
  two areas (south strip and an east wing between the ring road and the city edge); only the south strip is named.
- The "game slowed" toast and notices use real time (they do not slow down with the game).

## How to run / see it

```
cd <copy of the repo>
godot --headless --path . --import
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy \
  --resolution 1280x720 res://ui/tablet/test/tablet_demo.tscn -- --tab=shop --out=/tmp/shop.png
```
Arguments after `--`: `--tab=map|missions|rank|shop|officers|districts|cameras|radio`, `--active` (mission 1.1 running),
`--late` (rank 12 and the camera room bought), `--drive=<km/h>` (in the car at that speed), `--open-tablet=0` (HUD
minimap only), `--zoom=<factor>` (map tab zoomed around the middle of the city; `--zoom=0.01` = whole city),
`--out=<png>`, `--frames=<n>` (the tablet opens on frame 8; default 45; the speed-lock toast lasts 3 s of real time,
so its shot uses `--frames=14`). Without `--out` it stays open
for play: Tab, M, mouse and pad work.

## Files (all copied back)

`ui/tablet/**` (incl. `tabs/`, `data/`, `test/`, `.uid` files), `ui/map/**` (incl. `data/`, shader, `.uid`; the
foundation's `.gitkeep` untouched), `tests/unit/test_tablet_map.gd`, `test_tablet_model.gd`, `test_tablet_ui.gd`
(+ `.uid`), `localization/parts/tablet.csv`, this file, `docs/screenshots/tablet_*.png`.

## Screenshots

| File | What |
|---|---|
| `tablet_map.png` | Map tab over the South Quarter (demo save): cameras, unit 11, dispatch call, legend |
| `tablet_map_city.png` | Map tab zoomed out to the whole city: districts with crime tint / pattern and number (South Quarter 62 "מסוכן", Old Market 80), closed districts "עוד לא נפתח", sea, river, ring road, waypoint at the warehouse on Street 9 |
| `tablet_missions.png` | Missions tab with 1.1 running ("עכשיו: …", "סמן במפה") and the graded chapter-0 missions |
| `tablet_rank.png` | Rank 4 רב-שוטר, XP 5,350 / 7,000, salary, officer cap, next rank סמל and its unlocks |
| `tablet_shop.png` | Wallets, equipment rows with buy buttons and rank locks |
| `tablet_officers.png` | Quota 1 / 1, partners, recruit button disabled with the reason, one free officer |
| `tablet_districts.png` | South Quarter 62 "מסוכן" with the 35 floor marker, Old Market 80, closed districts |
| `tablet_cameras.png` | Cameras tab locked (rank 12, $30,000) |
| `tablet_cameras_open.png` | Later save (rank 12, camera room bought): camera states per district |
| `tablet_radio.png` | Radio log tab |
| `tablet_minimap.png` | HUD minimap on foot (heading-up, waypoint line, distance) |
| `tablet_speed_lock.png` | In the car at 45 km/h: Tab refused with the toast; minimap zoomed out |
| `tablet_ingame_minimap.png`, `tablet_ingame_driving.png` | The minimap inside the real in-progress GameWorld HUD (on foot in the station lobby at the start of 0.1, and in the car in the station yard) |
| `tablet_ingame_map.png`, `tablet_ingame_missions.png` | The tablet opened inside the real in-progress GameWorld at the start of a new game (0.1 open, $500 / 300 XP) |
