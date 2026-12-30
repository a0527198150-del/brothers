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
- **The player's body** (`core/station/player_form.gd`, `world/station/player_condition.gd`): stamina 100 in a sprint (partE
  3.5), energy from sleep (camp bed 70, flat 100), an hour in the gym, `RankPerks` stamina and toughness; thin bar.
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
- **Landmarks**: `station.set_room_built(room_id, true)`, `get_terminal_point(id) -> Vector3` (station's frame, INF = none)
  and `has_terminal_furniture(id)` are used when they exist; without them simple furniture is built here.
- **Cars**: `world/station/fleet_bridge.gd` joins the yard's books with `VehicleFleet` (group "vehicle_fleet"): bought and
  private cars stand in the yard, upgrades, paint, number, dents, repairs, workshop time. The garage screen here is the UI
  and takes the money; `VehicleFleet.buy_upgrade / repair` are not called. Checked in a scratch merge with w/cars.
- **Combat**: `world/station/combat_bridge.gd` listens to `CombatBus` / `EvidenceLog` when they exist.
- **Officers**: `StationCells` should ask this area: used = `StationOps.booking.get_in_stage(BookingOffice.STAGE_CELL).size()`, places =
  `StationOps.rooms.get_cell_capacity()`; `ArrestFlow` already opens the record of every arrested `Suspect`, so `add()` must
  not open another. Useful numbers: `rooms.get_injury_factor()`, `get_training_kinds()`, `get_response_factor(district)`,
  `get_radio_range_m()`, `StationOps.mood.mood_shifted(delta, reason)`. `StationOps.camera_crew` sends camera crews.
- **City**: `NeighbourhoodRules.get_share(&"lamps" | &"shops" | &"graffiti", crime)` is the plan's table. Chunks with `data`
  (cooked) keep their own walls, shops and lamps; the things of the street are added on top. `DistrictLife.people_factor`.
- **Rank perks waiting for their owner**: `RankPerks.get_factor(id)` for `reload` (combat), `motorcycle_stability` (cars),
  `boat_handling` (marine), `k9_search`, `special_response` (officers). Rank 17 (marks from the helicopter reach every unit)
  and 18 (an event shows on the map half a minute early) belong to marine and dispatch; the ceremony promises them.

## Merging
`git merge-tree` against the other branches conflicts only in: `strings.csv` / `.translation` (take either, then
`python3 tools/merge_strings.py` and `--import`), `game_world_extensions.tres` (union of the lists), `human_model.gd` (union: poses
SIT_CELL, SIT_TALK, group "human_models"), `new_game.gd` (union of resets), `district_life.gd` and `city_map_view.gd` (two
small hooks: `people_factor`, `MapLayers`), `test_economy_system.gd` (number of shop items).

## How to run
```
godot --headless --path . -s res://tests/run_tests.gd -- station        # also: case_files camera neighbourhood tablet
godot --headless --fixed-fps 30 --path . -s res://tests/play/run_station.gd     # play-throughs with key events
xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/play/station_preview.tscn -- --screens=board,lab --out=/tmp/shots
xvfb-run -a godot --path . --rendering-driver opengl3 res://tests/play/station_world_preview.tscn -- --shots=lobby,street-85,perf-85 --out=/tmp/shots
```

## Checked
- Full unit suite `tools/ci/test_parallel.sh 3`: 557 passed, 0 failed; no script errors. `python3 tools/content_check.py`: 0 findings.
- Play-throughs with key events (6 passed): handcuffs -> desk -> cell -> prosecutor; evidence -> warrant; a week of income and costs;
  a purchase at the counter; all 17 tabs; a sprint until he only jogs.
- Every terminal and screen opened and closed with E / Esc and with the pad (`test_station_world`); a real chunk at five crime levels.
- Scratch merge with w/cars: whole suite 572 passed, 0 failed, with `test_fleet_bridge` on the real cars (buy, fit, dent, repair).
- Every screen, tab and the streets at 85 / 40 / 15 / 0, day and night, looked at in pictures: `docs/screenshots/station_mgmt_*.png`.

## Limits
- Sounds were synthesised and not heard on a real sound card. Speeds, prices per day and case points were tuned in simulation.
- The view of the old South Quarter costs 604-885 draw calls and 310k-411k triangles before this area adds anything (budget 500 / 250k);
  the look of the street adds 5-15 draw calls and under 53k triangles. The city's cooked chunks are the cure.
- Without `VehicleFleet` only the one police car exists in the world: other bought vehicles are in the books and on the screens.
- The rooms are bought, work and are seen in the lists; their geometry comes from the landmarks area.
- A recording away from the player shows street life rebuilt from a seed (the same picture every time), not what "really" was
  there; near the player and in planted scenes it is exact.
- Achievements and challenges (partF 10) were not in this task: `StationOps.stats` counts everything they need.

## Edited outside my area
`project.godot` (two autoloads), `save_system.gd`, `economy_system.gd`, `economy_tables.gd` (guards, new tables), `camera_system.gd`,
`game_state.gd` + `input_bindings.gd` (pad A / B in every menu: no menu of the game had them), `new_game.gd`, `human_look.gd`, `human_mesh_builder.gd`,
`human_model.gd` (clothes, medals, sitting), `suspect.gd` (`look_seed`), `city_map_view.gd`, `map_icons.gd`, `ui/tablet/*`, `ui/monitors/*`,
`camera_bubble.gd`, `district_life.gd`, `game_world_extensions.tres`, tests: `test_economy_system`, `test_tablet_ui`, `test_input_map`.
