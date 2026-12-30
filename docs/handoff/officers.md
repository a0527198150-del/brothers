# Hand-off: officers, units, radio orders and calls (branch `w/officers` = `wip/officers`)

Plan: partD (officers, radio orders), partB §2 (partners), partC (24 call types), CLAUDE.md §7.4-§7.8. Extends the older
`docs/handoff/ai.md` (Partner, Suspect) and `docs/handoff/dispatch.md` (DispatchDirector).

## What exists
- **Roster** (`core/officers/`, numbers in `data/officers/officer_config.tres`): academy list, hiring, quotas by rank, five skills,
  traits, mood, training, courses, specialties, wounds, days off, pay; units with call sign, kind, car, kit, home district.
- **Units in the world** (`actors/officers/`): `UnitSim` moves every unit as data on the road graph; near the player `UnitAgent` =
  real car (`UnitVehicle`) + real men (`UnitOfficer`). `UnitWork` does the work: guard, roadblock, spikes, transport to the
  cells, quiet tail, chase with a PIT stop, search, breach, backup, cameras. `UnitReports`: their own reports and Y / N requests.
- **Orders**: `UnitCommander` answers the radio wheel, the tablet map and the "dispatch" requests; T marks A-C (`MarkTool`).
- **Services / air**: ambulance, tow truck, fire engine, city van (`ServiceVehicles`); drone and helicopter (`AirSupport`).
- **Partners**: skills of Rafi and Meir, Raam the dog, trust 0-100 (`PartnerBond`), talks on the road (`PartnerLife`).
- **Squads** (`SquadController`): teams A-D, sites with guards, requests for help. Made for missions 2.8, 3.6, 5.8-5.10.
- **Calls**: 24 types in `data/dispatch/*.tres`, one playable scene per type in `missions/dispatch/scenes/` (base `CallScene`), taken by
  the player or given to a unit; waiting calls and what happens to ignored ones.
- **Tablet**: officers tab (roster, academy, units, partners, open calls), orders on the map.

## API (one line each)
```gdscript
OfficerForce.shared().hire(candidate_id)            # also create_unit(kind, crew), add_loaned_unit(kind, size, level), wound_officer(o, level)
PartnerBond.shared().add_event(&"rafi", &"clean_arrest")      # get_trust(id), comes_along(id)
RadioSystem.send_command(unit.id, &"move_to")       # exactly what the Q wheel sends; RadioSystem.place_mark(point) first
OfficerWorld.find(get_tree())                       # .sim, .squads, .services, .air, .reports, get_partner(&"meir")
office.sim.order(unit, UnitTask.make(UnitTask.GUARD, point))
office.services.send_ambulance(point); office.air.send_helicopter(point, true)
squads.begin(&"m_2_8"); squads.create_team(&"A", 4); squads.add_site(&"w1", point, {"guards": 3}); squads.send(&"A", &"w1")
calls.force_call(&"bag_snatch")                     # or generate_call + queue_for_units / assign_unit(call, unit)
```
A new call type: a `.tres` (built by `tools/dispatch/build_call_types.py`) + a scene that extends `CallScene` with `build()`,
`arrive()`, `tick()`, `unit_jobs()` and `get_bot_action()`, listed in `call_scenes.gd`. `CallScene.add_point / add_talk` win the E key over a cuffed
man beside them (`Interactable.priority`).

## How to run
- `godot --headless --fixed-fps 30 --path . -s res://tests/play/play_officers.gd -- <filter> [--seed=N] [--verbose-bot]`.
  Scenarios: `play_*` (10), `call_<type>` (the bot solves the call as the player, 25), `unit_<type>` (a unit solves it, 25).
- Unit tests: `test_officers_force`, `test_officers_tools`, `test_dispatch_*`. Pictures: `play_officers.gd -- --shots=<dir>` under xvfb.

## Verified (30.12.2026)
- `tools/ci/test_parallel.sh 2`: 509 passed, 0 failed. `content_check.py`: 0 findings. All 60 scenarios pass, no SCRIPT ERROR.
- Faults fixed in the last round:
  - bag snatch: E took the cuffed thief instead of the bag beside him -> `Interactable.priority`.
  - units stood still after a chase: `UnitVehicle` kept its "straight at the runner" flag, so it never followed a road again; and the
    transport drove to where the call began, not to the man -> target is the arrested man, nearer than 38 m he is walked to the car,
    and after 60 s he is put in.
  - warehouses: every man of a team could be wounded, then nobody asked for help any more -> the last two men stay up, and a
    team that fell back asks again every 12 s while another team is free.
  - an officer who could not get within 1.3 m of a kneeling man never cuffed him -> reaches over after 2.5 s.

## Known limits
- The dispatcher picks places from the South Quarter layout only (`DispatchGenerator`); it has to read `CityLayout` after the merge.
- Units of the tablet's other districts drive as data only until the city's lane graph is in (`RouteProvider` uses `CityRoads` when there).
- The time a unit needs for a call out of sight comes from skill and dice, so results differ from run to run.
- Voices, a gamepad and Windows are not tested. Boat and helicopter units use simple own models, not the marine area's.

## Edits outside the area
`autoload/radio_system.gd` (beeps by priority, reception, unit recipients, log filters), `save_system.gd`, `actors/common/human_model.gd` (poses),
new `follow_trail.gd` and `kerb_walk.gd` there, `actors/criminals/suspect.gd`, `suspect_config.gd`, `getaway_driver.gd`, `actors/kids/kid_brain.gd`, `actors/dog/*`,
`actors/civilians/scene_actor.gd`, `actors/player/player_controller.gd` (kerbs, `priority` in `find_interactable`), `core/components/interactable.gd`,
`data/radio/*`, `ui/dialogs/radio_hud.gd`, `ui/radio_wheel/radio_wheel.gd`, `ui/dispatch/dispatch_hud.gd`, `ui/map/city_map_view.gd`, `ui/tablet/tablet*.gd`,
`tabs/tab_map.gd`, `tab_officers.gd`, `ui/menus/new_game.gd`, `world/traffic/traffic_light.gd` (broken state), `traffic_manager.gd` (hazards, sirens).
`ui/tablet/officer_roster.gd` is deleted.

## Merge notes (textual conflicts of a trial merge, 30.12)
- All: `data/world/game_world_extensions.tres` = union of the lines (ours adds `actors/officers/officer_world.tscn`).
- **combat**: `human_model.gd` (keep both sets of poses), `kid_brain.gd`, `partner.gd` (keep combat's fighting, our cuffing, trail and skills),
  `voice_lines.csv` (union). `Interactable.priority` is the same line in both; keep it once.
- **cars**: `suspect.gd`, `data/radio/commands.json` (union), `traffic_manager.gd` (theirs, then our groups `traffic_hazards` and sirens). With cars'
  plates and tow truck present the units leave those orders to them.
- **station**: `human_model.gd`, `new_game.gd`, `ui/tablet/tablet.gd` (both tabs' hooks). `OfficerForce` pays wages through
  `EconomySystem`; `StationCells` counts prisoners: point it at the station's cells if both exist.
- **stage**: `human_model.gd`, `suspect.gd`, `dog_model.gd`, `stage_dog.gd` (keep one Raam: ours is the partner's dog, stage's plays scenes),
  `radio_system.gd`. `find_interactable` also differs there and in landmarks (height test): keep the height test and `- item.priority`.
