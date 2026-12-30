# Build brief, session 3 (30.12.2026 on) - read all of it before you write code

The lead builds the WHOLE game now (stages 1-7) with parallel agents. This file replaces the workflow, machine and
deadline parts of `docs/AGENT_BRIEF.md`; its content rules, code conventions, bidi rule and graphics-level rule stay.
CLAUDE.md section 2 (content) is absolute: men and boys only, no blood, kids never harmed or in a line of fire, no
religion, no gambling words, no drugs, no alcohol emphasis, no hostages, no real brands, all player text Hebrew.
Design source: `docs/plan/` (partC missions, partA world, partD ranks/money/officers, partE systems, partF UI/sound);
`01-canon.md` wins over the parts. Where the family gave no answer use the recommendation in `02-open-decisions.md`.

## What counts as done
- **Playable, not "data exists".** A thing is done when a player can reach it with the real keys in
  `res://world/game/game_world.tscn` and a headless test proves it through the same code path (real nodes, real input
  API such as `player.press_interact()`), not by emitting the final signal.
- No stubs, no "TODO later", no silently dropped requirement. If something truly can't be built here, say so plainly in
  your hand-off with the reason.
- Depth over surface: numbers, rules and little moments in the plan are requirements. Read the plan sections named in
  your task in full.

## Workflow (git worktrees)
- You work ONLY in your own worktree `/home/user/wt/<area>` (branch `w/<area>`, already created, `.godot` cache
  already there). Never touch `/home/user/brothers-game` or another worktree. Never push, never switch branches.
- Commit often to your branch (small commits, message says what and why, ends with
  `Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>`). Everything must be committed when you finish; the lead
  merges your branch.
- Files outside your area: keep edits small and purposeful, and list them in your hand-off (others edit in parallel).
  Prefer adding a new file + a small hook. Never reformat or reorder files you don't own.
- Strings: rows in `localization/parts/<area>.csv` (`keys,he`), then `python3 tools/merge_strings.py` + `--import` so
  tr() works. `localization/strings.csv` and `*.translation` are regenerated on merge (never hand-edit; conflicts there
  don't matter).
  Dialogue lines: `data/dialogues/<area>.csv` (same columns as `data/dialogues.csv`; DialogueDB loads every file in
  that folder plus the old file - the mission-stage area adds this; until then use the old file's format).
- Do not add `.uid` problems: commit the `.uid` files Godot creates for your new scripts.
- Do not call any `mcp__` tool and never message the user. Your final message goes to the lead only.
- No network, no installs. Kill only processes you started.

## Checks (4 cores shared by about 8 agents - be thrifty)
- `godot --headless --path . --import` after new files/classes, then
  `godot --headless --path . -s res://tests/run_tests.gd -- <filter>` while you work, and the full suite with
  `tools/ci/test_parallel.sh 2` only before you finish. `python3 tools/content_check.py` must say 0 findings.
- Godot runs as fast as possible with fixed time steps: `godot --headless --fixed-fps 30 --path . ...` - use it for every
  simulated play-through (a 5 minute chase takes seconds).
- Keep each unit test under ~2 s. Put anything longer in `tests/play/` (see "Play tests").
- Pictures: `xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy
  --resolution 1280x720 ...`. LOOK at your pictures (Read tool) and fix what looks wrong: floating parts, z-fighting,
  wrong scale, reversed Hebrew, dark interiors. Save at most 3 good ones as `docs/screenshots/<area>_*.png` (< 400 KB,
  e.g. 960x540).
- Read all errors and warnings in every output. Zero SCRIPT ERROR / ERROR lines caused by your code.
- `set -o pipefail`; give every command a timeout.

## Performance rules
Target: old Intel iGPU, 8 GB RAM, 30 fps: low preset <= 500 draw calls, <= 250k triangles in any normal view. Merge static
geometry by material (WorldMeshBuilder), MultiMesh for repeats, visibility ranges on interiors and props, no extra real
lights beyond the budget, AI staggered (AILod), nothing heavy in `_process`.

## Look
Real-looking proportions and materials, not toy blocks: chamfers/trims where cheap, varied facades, dirt and wear through
the existing noise materials (`WorldMaterials`), correct human scale (door 2.1 m, floor 3-3.4 m, counter 1.05 m, chair
0.45 m). Real models may replace procedural ones later: keep model creation behind one function / class per kind so it can
be swapped.

## The city
`data/city/city_plan.gd` (`CityPlan`) is the master plan: districts, chunk owners, river, bridges, ring road, Highway 9,
rail, terrain height, and where streets must meet at district borders. Use its constants; ask for changes in the
hand-off instead of editing it.

## Landmarks
`world/landmarks/landmark.gd` (`Landmark`) is the base class for every place with an interior. Spots declared by
`get_spots()` become world locations `loc_<landmark_id>_<spot>`, registered for the whole city at start (also while the
landmark isn't built). A layout lists landmarks in `landmarks: Array[Dictionary]` =
`{id: StringName, script: String (res path), position: Vector3 (front centre, ground), yaw: float (0 = front looks +Z),
district: int}`; the generator leaves the lot as a paved slab and puts a box of `get_height()` into the HLOD;
`LandmarkManager` builds the landmark within ~160 m of the player (and of a mission that asks for it) and frees it beyond
~230 m. `InteriorKit` (`world/landmarks/kit/interior_kit.gd`) makes walls with door and window openings, floors, stairs,
doors, furniture, shelves, crates, counters.

## Missions
One script per mission in `missions/story/<id>.gd` (also side `s_<district>_<n>`, spy `spy_<n>`, partner `p_rafi_<n>` /
`p_meir_<n>`), class extends `MissionScript`. It holds the definition (texts, objectives, steps, rewards), the cast per step
and the scripted moments. `MissionStage` (GameWorld extension) runs it: brings the cast on stage per step, wires them to
MissionManager events, cleans up, restores from checkpoints and saves. `MissionBot` plays it.
Details and the full vocabulary: `docs/build/MISSIONS.md` (written by the mission-stage area).

## Play tests
`tests/play/run_play.gd -- <mission_id|all> [--shard=i/n]` boots the real game world headless (`--fixed-fps 30`) and lets
`MissionBot` play the mission: it walks/drives with the real controllers for the interesting parts (long trips between
places are shortened by moving him to ~25 m before the target), aims, tackles, cuffs, presses E, marks with T, gives
radio commands, answers dialogues and mini-games through their public input functions. Pass = mission completed, rewards paid, no
errors, everything the mission spawned is gone.

## Hand-off
`docs/handoff/<area>.md`, at most ~150 lines: what exists, public API with one example each, how to run, what was
verified (commands + results), known limits, edits outside your area, requests. Your final message to the lead: at most 40
lines, the same facts in short.
