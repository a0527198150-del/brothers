# Hand-off: station (the enterable police station of the South Quarter)

The rest of the building (basement, upper storeys, roof, yard, shop rooms) came later: see `landmarks.md`.

Author: station agent, 2026-12-13. Godot 4.7.2, Compatibility. Built and tested in `/tmp/station/proj` (a copy);
only the files below were copied back. Nothing committed.

## What was built

| Area | Files | What it does |
|---|---|---|
| Station building | `world/landmarks/station_building.gd` (`StationBuilding`, Node3D) | The red-brick station of `PoliceStationBuilder` (arch, sign "משטרת טרומדוור", emblem, green lamps, roof mast) with the doorway left open, and a real ground floor behind it, built in code from the world kit (`WorldMeshBuilder`): **lobby** with the front counter (bell, papers), visitors' bench, notice board, clock; **Shalom's dispatch desk** with the radio set (LEDs, microphone, papers) and his chair; the **monitor corner** right next to it: a 3 × 3 wall of screens on the lobby's west wall, a low desk with a keyboard and the chair; **staff room** (table, 4 chairs, empty cork board, 3 civilian-clothes lockers, coffee corner); **locker room** (7 lockers, bench) with the **armory** behind bars (barred door swung open) and the **weapons locker** inside (doors open, empty racks, a paper note); **corridor**; **holding cells** (two cells behind bars, concrete benches, guard desk, key board); **briefing room** (door closed, "סגור" note – it is a room bought later, partD: $6,000, rank 5); **garage** (concrete, workbench, tool board, tyres, oil drums, oil stain, yellow line) with the **rear roller door** to the lot (stuck shut in chapter 0, slats inside and out, solid). Door signs (Label3D, `tr()`), a ceiling slab that shades the rooms from the sun. Collision: simple boxes on `PHYSICS_LAYER_WORLD` (floor body, a ramp over the front steps, solid facade blocks, every wall piece, counter, desks, lockers, bars, cells, drums). |
| Run-down flag | same + `world/landmarks/station_materials.gd` (`StationMaterials`) | `run_down` (chapter 0, default true) / `set_run_down(false)` later: 5 dim interior lights (energy 0.55 → 1.25), 7 extra ceiling tubes dead (grey) → lit, boxes / papers / a fallen chair visible → hidden, wall paint with peeling patches and stains and dirty floor tiles (`wear` 1.0 → 0.12). Materials: two small spatial shaders inside the script (painted walls with a dark lower band, peeling and stains; linoleum tiles with grout and dirt – Compatibility-safe, no textures but the world noise), the rest StandardMaterial3D. `StationMaterials.commit()` = `WorldMeshBuilder.commit_instance()` with `st_*` materials (and the world's for other keys). |
| Monitor corner | `world/landmarks/station_monitor_seat.gd` (`StationMonitorSeat`) | E at the chair (`StationBuilding.monitor_seat`, Interactable) → when `EconomySystem.owns(CameraSystem.settings.monitor_corner_item_id)` (handed out at the end of 0.4, cameras handoff) it adds a CanvasLayer (40) with `ui/monitors/monitor_wall.tscn` as the scene's last child, calls `wall.open()`, turns `player.input_enabled` off and frees the mouse; on the wall's `stood_up` it restores the player's input and captures the mouse again. Before 0.4: dark screens, a "לא מחובר" note on them, the chair's prompt says "המסכים עוד לא מחוברים", E only emits `blocked`. The unlock state is polled every 0.5 s (screens light up after 0.4 without a reload). Esc: `blocks_pause()` is true while the wall is open and for 2 frames after it closed, so the scene's pause handler leaves Esc to the wall (`wall_stand`). |
| PoliceStationBuilder (WORLD's file, extended carefully) | `world/landmarks/police_station.gd` | **One optional parameter**: `build(node_name, open_entrance := false)` → `_entrance(..., open_entrance)`. With `true` the door leaves quad and the two door glass panes are not drawn (the arch, fanlight, transom bar, recess floor and steps stay). Default `false` = exactly the old closed facade, so the corner preview and other users are unchanged. |
| Slice integration (taken over from the slice agent) | `world/slice/slice_main.gd`, `world/slice/slice_partner.gd`, `missions/special/mission_0_1_director.gd` | `SliceMain._build_station()`: the station stands on the north-west corner of Street 4 and Liberty Avenue (front on Street 4, corner side on the avenue, `rotation.y = PI`); `SliceMain.clear_plot(street, rect)` removes the stage-0 street's buildings whose occluder box overlaps the plot (meshes, `OccluderInstance3D`s and their collision boxes – the corner building and its neighbour). `Mission01Director.station` (set before `setup`): the three tour locations are the real rooms (`staff_room`, `cells`, `garage` room points), the weapons locker is the armory's, the people stand in their rooms (Rafi in the lobby facing the officer, Meir in the staff room, Buddy in the garage, **Shalom** behind his dispatch desk – no talk point in 0.1, name "שלום (מוקד)"), the big stand-in "התחנה" label is not built, and the **player starts inside the lobby facing Rafi** (`StationBuilding.get_player_start()`). Without a station (`station == null`) the director still builds the old sidewalk spots. `SlicePartner`: new `name_key` export (label text), names are depth-tested now (no names through the station walls) and hidden when the camera is closer than 3.5 m. Screenshot modes `--shot=station_lobby|station_monitors|station_exterior` (fixed eye-level camera + the graphics-level label). |
| Pause menu (menus agent's hand-off, done as the slice owner) | `world/slice/slice_main.gd` | `ui/menus/pause_menu.tscn` instanced in the slice exactly as `docs/handoff/menus.md` says (`handle_pause_action = false`, `quit_to_menu_requested` → `leave_to_menu`). Esc (mouse free or in the car) now opens the pause menu instead of going straight to the main menu; Esc is ignored by the slice while the pause menu is open (it closes itself) and while sitting at the monitor wall (`blocks_pause()`, Esc = stand up). |
| Strings | `localization/parts/station.csv` | 12 keys `STATION_*` (prompts, "לא מחובר", room signs, "סגור", "מוקד", the screenshot label). |
| Tests | `tests/unit/test_station_building.gd` (9) | See "Verified". |
| Screenshots | `docs/screenshots/station_lobby.png`, `station_monitors.png`, `station_exterior.png` | xvfb, llvmpipe, 1280×720, label "רגילה · Compatibility · נמוך". |

Local frame (as `PoliceStationBuilder`): front at z = 0 facing +Z, x from −13 to 13, back at z = −22, floor y = 0.48
(top of the steps), ceiling 3.9. Rooms: front z 0…−7.6 (staff room x < −5 | lobby | locker room + armory x > 5),
corridor −7.6…−10, back z −10…−22 (cells x < −6 | briefing room −6…0 | garage x > 0). `ROOM_POINTS` / `SPOTS` in the
script hold the points; `get_room_point(id)`, `get_spot(id)`, `get_player_start()`, `get_footprint_world()`,
`get_lobby_view()` / `get_monitor_view()` / `get_exterior_view()` (camera poses), `set_run_down(b)`,
`set_monitors_unlocked(b)`, `monitor_seat`, `weapons_locker`, `lights`, signal `monitor_seat_used(unlocked)`.

## How to run

```bash
# in a copy of the repo, strings merged first
python3 tools/merge_strings.py && godot --headless --path . --import
godot --path . res://world/slice/slice_main.tscn            # starts in the lobby facing Rafi
godot --headless --path . --audio-driver Dummy res://world/slice/slice_main.tscn -- --demo --fast --quit
godot --headless --path . -s res://tests/run_tests.gd -- station
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy \
  --resolution 1280x720 res://world/slice/slice_main.tscn -- --shot=station_lobby --out=/abs/station_lobby.png
#   --shot=station_lobby | station_monitors (staged as after 0.4: corner handed out, officer by the chair) | station_exterior
```

## Verified (in `/tmp/station/proj`, strings merged)

| Check | Result |
|---|---|
| `godot --headless --path . --import` | clean (no errors, no warnings) |
| `... -s res://tests/run_tests.gd -- station` | 9 station tests pass (+ the Esc test: Esc at the open wall does not open the pause menu and keeps the tree running; after standing up Esc opens the pause menu, closing it resumes the tree): builds (exterior sign + emblem, interior, furniture, > 20 collision boxes, 5 lights without shadows, ≤ 60 mesh surfaces, room points on the floor); chair and locker are interactables, chair next to the screens; run-down flag (brighter lights, no clutter, and back); **locked chair**: "not connected" prompt + note, E emits `blocked`, wall stays closed, player keeps control; **unlocked chair** (0.4 done + `CameraSystem.claim_monitor_corner()`): E opens the wall, player input off, `blocks_pause()`, closing gives control back; slice: no street building left on the plot, player starts in the lobby facing Rafi, staff room and garage inside the station, 0.1 uses the armory's locker, no stand-in label; the officer stands on the lobby floor after 30 physics frames; **mission 0.1 demo completes inside the station**. |
| Full suite `godot --headless --path . -s res://tests/run_tests.gd` | **246 passed, 0 failed** at 01:14 UTC with the menus agent's new files (pause / save / settings) copied in and all parts merged (232 before the pause-menu step); only the other areas' expected warnings (missing.wav, m_9_9, no_such_dialogue) |
| `godot --headless ... res://world/slice/slice_main.tscn -- --demo --fast --quit` | `SLICE_DEMO COMPLETED` score 1100, good, 300 XP, $1,000, clean; exit 0; no other output |
| `python3 tools/content_check.py` | my files: 0 findings. With the menus agent's files present there is 1 finding in `docs/handoff/menus.md` line 104 (their verification row quotes the flagged word) – not mine, left for the lead / menus agent |
| Screenshots (looked at, fixed: wall stains toned down, name tags no longer through walls / giant up close, screen glow darker, label placement) | lobby: the officer and Rafi by the counter, Shalom behind the dispatch desk with the radio, the dark monitor wall with "לא מחובר", tubes, peeling paint, boxes; monitors: the officer by the chair, 3 × 3 screens lit (after 0.4), the radio set with LEDs; exterior: brick facade, sign, emblem, open arched doorway with the lit lobby and people inside, green lamps, steps. |

## Changes outside my listed files (please review)

- `world/landmarks/police_station.gd` (WORLD): the optional `open_entrance` parameter only (see table). Default unchanged.
- `tests/unit/test_slice_scene.gd` (slice agent's test): one assertion changed from "player starts by the grocery"
  to "player starts in the station lobby" – the start moved by this task; without it the suite would fail.

## Budget / performance

- Station meshes: Exterior (PoliceStationBuilder, as before) + Interior + Furniture + Clutter + 3 tube meshes + 2 screen
  meshes (one hidden); about 40 visible mesh surfaces plus 9 door-sign labels (test limit 60 surfaces), i.e. well under the 500 draw calls of the
  "רגילה" level together with the street (the stage-0 street itself was measured around 300–400 by the world agent).
- 5 OmniLights, no shadows, range 7.5 m (CLAUDE.md §9: max 8 point lights near the camera; outdoors the street's
  lamp pool adds up to 7 at night – near the station front both can be in range, see problems).
- Not measured on a GPU (llvmpipe only).

## For the lead

1. Merge strings (`python3 tools/merge_strings.py`, 12 keys, no conflicts).
2. No new autoloads, input actions or project settings.
3. Later restoration: call `station.set_run_down(false)` when the station is fixed up (e.g. after 0.4 "electricity
   repaired", or per bought room) – it is one flag now; per-room states would be the next step.
4. When the real South Quarter generator places the station, it can instance `StationBuilding` the same way and skip
   building a block on that plot (then `clear_plot` is not needed). Point `CameraSystem.set_point_transform(&"south_station_entrance", ...)` at the station's front.

## Known problems / not done

- The chair opens the UI wall, but the 3D screens in the room show no picture (by design: only one live camera render;
  the room screens are emissive quads). A cheap idea later: show the wall's last stills as textures.
- No sliding doors: doorways are open, the briefing-room door is a closed slab, the roller door is shut (no lot behind
  it in the stage-0 street).
- Only the ground floor; the upper floors are the facade only (no stairs).
- Outdoors at night, the station's 5 interior lights plus the street lamp pool may exceed 8 lights on the big street
  meshes near the station front (Compatibility per-object light limit) – not seen in the screenshots, not measured.
- The sun's ambient (sky) light still reaches the rooms (no occlusion of ambient in Compatibility), so "dim" is
  moderate; the roof/ceiling shades the direct sun only while sun shadows are on (they are on at every level).
- Rafi follows the officer from the start (he may walk a little when the officer moves); the 0.1 tour markers are
  rings on the room floors; their light beams end at the ceiling.
- The briefing text of 0.1 still talks about the grocery on Street 3 (mission content, not changed).
