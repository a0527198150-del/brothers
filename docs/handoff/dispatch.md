# Hand-off: dispatch (calls, open-world arrests, crime progress)

Author: dispatch agent, 2026-12-13. Godot 4.7.2, Compatibility renderer. Worked in `/tmp/dispatch/proj` and copied
back only the files listed below. Nothing was committed. Updated in the morning (after the AI area came in): call
suspects are now the AI area's `Suspect` (outcomes from its own signals), and the boy of a kid call is its gang kid
(`KidBrain`). See "Session 3 changes". Spec: CLAUDE.md §7.3 (crime and trust), §7.4 (XP), §7.5
(money), §7.6 (radio), §7.7 (arrest), §7.11 (cameras make calls); partA (what raises and lowers crime), partD
(dispatch, calls, ranks), partE §8.2 (dispatch calls) and §4.3 (open-world arrests), partF (the call window).

## What was built

| Area | Files | What it does |
|---|---|---|
| Call types | `data/dispatch/dispatch_call_type.gd` (`DispatchCallType`) and 12 `data/dispatch/<id>.tres` | One Resource per call type. Each has the text keys, an XP range, a money range, suspects min/max, `suspect_type`, `surrender_chance`, `armed_chance` (only from `armed_min_rank` 3), `min_rank`, `kid_call`, `flee_on_arrival`, `base_weight`, `time_weights` `[day, dusk, night, dawn]`, `tier_weights` `[controlled, dangerous, recovering, almost clean, clean]`, `time_limit_s`, `place_kinds`, and partner lines with their speakers (Rafi / Meir). The types are blocked_driveway (the 0.4 tutorial call, never random), shoplifting, street_fight, car_theft, burglary, illegal_weapon (rank 3), counterfeit_sale, smuggling_handoff (rank 2), graffiti_kid (a boy, by day only), suspicious_vehicle, protection_money (rank 2), and store_robbery (rank 3). XP is 50–250 and money $100–$400 (fixed, never multiplied). Every type keeps to the content rules of CLAUDE.md §2 (crimes from the allowed list only, men and boys only). |
| Settings | `data/dispatch/dispatch_settings.gd` (`DispatchSettings`) and `dispatch_settings.tres` | Every number of the system: feature flag, tutorial call, first-call delay (45 s), interval (180 s at crime 100 by day, ×1.5 at night, 30 % at crime 0), distances (120–650 m from the player), offer timeout (15 s), spawn / arrive / leave radii, fast response (120 s), escape rules (90 m for 6 s, flee area 140 m), transport window, the camera "what → type" map, and street crime timing. Values the plan doesn't give are marked [proposal]. |
| Call | `missions/dispatch/dispatch_call.gd` (`DispatchCall`, RefCounted) | One call: type, place, street and cross street, XP, money, suspects, armed, state (offered → en_route → on_scene → transport → closed), outcome (declined / expired / resolved / escaped / cancelled), counts, incidents, the camera data and the paid result. |
| Generator | `missions/dispatch/dispatch_generator.gd` (`DispatchGenerator`) | Seeded. It picks the type from the weights (type × the district's crime tier × time of day × rank), then a lot of a fitting kind 120–650 m from the player (never the station), with the street, the nearest cross street and the text Shalom says ("בפינת רחוב 3 ושדרת החירות"). XP and money are rolled within the type's range and rounded. The call rate follows the crime meter and night. |
| Rewards | `missions/dispatch/dispatch_rewards.gd` (`DispatchRewards`, pure static) | XP share when only some suspects were arrested, and the flat bonus list: shot prevented +100 (also an armed suspect who gave up while nobody fired), life saved +150, civilian hurt −200, unjustified shot −100. Clean = everyone arrested and nothing in `NOT_CLEAN_INCIDENTS`; it needs at least one arrest, so a talk with a boy is not a clean arrest. Trust events: clean arrest +1, fast response +1, harm prevented +2, youth club +2. |
| Director | `missions/dispatch/dispatch_director.gd` and `.tscn` (`DispatchDirector`) | A GameWorld extension (`bind_world(world)`), described in the next section. |
| Beam | `missions/dispatch/dispatch_marker.gd` (`DispatchMarker`) | A tall light beam with a ground ring at the call place, unshaded, 2 draw calls, hidden on arrival. |
| Call card | `ui/dispatch/dispatch_hud.gd` and `.tscn` (`DispatchHud`, CanvasLayer) | partF's call window, right side at mid-height (the same place as RadioHud's request window). Offer: type, place, the camera picture for a camera call, a Y / N hint for the last used device ("[Y] אשר   [N] דחה", or the controller buttons), and the time left. En route: distance and time left. On scene: arrests. Transport: "drive them to the station" with a timer. Result: title, XP, station money, and clean or not. Open-world arrests and street crimes use the same card. |
| Calls list | `ui/dispatch/dispatch_calls_panel.gd` (`DispatchCallsPanel`) | A "קריאות מוקד" section inside RadioHud's log (J): the offered call, the running call and the last 12 closed calls, each with its time, type, place and how it ended (green when clean). |
| Camera picture | `ui/dispatch/dispatch_camera_still.gd` (`DispatchCameraStill`) | The small camera picture on a camera call's card. It shows the monitor wall's own SubViewport for that camera when the wall is open, so there is no extra render and no `get_image()`. Otherwise it shows a quiet placeholder with the camera's screen name and the time. It goes back to the placeholder when the wall closes. |
| Crime progress | `data/economy/crime_progress.gd` (`CrimeProgress`) and `crime_progress.tres` | One easy number per mission and one per call type, plus defaults. Missions: 0.1 = 5, 0.2 = 5, 0.3 = 6, 0.4 = 8, 1.1 = 6, 1.2 = 7, 1.3 = 5, 1.10 = 12. Other story missions default to 8 and side, spy and partner missions to 4. Calls: 1–3 per type, ×1.5 when clean. CrimeSystem clamps everything to partA's ranges. All numbers are [proposal]. |
| Fake world, demo | `missions/dispatch/test/dispatch_fake_world.gd` (`DispatchFakeWorld`), `dispatch_demo.gd`, `dispatch_demo.tscn` | The fake world has GameWorld's API (player position, vehicle, layout, `get_location`, `spawn_suspect`) for tests and the demo. Its `spawn_suspect` calls `ActorFactory.spawn_suspect(config, world_root)`, as the AI hand-off asks GameWorld to do (`use_ai_actors = false` gives the older `TestSuspect`). The demo has two real South Quarter chunks, RadioHud, the director and its card. |
| Tests | `tests/unit/test_dispatch_generator.gd` (10), `test_dispatch_rewards.gd` (9), `test_dispatch_director.gd` (21) | See "Verified". |
| Texts | `localization/parts/dispatch.csv` (194 keys) and `data/voice/parts/dispatch.csv` (116 lines) | Shalom's radio style, masculine, Hebrew. Voice lines are spoken by `dispatch` (90), `rafi` (13), `meir` (10) and `nesher_1` (3). A line with a placeholder has no voice line; its subtitle still shows. |

## Session 3 changes (AI suspects and the gang kid)

- **Spawn config.** `world.spawn_suspect(config)` now gets the AI suspect's keys (`SuspectConfig`): `archetype`
  (from `dispatch_settings.archetype_by_suspect_type`: petty = thief, gang_member and armed_soldier = gang_member),
  `armed`, `may_shoot` (armed and `armed_may_shoot`, which is off for now), `severe_crime`, `preferred_flight`
  (foot for thieves who run), `home_district`, `escape_distance_m` / `escape_after_s` (the call's 90 m / 6 s),
  `flee_area_center` / `flee_area_radius`, and **`report_to_mission = false`**, so a call or street-crime suspect
  never reports an arrest or escape to MissionManager. Still no `id` key. The older keys (`suspect_type`,
  `surrender_chance`, `may_flee_on_approach`, `is_child`, `context`, `call_id`) stay in the dictionary; the AI
  suspect ignores them.
- **Outcomes from the suspect's own signals.** The director connects `Suspect.arrested`, `escaped`,
  `loaded_in_vehicle` and `shot_fired`, one connection each. It never calls `MissionManager.connect_arrestable`.
  For a node without an `arrested` signal it falls back to its ArrestableComponent, and for a node without an
  `escaped` signal it keeps its own escape rule. `ArrestableComponent.state_changed` is still read for "an armed
  man gave up without a shot".
- **Run on arrival.** Thieves and car thieves (`flee_on_arrival`) start running when the player arrives
  (`Suspect.gather_facts(player)` + `force_state(FLEEING)`); the AI does the running and the escape.
- **Transport.** An arrested AI suspect goes into the car through the AI's rear door (E, `Suspect.load_into`);
  `loaded_in_vehicle` then counts as "loaded" for the +25 % self-transport bonus. The stand-in rule ("get into a
  car within 15 m of him") is now used only for suspects without the rear door.
- **The boy of a kid call** comes from `ActorFactory.spawn_gang_kid(world_root, place, district, youth club)`,
  never from `spawn_suspect`, so a kid call can't make a grown-up. He runs from the police, stops within 3 m, and
  E = talk. `KidBrain.talk()` already raises trust (+2, youth club) and says the partner's line, so the call
  doesn't add that +2 again (`DispatchCall.talk_trust_given`). After the talk he walks to `loc_club`
  (`kid_home_location_id`). At 19:30 the call closes for free and the boy leaves the street.
- **New settings** in `dispatch_settings.gd` (script defaults, all [proposal]): `archetype_by_suspect_type`,
  `armed_may_shoot = false`, `kid_home_location_id = &"loc_club"`.

## The director: what happens in the game

1. **Opening.** Nothing happens until GameState's flag `unlock_dispatch_calls` is set; mission 0.4's `unlock_flags` already sets it. While 0.4's last step waits for the event `call_accepted`, the director offers the scripted first call: a car blocking a driveway on Street 6, with no suspects. If the player says no, Shalom asks again after 8 s. Accepting reports `call_accepted` to MissionManager.
2. **Generation.** One call at a time, never during a story mission. A story mission starting cancels the call for free, with Shalom saying "עזוב את הקריאה". The call is made in the player's current district, by its crime tier and the hour.
3. **The offer.** Shalom announces the call (type line + place line) and a Y / N request opens through `RadioSystem.open_request`. No, or no answer, costs nothing.
4. **Camera calls.** If a working installed camera sees the place (within `Constants.CAMERA_CRIME_RANGE_M`), the call goes through `CameraSystem.create_camera_call()`. That uses CameraSystem's request (CAM_CALL_CRIME, its own ack and thumbnail id), so camera calls come from the same pool. Crimes the cameras report on their own are adopted as calls too (`camera_what_to_type`). If a call is already running, such a camera call goes to "another unit", and a late Y gets "הקריאה הזאת כבר נסגרה".
5. **Accepting.** The beam marker appears and `waypoint_changed` is emitted; the call is also mirrored to the map (see "For the lead"). A partner line from Rafi or Meir plays. Suspects spawn through `world.spawn_suspect(config)` when the player is within 160 m (the boy of a kid call through `ActorFactory.spawn_gang_kid`). "On scene" is within 35 m: the marker hides and a second partner line plays. Thieves and car thieves run on arrival.
6. **Outcome.** The suspect's `arrested` signal counts as an arrest, and his `escaped` signal (running more than 90 m from the player for 6 s, his own rule with the call's numbers) as an escape. A boy (graffiti_kid) is never tackled or cuffed: E = talk (`talked` signal), which settles the call. Leaving more than 250 m before settling = everyone escaped.
7. **Transport.** After the arrests, the player has 240 s to take the arrested to the station himself (+25 % XP), or another unit takes them. E at the car's rear door (the AI's `RearDoorPoint`) loads an arrested suspect, and then reaching `loc_station_garage` (30 m) in the vehicle counts. For a stand-in suspect without the rear door, getting into a vehicle within 15 m of him loads him.
8. **Paying (`apply_rewards`).**
   - XP goes through `RankSystem.add_xp(&"dispatch", xp, clean, self_transport)`: +50 % clean and +25 % self transport, plus flat bonuses through `RankSystem.add_bonus_xp`. A penalty never drops the rank.
   - Fixed money goes to the station through EconomySystem.
   - Crime: `CrimeSystem.apply_call_progress` (×1.5 when clean; the boss floor of 35 still holds).
   - Trust: clean arrest +1, arrival within 120 s +1, harm prevented +2, a talk with a boy +2 (youth club; given by the AI kid himself, never twice).
   - An accepted call that runs out: crime +2 and trust −1 (`call_unanswered`). All suspects escaped: crime +3 (`crime_succeeded`). Declined or cancelled: nothing.
9. **Kids and curfew.** Kid calls come by day only (07:00–18:30). A running kid call closes at 19:30 for free, with Shalom's "הילד כבר הלך הביתה", and a boy left on the street is removed at curfew. The boy is always the AI's gang kid (a boy in group `kids`, `ArrestableComponent.is_child`). He is never armed.
10. **Open-world arrests (partE §4.3).** These pay smaller rewards (40–150 XP and $100–$500 from `ArrestRewardTable`), with no call:
    - Street crime: a thief breaking into a car appears 25–45 m in front of the player, about every 5 minutes (the chance scales with crime). The card says "גנב פורץ לרכב!" with the "[G] לצעוק" hint. Arresting him pays open-world rewards.
    - `register_open_world_suspect(node, suspect_type, district)`: any other system's suspect, paid when arrested.
    - `notify_criminal_car_stopped(district, suspect_type, clean)`: for traffic / pursuit, when a criminal car is stopped.
    - `award_open_world_arrest(suspect_type, district, clean, self_transport)`: pays directly.

### Public API (DispatchDirector)

- Signals: `call_offered`, `call_accepted`, `call_declined`, `call_on_scene`, `call_settled`, `call_closed`, `calls_changed`, `waypoint_changed(world_position, active)`, `open_world_arrest_rewarded(result)`, `street_crime_started(info)`.
- World: `bind_world(world)`, `tick(delta)` (called from `_process` unless `auto_tick` is off), `get_player_position()`, `get_player_vehicle()`, `get_player_district()`, `distance_to_player(point)`.
- Calls: `can_generate()`, `generate_call(type_id)`, `offer_call(call)`, `force_call(type_id)` (debug / tests), `accept_offered()`, `decline_offered()`, `close_call(outcome)`, `apply_rewards(call)`, `cancel_all()`, `offer_tutorial_call()`, `get_place_text(call)`, `get_active_suspects()`.
- From other systems:
  - `notify_suspect_arrested(node)` and `notify_suspect_escaped(node)`. These happen by themselves through the suspect's signals; call them only for an arrest or escape path that emits no signal.
  - `notify_suspects_loaded()`: loads the arrested by hand (the AI suspect's rear door does it by itself).
  - `report_incident(kind, call_id = -1)`. Kinds: `civilian_hurt`, `unjustified_shot`, `shot_fired`, `shot_prevented`, `life_saved`, `suspect_not_survived`.
  - `register_open_world_suspect`, `notify_criminal_car_stopped`, `award_open_world_arrest`, `start_street_crime()`.
- Cameras: `find_camera_seeing(point)` and `camera_world_position(camera_id)`. The position is the world pose if registered (`CameraSystem.set_point_transform`), else the layout's camera point, else CameraSystem's data pose.
- `static get_map_marker_id(call)` returns `&"dispatch_call_<id>"`.

## For the lead (what I could not do from my files)

1. **Register the extension.** Add `res://missions/dispatch/dispatch_director.tscn` to `scenes` in `data/world/game_world_extensions.tres`. GameWorld then instances it and calls `bind_world`. The director puts its card under `world.hud_root` and its beam under `world.world_root`.
2. **Merge the texts.**
   - Run `python3 tools/merge_strings.py`. It adds the 194 keys of `localization/parts/dispatch.csv`; I checked that none clashes with the repo's current `strings.csv` or parts.
   - Then run `python3 tools/voice/build_voice_lines.py`. I ran the repo's builder on a temp copy: all 116 rows of `data/voice/parts/dispatch.csv` were accepted. The speakers `dispatch`, `rafi`, `meir` and `nesher_1` are all in `voice_profiles.json`.
   - The empty `data/voice/parts/.gdignore` (the AI area made the same file) keeps Godot from importing the CSVs there. The repo's `data/voice/voice_lines.csv` already has the dispatch rows.
3. **GameWorld's `spawn_suspect(config)`.**
   - Please make it `ActorFactory.spawn_suspect(config, world_root)`, as the AI hand-off asks, and pass the dictionary through unchanged. The director's config is a full `SuspectConfig` (see "Session 3 changes"), with `report_to_mission = false`.
   - There is no `id` key on purpose, and GameWorld must not hand these suspects to MissionManager (`connect_arrestable`): dispatch suspects never count for a mission.
   - Kid calls don't use `spawn_suspect`; the director spawns the AI gang kid itself under `world_root`.
4. **RadioHud.**
   - Hidden request window: while the card shows a dispatch request, the card hides `RadioHud.request_panel`, because partF says the call window *is* that window (with the camera picture). It does this only for the dispatch request id; a unit's request keeps RadioHud's window, and Y / N still go through RadioHud's input. A small API would be cleaner, for example `RadioHud.hide_request_window_for(request_id)`.
   - Calls list: the calls panel is put into `RadioHud.log_panel`'s first child (the VBox column), above the close hint. An `add_log_section(control)` would be cleaner.
   - The card finds RadioHud as a sibling under `hud_root`; elsewhere it searches the tree at most 15 times.
   - RadioHud's own subtitle feed shows through behind the open log, bottom left. That isn't dispatch's, but you can see it in the screenshots if the log is opened right after radio talk.
5. **Map.** When `res://ui/map/map_markers.gd` (the tablet / map agent's `MapMarkers` registry) is in the project, the director adds each offered or running call as a `&"dispatch"` marker and sets the waypoint (route). It removes them when the call closes, and clears only a waypoint it set itself. The link is loaded by path and method names, so nothing breaks without the file. I tested it once with a copy of that file, then removed it.
6. **Camera poses.** Camera data positions are in slice coordinates. The director uses the registered world pose, then the layout's camera point. Please make sure GameWorld registers the poses (`CameraSystem.set_point_transform`) of the four 0.4 cameras.
7. **Callers that don't exist yet.**
   - The player's weapons should call `report_incident` for the player's shots (`unjustified_shot` when there was no danger), a hurt civilian and a life saved. A call suspect's own shot already counts (`Suspect.shot_fired`).
   - Traffic / pursuit should call `notify_criminal_car_stopped`.
   - Until the player has weapons, armed call suspects don't shoot (`armed_may_shoot = false`); they fight hand to hand or give up. Turning it on is one setting.

## Files outside my area (changed; please review)

- `autoload/crime_system.gd`:
  - loads `data/economy/crime_progress.tres` and listens to `MissionManager.mission_completed`;
  - every finished mission lowers crime once, by its number, through the partA story or side event; a replay never does, and a mission whose own data has `crime_change` keeps that and isn't counted twice;
  - new `apply_mission_progress()` and `apply_call_progress()`;
  - `progress_missions` is saved, `STATE_VERSION` is 2, and version 1 saves still load.
  - Its old tests still pass.
- `autoload/economy_system.gd`: `is_salary_daily()`, `get_salary_period_days()`, `get_salary_first_day()`, `compute_salary_payment(rank)`. The pay loop uses them; the city budget stays weekly.
- `data/economy/economy_config.gd` and `.tres`: `salary_mode = &"weekly"` (default) or `&"daily"`. Daily = the weekly salary ÷ 7, rounded, every day from day 1; at rank 1 that is 650 ÷ 7 = $93 a day.

At the first copy-back I diffed these against the repo. The repo versions were still the ones my copy started from, so only my changes went in. Session 3 didn't change them again (repo and copy are identical), and it changed no other file outside my area. The AI integration uses only the AI area's public API (`ActorFactory`, `Suspect`, `KidBrain`).

## How to run

- Tests: `godot --headless --path . -s res://tests/run_tests.gd -- test_dispatch`
- Demo: `godot --path . res://missions/dispatch/test/dispatch_demo.tscn`. Keys:
  - 1–9: a call of shoplifting, street fight, car theft, burglary, illegal weapon, counterfeit sale, smuggling, graffiti boy, store robbery;
  - 0: a street crime;
  - Y / N: answer;
  - P: go to the call;
  - K: cuff everyone there (talk to the boy of a kid call);
  - V: car on / off (getting in loads the cuffed suspects through the rear door);
  - S: drive to the station (loads them too);
  - J: the radio log with the calls list.
- Screenshots: `xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 res://missions/dispatch/test/dispatch_demo.tscn -- --shots <folder>`. It writes the 7 `dispatch_*.png` files and quits.

## Verified

- Dispatch tests, 40 in all, pass (`godot --headless --path . -s res://tests/run_tests.gd -- test_dispatch`: 40 passed, 0 failed, nothing else printed).
  - `test_dispatch_generator` (10):
    - all 12 types load within the plan's ranges;
    - the same seed gives the same calls;
    - weights follow rank, tier and hour, and a zero weight is never picked;
    - places are 120–650 m away with street names;
    - XP and money rolls stay in range and are rounded;
    - armed only from rank 3;
    - the call rate follows crime and night;
    - the tutorial call is on Street 6 with no suspects.
  - `test_dispatch_rewards` (9):
    - base XP share, and the clean and transport bonuses;
    - flat bonuses and penalties, never a rank down;
    - a talk with a boy is not an arrest;
    - call progress and the boss floor of 35;
    - a mission lowers crime once and never on a replay;
    - the clean-district grant ($20,000 and 500 XP) is paid once;
    - salary weekly and daily.
  - `test_dispatch_director` (21, with the fake world, the real AI suspect and gang kid, and the real autoloads):
    - no call before the flag;
    - a call after the first delay, and saying no costs nothing;
    - accept, arrest (counted once), the AI rear door, and the drive to the station, which pays the exact XP, crime ×1.5 and trust +2; the config is a full SuspectConfig with `report_to_mission = false` and no `id`;
    - an accepted call that runs out raises crime;
    - a car thief runs on arrival and gets away by his own escape rule (stepped AI suspect, `escaped` signal);
    - a stand-in suspect without that signal still gets away by the director's rule;
    - the boy is the AI gang kid: never tackled or cuffed, E = talk, trust +3 in all (youth club +2 by the kid, once, and fast response +1);
    - a kid call never uses `spawn_suspect`, and the boy walks to the youth club;
    - the youth-club trust is given by the call only when the boy didn't give it;
    - a kid call closes at curfew;
    - a call at a camera goes through CameraSystem;
    - a crime a camera reports becomes a call, and one that comes during a running call goes to another unit;
    - 0.4 gets the first call;
    - street-crime arrest and criminal car rewards;
    - a story mission cancels the call, and a suspect's shot is an incident of the call;
    - incidents and an armed suspect who surrendered;
    - the HUD card and the calls list;
    - the camera picture drops a closed wall's viewport;
    - the map marker and route (only when the map file is there).
- The full suite in my copy (the repo as of 06:15 UTC, with the AI and audio areas, plus my files; `merge_strings.py` and `build_voice_lines.py` run in the copy): **396 passed, 0 failed**, no leak warnings. `--import` clean.
- `python3 tools/content_check.py`: 389 files, 0 findings, 0 warnings.
- All 135 text keys the dispatch code and data use exist after the merge. The repo's `data/voice/voice_lines.csv` already has the 116 dispatch rows; the repo's `strings.csv` doesn't have the dispatch keys yet (the lead merges `localization/parts/dispatch.csv`).
- Headless run of the demo scene for 400 frames: no errors or warnings.
- Screenshots `docs/screenshots/dispatch_*.png` (1280×720, demo scene, default settings), retaken with the AI suspects: call offer, camera call (placeholder picture), en route (beam), on scene (two AI gang members at the shop), result (after the rear door and the drive to the station), calls list in the radio log, street crime. Checked by eye: the Hebrew is correct, there is no double Y / N window, and RTL order puts "[Y] אשר" first.

## Known problems / open points

- **Not run inside the real GameWorld in the repo**, because GameWorld wasn't in the repo while I worked. Everything was tested against `DispatchFakeWorld`, which copies GameWorld's API as I read it from the GameWorld agent's copy.
- The street-crime card says "גנב פורץ לרכב!", but the thief stands at the curb with no car beside him (the fake world has no parked cars, and the director doesn't place one). In GameWorld he should be put next to a parked car, or the line changed.
- Armed call suspects don't shoot yet (`armed_may_shoot = false`), see "For the lead" 7.
- Calls are not saved. After a load, the director starts fresh, and the first call comes after 45 s.
- The offer stays open 15 s; partF says a 10 s ring. It's one number in `dispatch_settings.tres`.
- Questions for the family:
  - salary weekly (the plan) or daily: one setting, `salary_mode`;
  - the crime drop per mission (my numbers are proposals).
- If a call is offered while the player sits at the monitor wall, the card shows that camera's tile picture; otherwise it shows a placeholder. I didn't add a camera snapshot store, because that would need `get_image()` or extra renders.
