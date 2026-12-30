# Hand-off: mission stage (branch `w/stage` = `wip/stage`)

How to write a mission: `docs/build/MISSIONS.md` (the full author's guide). This file: what exists and how to merge it.

## What exists
- **Framework** (`missions/stage/`): `MissionStage` (GameWorld extension) runs one `MissionScript` per mission (`missions/story/<id>.gd`): cast,
  places, behaviours (guard, chase, tail, follow, crowd, spy, fire ...), cut-scenes, goals, scoring, checkpoints, saves, report.
  `MissionOffers`: who gives the next mission. `WorldPeople`: Rafi, Meir, Raam at the station. `StageShortcuts`: green gates.
- **Tools** (`PlayerTools`): binoculars B, evidence camera Z, torch L, mark T, thrown can. `StageCombat` is the seam to the combat area: with
  `player.gear` there, its gear has the keys and the stage only listens; without it, the stage does these few things itself.
- **Missions**: 0.1-0.4, 1.1-1.3, from offer to report. The seven old `.tres` missions are gone.
- **Mini-games**: cables, lock. **UI**: stage HUD, report, briefing card, tracker, missions tab, map signs of open missions.
- **Bot** (`mission_bot.gd`): plays with the real keys.

## API in short
```gdscript
MissionManager.start_mission(&"m_1_1")          # MissionManager.offer_positions[id] / get_objective_position(): what the maps draw
stage.actor(&"thief"); stage.place(&"front"); stage.report(&"spotted", &"tracks"); stage.noise(point, 14.0)
stage.lend(&"old_binoculars"); stage.combat.is_there(); stage.combat.undercover(true)
```

## How to run
- All missions: `tools/ci/play_parallel.sh 2 all` (about a minute) or `godot --headless --fixed-fps 30 --path . -s res://tests/play/run_play.gd -- all`.
- One: `... run_play.gd -- m_1_2` (also `@variant`, `~step` = save and load there, `--from / --until`).
- After new dialogue lines: `python3 tools/voice/build_voice_lines.py` (then the voice list is complete again; `--check` in CI).

## Verified (30.12.2026)
- `tools/ci/test_parallel.sh 2`: 501 passed, 0 failed. `content_check.py`: 0 findings. `play_parallel.sh 2 all`: 12 of 12, helped 0 times.
- **Scratch merge with `w/combat`** (74b4b07), conflicts solved as below: 606 passed, 0 failed, and 12 of 12 missions with the combat gear.
- Fixed in the last round: voice list rebuilt (32 lines of `data/dialogues/stage.csv` had none; "player" is spoken as `nesher_1`); the map test
  expected the star at a place from the old `.tres` file. The star stands where the mission is offered, the objective where
  `MissionStage` says; `test_gameworld_scene::test_map_shows_the_next_mission_and_its_objective` checks both in the real world.

## Known limits
- A person has not played the missions; no Windows, pad or sound check. Boys' voices: subtitles only until the ear test.
- Day 6 of the week is called "the weekend" on the briefing card (the content check does not allow the day's name).
- Combat: when the officer lets go of a mission guard halfway through a silent takedown, combat's suspect starts to fight by himself.

## Edits outside the area
`world/game/game_world.gd`, `autoload/{mission_manager,economy_system,radio_system,save_system}.gd`, `core/constants.gd`, `core/bt/{ai_lod,ai_steering}.gd`,
`core/components/arrestable_component.gd` (silent takedown check), new `core/utils/step_climb.gd`, `actors/player/player_controller.gd` (steps, silent takedown,
height of things in reach), `actors/criminals/suspect*.gd` (`idle_behaviour`), `actors/common/human_model.gd` (poses), `actors/dog/*`, `actors/kids/kid_brain.gd`,
`actors/officers/partner.gd`, `ui/dialogs/{briefing_card,mission_tracker}.gd`, `ui/map/*`, `ui/tablet/{tablet_model,tabs/tab_missions}.gd`, `world/landmarks/landmark.gd`,
`data/characters/*`, `data/voice/*`, `tools/{merge_strings.py,voice/build_voice_lines.py}`, `.gitattributes`, `.gitignore`.

## Merge notes (textual conflicts found by trial merges)
- All: `data/world/game_world_extensions.tres` = union (ours adds `missions/stage/mission_stage.tscn`); then `merge_strings.py --update`, `build_voice_lines.py`, `--import`.
- **combat** (tried, works):
  - `human_model.gd`, `arrestable_component.gd`: keep both sides. `suspect.gd` `_act_idle`: our `idle_behaviour` block first, then theirs.
  - `player_controller.gd`: constants: both, but only one `PROMPT_SILENT_KEY`. `_physics_process`: their `gear.read_input` block, then our
    `can_process()` return. Silent takedown: take theirs, delete our `_silent_target: ArrestableComponent`, our `find_silent_target()` and the
    `_silent_target = null` in `release_takedown()`. In their `find_silent_target()`, after the distance test and before `is_unaware`:
    ```gdscript
    var comp: ArrestableComponent = guard.get(&"arrestable") as ArrestableComponent
    if comp != null and comp.silent_takedown_check.is_valid():
        if comp.can_be_taken_silently(global_position):
            return guard
        continue
    ```
    (the `to_me.length() < 0.05` test moves below it). Emit `silent_takedown_started(guard)` in `_start_silent()` and `silent_takedown_done(guard)` before
    `suspect_cuffed` in `_hold_silent()`: `MissionStage` listens to both.
- **landmarks**: only the extensions list. `find_interactable()` has a height test in both: keep `item.is_height_reachable()`, drop `INTERACT_HEIGHT_M`.
  Missions find the real buildings by themselves (`spot("garage_st11", ...).or_at(...)`).
- **station**: `human_model.gd` (poses of both). Mission 1.2 uses the monitor wall: play it again.
- **officers**: `human_model.gd`, `suspect.gd`, `radio_system.gd`, `dog_model.gd`, `stage_dog.gd` (keep one Raam). Its `MarkTool` leaves T on foot to `PlayerTools`.
- **cars**: `suspect.gd`, `game_world.gd`.
- After every merge: `play_parallel.sh 2 all`. A mission is broken when the bot needed help.
