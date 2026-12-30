# Station management and investigation (hand-off)

Everything here runs in `res://world/game/game_world.tscn` with the real keys. Two autoloads hold the data
(`StationOps`, `CaseFiles`), `StationLink` (a GameWorld extension, `data/world/game_world_extensions.tres`) puts it in
the world, `ui/station/` holds the screens. Prices stay in `EconomySystem`.

## What exists
- **Terminals** (E, `world/station/station_terminals.gd`): armory, wardrobe, office (rooms, books, mood, academy's folder),
  evidence board, notes, booking desk, trophies, cells, camp bed, lab, briefing (missions, archive), garage, dealer. They
  open after 0.4 (wardrobe, bed and notes before). Mouse, keys and pad (A / B / d-pad).
- **Rooms** (`core/station/station_rooms.gd`, `data/station/rooms.json`): build time, effects, `RankPerks`.
- **Fleet**: delivery, four yard places, levels, paint, sirens, repair 10 % a stage (`vehicle_link.gd` puts it on the car).
- **Books**: receipts, day / week / 28 days, forecast, Sunday report, debt -> mood; one-way donations.
- **Arrest pipeline**: handcuffs -> car / van / unit -> bench -> booking (photo, prints, items, charge) -> cell (visible
  man) -> Davies next morning (charged or bail by evidence).
- **Investigation**: 65 evidence definitions, lab, board with red threads for five bosses, strength 80 = warrant,
  interrogation (16 named suspects + 2 generic), witnesses by trust, Jimmy (22:00-02:00), spy network, rumours, trains.
- **Cameras**: camera room (rank 12): a day back, plates, follow a man or a car from camera to camera, watching officer
  (Y / N), crews that install and repair, clips as evidence, all 42 points, pages 6 + 3 pinned, tablet tab under 20 km/h.
- **Presentation**: ceremony when he walks in after a promotion, chapter cards, toasts, district-clean event.
- **Neighbourhoods** (`world/neighbourhood/`): tags, shutters, lamps, things of the street and the number of people follow
  the crime level; only out of sight or at 06:00. 30 hot spots, trust tips (50+) and calls about cars (75+).
- **Tablet**: 17 tabs with badges, questions, receipts, settings. `officers` stays with the officers agent.

## For mission authors
```gdscript
# Evidence. Ids: data/cases/evidence.json ("defs"); story_X_Y comes by itself when mission m_X_Y is completed.
CaseFiles.add_evidence(&"ledger", {"district": 1, "quality": 80, "place_key": "MY_PLACE"})
CaseFiles.get_case_strength(&"snake")            # 80 = warrant; signal: CaseFiles.board.warrant_granted(case, warrant)

# Interrogation: a named suspect of interrogations.json, or the mission's own row (same fields).
CaseFiles.request_interrogation(&"eddie")
CaseFiles.request_interrogation(&"my_man", {"case": "baron", "temper": "tough", "pressure": 20, "trust": 10,
    "name_key": "MY_NAME", "role_key": "MY_ROLE", "hello_key": "MY_HELLO", "confess_key": "MY_CONFESS",
    "coop_key": "MY_COOP", "lead_key": "MY_LEAD", "lead_spot": "", "deal": false, "right_hand": false,
    "statements": [{"id": "s1", "text_key": "MY_SAYS_1", "against": ["clip", "ledger"]}]})
CaseFiles.interrogation_finished.connect(func(id: StringName, outcome: StringName) -> void: pass)  # Interrogation.OUTCOME_*

# Witnesses. scene = the truth (indexes of data/cases/witnesses.json lists): color, direction, vehicle, plate.
var link: StationLink = get_tree().get_first_node_in_group(StationLink.GROUP)
link.field.add_witness(at, 0, 77, {"color": 2, "plate": "4KTM518"}, scene_position, {"force_talk": true, "stay_s": 600.0})
link.field.add_scene(at, 0, {}, true)            # one or two men who saw it
link.field.drop_box(at, &"weapon", 0)            # evidence on the ground, E picks it up
CaseFiles.request_witness_talk(0, 77, {}, false, true)   # opens the talk at once

# Who a man is when he is arrested (spawn config of GameWorld.spawn_suspect).
{"arrest_info": {"name_key": "MY_NAME", "charges": ["theft"], "items": ["wallet"], "interrogation": "eddie",
    "important": true, "evidence": ["ledger"]}}

# Messages (tablet). Senders: graves, mayor, father, davies, gavriel, academy ... Story ones: data/station/messages.json
StationOps.inbox.post(&"graves", "MY_SUBJECT", "MY_BODY", {"name": "..."})

# Cameras. A mission's cameras (`used_by_missions` in camera_points.tres, `cameras_granted` in its data) come free by
# themselves when it starts; this call gives them earlier. Then: an own scene on the recording.
CameraSystem.grant_mission_cameras(&"m_2_2")
CameraSystem.recorder.plant_scene(&"diner_van", &"cam_id", StationData.hours_at(12, 21.5), [
    {"kind": &"car", "plate": "4KTM518", "lane": 0, "stop_s": 12.0}], "MY_MARK", true)
CameraSystem.recorder.scene_seen.connect(func(scene_id: StringName, camera_id: StringName) -> void: pass)
CameraSystem.clip_saved.connect(...)             # clip["scene"] names the planted scene when it is in the picture

# Screens: now, or as soon as nothing else is open. open_tablet(tab id) for the tablet.
link.open_screen(&"board"); link.queue_screen(&"interrogation", {"talk": talk, "record_id": 0}); link.open_tablet(&"missions")
```
New rows of any table go into `tools/station/*.py` and `tools/station/ui_text.txt`, then `bash tools/station/rebuild.sh`.

## For other areas
- Landmarks: `station.set_room_built(room_id, true)`, `get_terminal_point(id) -> Vector3` (local, INF = none) and
  `has_terminal_furniture(id)` are used when they exist; without them simple furniture is built here.
- Combat: `world/station/combat_bridge.gd` listens to `CombatBus` / `EvidenceLog` when they exist.
- Cars: `StationOps.fleet` keeps levels and paint by vehicle type; `vehicle_link.gd` applies them to the player's car.
- City: `NeighbourhoodRules.get_share(&"lamps" | &"shops" | &"graffiti", crime)` is the table of the plan. Chunks with
  `data` (cooked) keep their own walls, shops and lamps; the things of the street are added on top.
- Officers: the watcher takes a man from `OfficerForce.shared()` when it exists; `CameraCrew.send(camera_id)` sends a crew.

## How to run
```
godot --headless --path . -s res://tests/run_tests.gd -- station        # also: case_files camera neighbourhood tablet
godot --headless --fixed-fps 30 --path . -s res://tests/play/run_station.gd     # play-throughs with key events
xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/play/station_preview.tscn -- --screens=board,lab --out=/tmp/shots
xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/play/station_world_preview.tscn -- --shots=lobby,street-85,perf-85 --out=/tmp/shots
```
