# Hand-off: radio + missions (stage 1, area "missions")

## What was built

- **RadioSystem** (`autoload/radio_system.gd`, stub replaced, the stub's names and signals kept): unit registry
  and call signs (player `nesher_1` = Nesher 1, partners `rafi` / `meir`, dispatcher `dispatch` = Shalom), a
  message queue with three priorities (urgent / normal / chatter), subtitles plus an optional recorded line
  through `AudioDirector.play_voice_line` (else the radio click), yes / no requests with a 10 s timeout (Y / N),
  the radio log (J, capped, filter by speaker), wheel commands to units (33 commands from partD with rank,
  context, mark and flag rules; "call backup" answers "no units" while no patrol unit is free), and the
  T marks (3 slots A / B / C, same target keeps its slot, the oldest is replaced).
- **MissionManager** (`autoload/mission_manager.gd`, stub replaced, names and signals kept): data-driven
  missions (`data/missions/<id>.tres`), ordered steps run by small runner scripts (`missions/steps/`),
  mandatory / optional / hidden objectives, checkpoints after every step, score and grade (partE 8.1),
  rewards, unlock chain, time windows (day / night), fail / retry / restart / abandon, locations by string id.
- **7 missions authored from partC**: 0.1, 0.2, 0.3 (night), 0.4, 1.1, 1.2 (day), 1.3 (day) with objectives,
  hints, briefing fields, dialogues, rewards, unlocks and feature flags.
- **Texts**: `localization/parts/missions.csv` (403 keys), `data/dialogues.csv` (89 lines in 52 dialogues),
  `data/voice/voice_lines.csv` (101 lines: line_id, text_key, speak_text with full spelling, speaker).
- **UI** (all code-built, Hebrew RTL, partF colours / fonts via UIManager):
  `ui/radio_wheel/radio_wheel.gd` (RadioWheel), `ui/dialogs/radio_hud.gd` (RadioHud: subtitles, feed of the
  last 4 lines that fade after 8 s, Y / N prompt with timer ring, J log panel, notices, Q hold / tap
  handling), `ui/dialogs/briefing_card.gd` (BriefingCard), `ui/dialogs/mission_tracker.gd` (MissionTracker:
  objective line, toasts, result panel, fail menu), `ui/dialogs/timer_ring.gd`, `ui/dialogs/objective_icon.gd`.
- **Test scene** `missions/test/mission_test.tscn`: mission 0.1 with stand-ins (station rooms, grocery,
  Rafi, Meir, Buddy, weapons locker, a thief), radio HUD, tracker and briefing card.

## How to run and see it

```bash
# inside a copy (never in the shared repo)
godot --headless --path . --import
godot --headless --path . -s res://tests/run_tests.gd                      # all tests
godot --headless --path . -s res://tests/run_tests.gd -- mission           # only mission / radio tests
godot --path . res://missions/test/mission_test.tscn                         # play 0.1 by hand
godot --headless --path . --audio-driver Dummy res://missions/test/mission_test.tscn -- --demo --fast --quit
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy \
  --resolution 1280x720 res://missions/test/mission_test.tscn -- --capture-wheel=/abs/path/wheel.png
#   also --capture-briefing=<png>, --capture-flow=<png> (end of the demo)
godot --headless --path . -s res://missions/tools/build_mission_data.gd     # rebuilds the 7 .tres
```

Test scene keys: WASD move, E briefing start / interact (nearest person or marker), Q hold = wheel, tap = repeat
last command, T mark nearest person, Y / N, J log, F tackle then cuff the thief, Space = "do this step for me".

## What was verified (commands and results, in /tmp/missions/proj with the repo synced at 00:07 UTC)

- `godot --headless --path . --import`: no errors or warnings.
- Every new script compiles (load + can_instantiate of all 28 scripts).
- `godot --headless --path . -s res://tests/run_tests.gd`: **166 passed, 0 failed** in my copy, and after the
  copy-back, in a fresh copy of the whole repo (00:10 UTC, systems + player + tools work included) with every
  `localization/parts/*.csv` merged: **184 passed, 0 failed**. Without merging the parts, 2 tests of
  `test_tools.gd` fail (they need the tools area's strings), none of mine. Mine (30): `test_radio_system.gd` (10), `test_radio_requests.gd`
  (7), `test_mission_manager.gd` (13): queue priority, line timing, log cap / filter, dialogues, voice ids,
  marks, commands by rank / context / mark / flag, backup "no units", Y / N, timeout, ask again, queued
  requests, the 7 missions load and are valid, partC rewards, every text key exists in Hebrew, 0.1 full step
  flow with rewards through the real RankSystem / EconomySystem, grades and money, escape penalty, replay,
  locked / missing missions, fail + checkpoint retry, ArrestableComponent hook, locations, save contract.
- The tests also pass with the repo's `strings.csv` before my part is merged (they do not depend on tr()).
- Demo run of 0.1 headless: all 12 steps, result score 1100, grade good, 300 XP, $1,000 (clean arrest ×2).
- Screenshots: `docs/screenshots/missions_wheel.png` (wheel open on Rafi, "arrest the marked one" hovered,
  subtitle + feed), `docs/screenshots/missions_briefing.png` (briefing card of 0.1).
- `python3 tools/content_check.py`: 0 findings, 0 warnings.

## How the world connects (APIs)

### Locations and the player
- `MissionManager.register_location(id: StringName, node: Node3D)` – a place a mission names
  (`loc_station_staff_room`, `loc_grocery`...). Kept as a weak reference plus the last position.
  `register_location_position(id, pos)`, `unregister_location(id)`, `has_location(id)`,
  `get_location_position(id)`.
- `MissionManager.register_player(node: Node3D)` (weak) or `set_player_position(pos)` each frame.
  go_to / escort / stealth-location steps check distance on the ground plane every 0.2 s.
- Location ids used by the 7 missions: see the `location_id` of the steps in `data/missions/*.tres`
  (0.1: `loc_station_staff_room`, `loc_station_cells`, `loc_station_garage`, `loc_grocery`; 0.2:
  `loc_fire_escape_st9`, `loc_roof_st9`; 0.3: `loc_warehouse_st9_back`; 0.4: `loc_station_basement`;
  1.1: `loc_garage_st11`, `loc_garage_st11_inside`; 1.2: `loc_monitor_corner`, `loc_grocery`,
  `loc_grocery_inside`; 1.3: `loc_station_door`, `loc_noam_home`).

### Events (the world tells the mission what happened)
`MissionManager.report_event(event_id: StringName, subject_id: StringName = &"")`. Ids used now:
`reached` (location id), `interacted` / `talked` (person or object id, e.g. `rafi`, `weapons_locker`,
`power_panel`, `monitor_chair`, `old_cruiser`), `tackled`, `arrested`, `escaped` (suspect id; prefix match,
`garage_suspect_1`), `marked` (auto from RadioSystem T marks), `spotted`, `photographed`, `collected`
(`gear_1`.., `black_notebook`, `shipping_list`), `neutralized`, `detected`, `lock_opened`, `loaded`,
`vehicle_entered`, `call_accepted` (first dispatch call, 0.4), `collectors_arrived`, `money_handed_over`,
`seen_together` (1.3), `crossed_street_5` (0.1), `chassis_scratched`, `guard_shift_seen`, `escort_arrived`,
`custom_done`. `purchased` comes from `EconomySystem.purchase_made` (0.4 waits for `armory`) and
`radio_command` (subject `"recipient:command"`) from `RadioSystem.command_issued`.
- Arrests: `MissionManager.connect_arrestable(component, suspect_id)` connects `ArrestableComponent.arrested`
  and `tackled(success)`; or call `notify_arrest(id)` / `notify_escape(id)` yourself.
- Score extras (partE 8.1): `add_score(points, reason_key)`, `mark_not_clean(reason_key)`.

### Rewards (calls the real systems; falls back to plain variables on the old stubs)
- XP: `RankSystem.add_xp(data.xp_source, xp)` (`&"story"` by default, fixed, never multiplied).
- Money: `EconomySystem.award_mission_reward(id, base, score, clean)`; the amount it returns is the result's money.
- Trust: `CrimeSystem.change_trust(district, trust_reward + grade bonus)` (1.2: +10; excellent +5, very good +3).
- Crime: `CrimeSystem.apply_event(district, &"story_mission", crime_change)` only when `crime_change` is set in a
  mission (all 7 are 0 now: partC gives no number; partA range -5..-12 – the lead decides).
- Flags into `GameState.set_flag(flag, true)`: `unlock_station_gear` (0.3), `unlock_chapter_1`,
  `unlock_open_world`, `unlock_dispatch_calls`, `unlock_monitor_corner` (0.4), `evidence_black_notebook`
  (1.1), `shaul_tip_source`, `unlock_partner_rafi_1` (1.2), `unlock_spy_reports`, `unlock_noam_alley_map`,
  `unlock_spy_missions` (1.3); choice flag `m01_water_given`. 0.4 also lists `cameras_granted` (4 south
  cameras) in its data for the camera system to read.
- Replays give no XP or money. Unlock chain: 0.1 → 0.2 → 0.3 → 0.4 → 1.1 → 1.2 → 1.3 → `m_1_4` (no file yet).

### Save
`MissionManager.get_save_state()` / `apply_save_state(state)` (SaveSystem section `missions`, JSON-safe,
`state_version` 1): completed, available, best scores and grades. A running mission is not saved (it restarts).
RadioSystem keeps nothing between saves.

### RadioSystem API (main calls)
`say(speaker, text_key, priority, args, channel) -> id`, `play_dialogue(id, channel, priority) -> lines`,
`is_busy()`, `skip_current()`, `skip_all()`, `get_log(filter)`, `open_request(unit, text_key, args,
timeout_s, callback(id, result), ask_again, ack) -> id`, `answer_request(accepted)`, `place_mark(pos,
target_id, kind) -> slot`, `update_mark_position`, `clear_mark`, `clear_all_marks`, `is_target_marked`,
`set_context(&"normal" / &"stealth" / &"chase" / &"combat")`, `get_commands_for(recipient)`,
`send_command(recipient, command) -> bool`, `repeat_last_command()`, `register_unit(id, call_sign_key,
name_key, kind, pitch)` (officers system: kind `patrol`, `motorcycle`, `k9`...), `set_unit_status(id,
&"free" / &"busy")`, `count_free_units()`, `get_call_sign(id)` (`&"player"` from RadioIdentity = Nesher 1).
Signals for UI and systems: `message_started`, `message_finished`, `log_added`, `request_opened`,
`request_answered`, `request_closed`, `request_timed_out`, `request_timer_changed`, `command_issued`,
`command_rejected`, `mark_placed`, `mark_cleared`, `target_marked`, `dialogue_finished`, `context_changed`.
Units and commands are data: `data/radio/units.json`, `data/radio/commands.json`; numbers in
`data/radio/radio_settings.tres`; mission numbers in `data/missions/mission_settings.tres`.

### UI use
Add `RadioHud.new()` and `MissionTracker.new()` once to the game scene (they are CanvasLayers 20 / 19). Show a
briefing: `var card := BriefingCard.new()` under a CanvasLayer, `card.show_mission(MissionManager.load_mission(id))`,
connect `start_requested(id)` → `MissionManager.start_mission(id)`. The wheel slows the game to 25 % while open
(`Engine.time_scale`), RadioSystem runs on real time.

## Known problems and notes

- partD has no "arrest the marked one" command; I added `arrest_marked` (rank 1, needs a person mark) because
  the task asked for it [proposal]. "Call backup" is rank 4 per partD, so at rank 1 it is not on the wheel.
- Step types `chase_vehicle` and `arrest` use the same runner as `chase_foot` (they wait for `arrested` /
  `tackled` / `escaped` events); the actual chase, stealth AI, cameras and dispatch calls belong to other areas.
- 0.4's last step waits for `call_accepted` from the future dispatch system; 1.1 to 1.3 need world locations.
- Feature unlocks are GameState flags; the lead may want to map them to `RankSystem` unlock ids later.
- Text generator for the CSVs is not in the repo (it was a temp script); edit the CSVs directly from now on.
- Content rules (CLAUDE.md §2 and partC): men and boys only; boys are never in danger (1.1 graffiti boys
  just go home); the spy boy meets the player only by day in safe places and goes home before dark (1.3).

## For the lead to merge

- `python3 tools/merge_strings.py` to merge `localization/parts/missions.csv` into `localization/strings.csv`
  (403 keys; until then the UI shows keys, tests still pass).
- No new autoloads, input actions, project settings or constants are needed.
- `data/dialogues.csv.import` and `data/voice/voice_lines.csv.import` (importer "keep") must stay next to the CSVs.
