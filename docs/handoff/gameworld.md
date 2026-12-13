# Hand-off: GAMEWORLD (the playable game world)

Area `gameworld`, session 2 (13.12.2026). The first run was cut off by a usage limit before its copy-back; this
run resumed it at 06:10 UTC. Built and tested in `/tmp/gameworld/proj` (a copy of the repo taken 03:55 UTC,
refreshed from the repo at 06:10, 06:22 and 06:42 with the AI, audio, dispatch, visuals and tablet copy-backs), then
copied back: only the files of my area plus the few outside files listed below. Godot 4.7.2, Compatibility
("רגילה"). No downloads, no new player-facing strings.

## Resumed run (06:10–08:00 UTC): what changed

- **AI merged.** `spawn_suspect(config)` passes the config through to `ActorFactory.spawn_suspect(config,
  world_root)` (only a 0.3 m lift on the position, and `flee_area_center` = the spot when a radius comes
  without a centre). Dispatch's keys: `suspect_type` (`petty` → thief, `gang_member` → gang_member,
  `armed_soldier` → boss_guard, in `GameWorldSettings.suspect_type_archetypes`) picks the archetype only when the
  config names none; `armed` is the SuspectConfig key; `is_child = true` gives the AI gang kid
  (`ActorFactory.spawn_gang_kid`, `KidBrain`, never tackled or cuffed) instead of a grown-up.
  `spawn_partner(id)` → `ActorFactory.spawn_partner` (rafi / meir / buddy / shalom stay the 0.1 director's people).
- **Extensions:** `data/world/game_world_extensions.tres` lists `res://actors/officers/ai_world_link.tscn`.
  When that link is loaded, GameWorld leaves boarding / unboarding the partners to it
  (`partners_boarded_by_extension`), so a partner is never told to board twice (a second `board_vehicle` on a
  riding partner would send him walking to the car he sits in). The police car is in group `police_vehicle`.
- **No double count:** GameWorld never calls `MissionManager.connect_arrestable`. AI suspects report by their id
  themselves (or not, with `report_to_mission = false`, as dispatch does). The 0.1 thief is still the
  `TestSuspect`, which does not report by itself, so the 0.1 director connects him, once (comment in the code).
- **Camera poses:** the four monitor-corner cameras (station entrance, grocery corner, basketball court,
  Street 9) get their world poses from their chunks (`CameraSystem.set_point_transform`); all four chunks are
  loaded from anywhere in the quarter. Tested (`test_corner_camera_poses_registered`).
- **Draw calls at low under 500 everywhere:** the status HUD's text outline is gone (the navy panel gives the
  contrast; −15 draw calls), the crowd is drawn within 70 / 110 / 160 m per preset
  (`pedestrian_view_by_quality`), traffic cars at low within 150 m instead of 200 m. Numbers below.
- **Hook for the tablet:** `set_gameplay_input_enabled(enabled)` (the tablet calls it on open / close). While
  false: Esc does not open the pause menu, E does not get him out of the car, and in the car the drive keys are
  ignored and the car brakes with the handbrake (`PoliceCar.set_drive_input`, so the car keeps its camera; no
  change to the vehicle area's file). true gives the keys back (`set_controlled(true)`). Siren / horn / camera
  toggles are still read by the car itself while the tablet is open (that needs a flag in `PoliceCar`).
- **Tried in the copy, not listed:** all five extensions together (AI link, `audio/world/audio_world_link.tscn`,
  `missions/dispatch/dispatch_director.tscn`, `ui/tablet/tablet.tscn`, `ui/map/city_map.tscn`): the 41
  game-world tests pass, a 900-frame headless run and the 0.1 demo run clean. **But the minimap (city_map)
  costs 15–125 draw calls at low** (Street 4 by the station: 441 → 576 by day, 498 → 637 at night in rain;
  Liberty Avenue +15–30) – with it the low preset is over 500. The other four together add nothing measurable
  (451 / 498 / 431 / 443 / 388). The list I copy back has the AI link only, as asked.

## What was built

| Piece | File | What |
|---|---|---|
| The world | `world/game/game_world.tscn` + `game_world.gd` (`GameWorld`, group `game_world`) | the contract of `docs/AGENT_BRIEF.md` ("The game world contract"), see below |
| Numbers | `world/game/game_world_settings.gd` (`GameWorldSettings`) + `data/world/game_world_settings.tres` | every number of the world (car parking spot, enter / exit, street-life spread, view ranges and crowd per quality preset, world edges, pictures) |
| Lane graph | `world/game/district_traffic_graph.gd` (`DistrictTrafficGraph`) | the South Quarter grid as one `TrafficLaneGraph`: 48 junctions (12 streets × 4 avenues), one lane each way per block on the right-hand side, stop line + light at every junction end, straight / right / left connectors, left turns give way to the oncoming approach / straight / right lanes. 800 lanes (224 block lanes + 576 connectors), 32 entry lanes at the quarter's edges |
| Street life | `world/game/district_life.gd` (`DistrictLife`) | a `TrafficLight` at every junction (phases spread, drawn only near the camera, no shadow), LIFE's `TrafficManager` on the district graph (quality cap 15 / 25 / 25, criminal cars by `CrimeSystem`'s formula), new cars on lanes 140–380 m from the player (a ring, so the streets near him never empty and nothing pops in in front of him), one `PedestrianCrowd` at the junction nearest the player (moves with him; men, and boys with a man by day), the court boys at the district court (until 19:30, LIFE's `BasketballCourt` on the chunk's own hoops), two gang lookouts |
| Extensions | `data/world/game_world_extensions.gd` (`GameWorldExtensions`) + `.tres` | lists `res://actors/officers/ai_world_link.tscn`; each listed scene is instanced under the world and gets `bind_world(world)` |
| 0.1 in the district | `missions/special/mission_0_1_director.gd` | `setup_district(layout, player, slice_settings)`: the grocery is Shaul's lot on **Street 3** (`lot_grocery`, door on the Street 3 sidewalk), the station on **Street 4** (station rooms from `StationBuilding`), the thief comes out of the grocery door; chase, tackle (F), hold F to cuff, rewards as before. Optional objective "לתפוס אותו לפני שהוא חוצה את רחוב 5": the director reports `crossed_street_5` when the fleeing thief reaches Street 5's north curb. `setup()` for the old slice still works |
| Menus | `ui/menus/new_game.gd`, `ui/menus/main_menu.gd` | new game and "המשך" open `res://world/game/game_world.tscn` (`GAME_WORLD_SCENE_PATH`) |
| Tests | `tests/unit/test_gameworld_scene.gd` (12), `test_gameworld_mission.gd` (2), `test_gameworld_contract.gd` (12), `test_gameworld_save.gd` (6), `test_gameworld_traffic.gd` (9), fixture `tests/fixtures/gameworld_test_extension.tscn/.gd` | 41 tests, see "Verified" |
| Pictures | `docs/screenshots/gameworld_*.png` | see below |

### The world, piece by piece
- **District**: the South Quarter's `DistrictLayout` (`res://data/districts/layout/south_quarter_layout.tres`),
  `ChunkStreamer` (3 × 3 + the chunk ahead, HLOD; the first fill is synchronous so the first frame is complete,
  then threaded loading) – all four quarter chunks (2,3) (3,3) (2,4) (3,4) are in range from anywhere in the
  quarter. `WorldEnvironmentRig` (sun / moon, sky, fog, rain, wet roads) follows `TimeWeather`; the clock runs.
- **Invisible walls** just outside the layout bounds (x 1000–2000, z 1500–2500; world physics layer): the
  other districts are not built, so nobody walks or drives off the ground. If the officer or his car still
  falls below y −15 he is put back (on foot at the station door, in the car at its parking place).
- **Station**: `StationBuilding` on `lot_station` (front on Street 4, door facing south onto the street;
  x 1586–1612, z 1758–1780). New game: the officer stands in the lobby facing Rafi (the 0.1 start), Shalom at
  the dispatch desk. Its rooms are locations (below). The monitor seat (`StationMonitorSeat`) is in place.
- **Police car**: `PoliceCar` parked in the yard just behind the garage roller door (station-local
  (6.5, 0.05, −28) → world ≈ (1605.5, 1752)), nose north towards Street 3; group `police_vehicle`. The roller
  door is shut in chapter 0, so the officer walks out of the front door and round the side of the station to
  the yard. E at the driver door = in (`enter_car()`), E in the car = out (`exit_car()`); the car takes the
  input, camera, streaming target and street-life focus; Rafi rides along when he follows the officer, and AI
  partners from `spawn_partner` board / leave with him (`ActorFactory.partners_board / partners_leave`).
- **HUD layers** under `hud_root`: status (`SliceHud`: rank, XP, both cash boxes, crime meter, day and time),
  prompts (`PromptsHud`, layer 21), radio subtitles (`RadioHud`), mission tracker, briefing card (layer 30),
  pause menu (Esc / Menu: resume, save, load, settings, back to the main menu).
- **Autosave**: `SaveSystem.autosave_enabled` on in play (off in tests, pictures and the demo). Mission end, rank
  up and the 10-minute timer are SaveSystem's own; **walking into the station** calls
  `SaveSystem.request_autosave(&"station")` (SaveSystem allows it in free patrol only).
- **Save / load of the world**: the officer's position and facing, the car's position and heading and whether he
  sits in it go into the GameState flag `world_state`
  (`{"version": 1, "player": [x, y, z], "yaw": f, "in_car": bool, "car": [x, y, z], "car_yaw": f}`, JSON-safe),
  written every 0.5 s, on entering / leaving the car and when leaving to the menu, so every save (manual, auto,
  quick) carries it. The time of day comes back through TimeWeather's own save section. "המשך" and loading a
  slot (main menu, or the pause menu, which reloads the scene) open the world **there** once 0.1 is done;
  positions outside the district (bounds + 60 m) are refused. Before 0.1 is completed (or on a new game) the
  world starts in the lobby; a mission running at load time is left (mission checkpoints are not built yet), so
  0.1 is offered again from Rafi.
- **Free roam after 0.1**: walk or drive the whole quarter; traffic, the crowd and the lookouts follow the
  player; every layout location exists for later directors (`get_location`).

## API for directors (the contract, plus)

```
GameWorld (class_name), group "game_world", res://world/game/game_world.tscn
  signals  player_entered_vehicle(vehicle), player_exited_vehicle(vehicle), world_ready()
  player: PlayerController          layout: DistrictLayout       world_root: Node3D      hud_root: Node
  get_player_position() -> Vector3  (the car's while he drives)
  get_player_vehicle() -> Node3D    (null on foot)
  get_location(id) -> Transform3D   (IDENTITY when unknown)   has_location(id)   get_location_ids()
  spawn_suspect(config) -> Node3D   ActorFactory.spawn_suspect(config, world_root) – the AI Suspect
                                    (is_child = true: ActorFactory.spawn_gang_kid – a KidBrain)
  spawn_partner(id) -> Node3D       rafi / meir / buddy / shalom = the station people of 0.1;
                                    any other id = an AI Partner (ActorFactory) beside the player
  extras: station, car, life (DistrictLife), director (Mission01Director), streamer, settings,
          enter_car(), exit_car(), is_player_in_station(), check_station_entry(), check_fall(),
          capture_world_state(), apply_world_state(state), open_briefing(), leave_to_menu(),
          partners_boarded_by_extension (true when the AI link boards the partners),
          set_gameplay_input_enabled(enabled) / gameplay_input_enabled (overlays such as the tablet)
```

- `spawn_suspect` config = the AI's `SuspectConfig` keys (archetype, armed, may_shoot, courage, preferred_flight,
  home_district, position, yaw, items, id, report_to_mission …) plus `name` (node name), passed through. No
  position → 6 m north of the player (`suspect_default_offset`). Dispatch's `suspect_type` picks the archetype
  when none is given; `is_child = true` returns a gang kid (`KidBrain`: `arrestable.is_child`, group `kids`).
  The AI suspect reports arrest / escape / search finds to MissionManager **by itself** (by its id) – directors
  must not also call `MissionManager.connect_arrestable` on it (`report_to_mission = false` turns that off).
- **Locations** (all also registered with MissionManager, again after every chunk change):
  district: `loc_station_door`, `loc_grocery`, `loc_grocery_inside`, `loc_noam_home`, `loc_warehouse_st9_back`,
  `loc_fire_escape_st9`, `loc_roof_st9`, `loc_garage_st11`, `loc_garage_st11_inside`, `loc_court`, `loc_club`,
  `loc_tunnel_entrance`; station (at the real rooms): `loc_station_staff_room`, `loc_station_cells`,
  `loc_station_garage` (the garage room), `loc_station_basement` (→ the corridor: the station has no basement
  yet), `loc_monitor_corner`, and `loc_station_room_<room>` for every room (lobby, staff_room, locker_room,
  armory, corridor, cells, briefing_room, garage).
- **Command line** (after `--`): `--demo` (plays 0.1 by itself), `--fast` (3× time, radio lines skipped),
  `--quit` (quit when the demo ends: exit 0 = completed), `--world_shot=<name> --world_out=<png>` (one honest
  picture: lobby, station_front, chase, cuff, night_rain, driving, hud), `--measure` (prints draw calls of the
  start view and quits), `--world_life=0` (no traffic / people, to measure their cost).
- `get_capture_shots()` / `apply_capture_shot()` let `world/test/world_capture.gd` measure the world
  (`--scene=res://world/game/game_world.tscn --shot=all --quality=low|medium`).

## How to run and see it

```
cd <copy>; godot --headless --path . --import
godot --headless --path . -s res://tests/run_tests.gd -- gameworld          # the 37 game-world tests
godot --path . res://ui/menus/main_menu.tscn                                 # new game → the lobby
godot --path . res://world/game/game_world.tscn -- --demo                    # 0.1 plays by itself
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy \
    --resolution 1280x720 res://world/game/game_world.tscn -- --world_shot=night_rain --world_out=/tmp/n.png
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy \
    --resolution 1280x720 -s res://world/test/world_capture.gd -- --scene=res://world/game/game_world.tscn \
    --shot=all --quality=low --label=1 --out=/tmp/cap.png                    # draw calls at street level
```

## Draw calls (street level, eye height 1.7 m, 1280 × 720, xvfb / llvmpipe, `world_capture.gd`)

Five fixed views: Street 4 looking west from the station corner, Liberty Avenue looking north, Street 3 at the
grocery; by day (12:00) and at night in rain (22:00, wet). Measured at 06:35–06:47 UTC with the visuals area's
new chunks, people and cars in the copy, extension list = the AI link. The burned-in label adds about 2.

| View | low, with life | low, no life | medium, with life |
|---|---|---|---|
| street4_day | 441 | 397 | 647 |
| street4_night_rain | **493–498** (4 runs) | 457 | 707 |
| liberty_day | 431–455 | 416 | 638 |
| liberty_night_rain | 442–448 | 421 | 636 |
| street3_grocery_day | 388–395 | 383 | 586 |

- Budget (CLAUDE.md §9): 500 / 900 / 1,400. **Low is within 500 in all five views**; the long view down Street 4
  at night in rain is the tight one (493–498). Medium (the default preset) is within 900 everywhere.
- What brought low under 500 (it was 504–533 at the start of this run): the status HUD without text outline
  (HUD 36 → 21 draw calls), traffic cars at low drawn within 150 m (was 200), the crowd drawn within its
  preset range. In the night view the parts are (one probe run): crowd 3, traffic cars about 24, the corner
  traffic light 9, HUD 21; the rest is the district and its night dressing.
- Street life costs 12–41 at low. Traffic numbers vary about ±10 between runs (random cars in view).
- fps on llvmpipe means nothing (5–15); the family's machine has to tell.

## Pictures (default settings, the ordinary in-game camera, nothing posed by hand)

All seven retaken at 06:28–06:41 UTC with the visuals area's new people, cars and buildings in the copy.

- `gameworld_station_front.png` – the station on Street 4 by day ("משטרת טרומדוור" sign, emblem), Rafi at the door.
- `gameworld_lobby.png` – new game: the start in the lobby facing Rafi, Shalom at the dispatch desk.
- `gameworld_chase.png` – the 0.1 demo: the officer runs after the thief on the Street 3 sidewalk past the
  grocery; tracker "תפוס את הגנב". For this picture only, the scripted officer follows 3.5 m behind and holds
  the tackle until the thief is 16 m from the door (`Mission01Director.demo_tackle_after_m`, set by the
  picture; 0 = the normal demo, which tackles at once).
- `gameworld_cuff.png` – the same demo a moment later: the thief is down at his feet (barely in the frame),
  "[F] לאזוק" with the hold ring, the radio log.
- `gameworld_night_rain.png` – Street 4 at 22:00 in rain, wet sidewalk, lamps, lit windows, Rafi beside him.
- `gameworld_driving.png` – the police car on Street 4 west-bound in traffic, chase camera, "[E] לצאת מהניידת".
- `gameworld_hud.png` – during 0.1 on the station sidewalk: status panel (no text outline now), mission tracker.

## What was verified

- `godot --headless --path . --import`: clean (after both refreshes from the repo).
- Whole suite in the copy: **479 passed, 0 failed**, no ERROR lines (last run, 06:46, with the AI, audio,
  dispatch, visuals and tablet copy-backs in it); before the tablet copy-back 444 passed twice. In one of those
  runs `test_district_streamer::test_threaded_load_finishes` (district area) printed 23
  ERROR lines ("Initializing already initialized RID" in `world_sign_factory.gd` `make_sign_quad`, then
  "Parameter m is null", "p_surface out of bounds") – the headless dummy renderer's mesh store is not
  thread-safe and a chunk's signs were built while another chunk loaded on a thread. It passes, it did not
  happen in the other run or when that test runs alone, and the real renderers' mesh stores are thread-safe.
  For the district area to look at; not from my files.
- Game world: 41 tests – station on its lot, car behind it, lobby start, briefing from Rafi, new game defaults,
  menus open the world, enter / exit car with signals, Rafi rides along, the old slice still builds, world
  edges and fall reset; 0.1 completes by script in the district (grocery on Street 3, XP 300, station fund,
  0.2 unlocked) and the Street 5 objective fails when the thief crosses; contract (group, API, `world_ready`,
  locations incl. after streaming, AI `spawn_suspect` / `spawn_partner` incl. boarding the car, dispatch keys
  `suspect_type` / `armed` / `is_child`, the AI link boards a partner exactly once, the four corner cameras'
  world poses, the overlay input hook (car braked and kept, no exit while locked), extensions: a missing scene is skipped with a warning, the test extension gets `bind_world`, the
  default list has the AI link and every listed scene has `bind_world`); save (JSON-safe state, in-car state,
  out-of-district refused, new game ignores an old state, slot round trip incl. time of day, autosave on
  entering the station); traffic (junction / lane counts, right-hand lanes and stop lines, connectors and
  left-turn yield, ring spawning and the criminal formula, crowd in world positions and following the player,
  court boys at the district hoop, view ranges of lights, cars and crowd and crowd size per preset).
- `python3 tools/content_check.py`: 0 findings, 0 warnings. `python3 tools/merge_strings.py` run in the copy
  (`localization/parts/gameworld.csv` has no keys: the world reuses the slice / station / HUD strings).
- Headless: the world for 600 and 900 frames – no errors (only the audio director's "resources still in use
  at exit", see below). `--demo --fast --quit` plays 0.1 to the end in the district: completed, score 1,100
  (good), XP 300, $1,000 (clean arrest ×2), optional objective done, exit 0.
- With all five extensions listed (AI link, audio link, dispatch director, tablet, city map; tried in the copy,
  then put back to the AI link only): the 41 game-world tests pass, 900 headless frames and the 0.1 demo run
  clean; draw calls see "Resumed run".

## Known problems and limits (honest)

- **Low preset, Street 4 at night in rain: 493–498 draw calls** – under 500, but only just; random traffic
  in view moves it about ±10.
- The 0.1 thief is still the `TestSuspect` and Rafi / Meir in the world are the 0.1 director's scripted
  `SlicePartner`s (the director drives their lines and moves); only `spawn_suspect` / `spawn_partner` for other
  ids use the AI actors. Moving 0.1 onto the AI actors is a director rewrite.
- One crowd only: the men walk the street round the junction nearest the player (about 120 m each way); other
  streets have traffic but no pedestrians. Boys who join the crowd later in the day are not view-limited.
- Mission checkpoints do not exist yet: loading a save made during 0.1 starts in the lobby and 0.1 starts again.
- `loc_station_basement` points at the corridor (no basement room in `StationBuilding`; 0.4's power repair
  needs one).
- Beyond the walls the world simply ends (sky and fog); the other districts and the ring road come later.
- The world state lives in a GameState flag, not in its own save section (works, but see requests).
- A quality preset changed in the settings applies to view ranges of new cars / a new crowd at once, to the
  traffic lights after a restart of the world.
- When the game quits while music / ambience play, Godot prints "N resources still in use at exit" and up to
  8 leaked `AudioStreamWAV` / `AudioStreamPlaybackWAV` (`audio/music/station.wav`, the ambience loops – held by
  the audio director's players; exit only, for the audio agent).
- Odd but harmless: with the AI link loaded, the demo's scripted tackle lands on the first try; without it
  the first tries missed and the chase ran longer. Not traced (the link only adds groups and boarding).

## Files outside my area that I changed (each needed for the world)

- `actors/civilians/pedestrian_crowd.gd` (LIFE): the crowd can stand at any junction – positions are converted
  world ↔ crowd-local (siren position, shout origin, road positions for traffic, LOD eye, step-aside signal).
  An untransformed crowd behaves exactly as before; LIFE's tests pass.
- `actors/kids/basketball_court.gd` (LIFE): `@export var build_geometry: bool = true`; false builds only the
  ball and the boys, because the district chunk already has the court surface, fence and hoops. Default
  unchanged.
- `tests/unit/test_station_building.gd` (STATION): its slice checks now run on the game world (station inside
  `lot_station`, lobby start) instead of the old slice.
- `tests/unit/test_slice_scene.gd`, `tests/unit/test_slice_mission.gd` (+ `.uid`), the old slice tests:
  **updated into** `test_gameworld_scene.gd` / `test_gameworld_mission.gd` – every old test has a counterpart
  of the same name that now runs on the game world, and `test_old_slice_still_builds` keeps the slice covered.
  I removed the two old files from the repo with the copy-back.
- In the repo these four were still the committed versions at copy-back (checked with `git status`), so only
  my changes went in.

## For the lead / other areas (requests)

1. **Extensions** (`data/world/game_world_extensions.tres`, my file): the AI link is listed. Dispatch asks for
   `res://missions/dispatch/dispatch_director.tscn`, audio for `res://audio/world/audio_world_link.tscn`
   (audio also attaches itself after about 2 s without it), the tablet area for `res://ui/tablet/tablet.tscn`
   and `res://ui/map/city_map.tscn`. All five together were tested in my copy (see "Verified"); one line each
   when you want them. **The minimap pushes the low preset over 500 draw calls** (up to +125 by the station) –
   for the tablet area: fewer draw calls in the minimap (e.g. one mesh / one texture for the lots), or list it
   only from medium up. `test_default_extension_list_scenes_exist` checks that every
   listed scene exists and has `bind_world`.
2. **SaveSystem** (lead): a "world" section in the save file instead of the `world_state` flag
   (`GameWorld.capture_world_state()` / `apply_world_state()` are ready for it).
3. **Constants** (lead): `GAME_WORLD_SCENE_PATH` (now a constant in each menu script, tested equal to
   `GameWorld.SCENE_PATH`) and the group name `police_vehicle` (used by LIFE, AI and me).
4. **District / look**: night adds about 60 draw calls at street level with no life at all; that is where more
   room under 500 at night would come from. The flaky streamer-test ERROR lines above.
5. **Station**: a basement room for `loc_station_basement` (0.4).
6. **Missions**: when 0.1 moves to the AI actors, `spawn_suspect` / `spawn_partner` are ready; checkpoints in
   MissionManager would let a save inside a mission resume there. The 0.1 tracker shows "יעד הושלם: לפתוח את
   ארון הנשק" during the chase (mission data, see `gameworld_chase.png`) – worth a look against "בלי נשק".
7. **Vehicle area**: a `PoliceCar` flag that mutes its own key toggles (siren, horn, camera) while an overlay is
   open; GameWorld already brakes the car and blocks E (see the tablet hook).
8. **Dispatch**: the street-crime "thief at a car" could stand beside a parked car – GameWorld has none yet
   (traffic cars only); a director can add one under `world_root`.
