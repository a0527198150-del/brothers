# Hand-off: player (stage 1, working ahead)

Author: player agent, 2026-12-12/13. Godot 4.7.2, Compatibility renderer. Built and tested in `/tmp/player/proj`
(a copy, as the brief asks); only the owned folders were copied back.

## What was built

| Area | Files |
|---|---|
| Shared components (`core/components/`) | `health_component.gd` (HealthComponent), `arrestable_component.gd` (ArrestableComponent), `perception_component.gd` (PerceptionComponent), `threat_component.gd` (ThreatComponent), `radio_identity.gd` (RadioIdentity), `interactable.gd` (Interactable), `hold_timer.gd` (HoldTimer), `arrest_tuning.gd` (ArrestTuning) |
| Procedural people (`actors/common/`) | `human_look.gd` (HumanLook resource + presets), `human_mesh_builder.gd` (HumanMeshBuilder: one skinned mesh, rigid weights), `human_model.gd` (HumanModel: Skeleton3D + procedural poses) |
| Test actors (`actors/common/`) | `test_suspect.gd` (TestSuspect), `test_suspect.tscn`, `test_boy.tscn` |
| Player (`actors/player/`) | `player_controller.gd` (PlayerController), `player_tuning.gd` (PlayerTuning), `player.tscn` |
| Test arena | `actors/player/test/player_test.tscn` + `player_test.gd` |
| HUD prompts (`ui/hud/`) | `prompts_hud.gd` (PromptsHud), `prompts_hud.tscn` |
| Tests (`tests/unit/`) | `test_components_arrest.gd` (10), `test_components_misc.gd` (8), `test_player_actions.gd` (8), `test_player_model.gd` (5) – 31 new tests |
| Strings | `localization/parts/player.csv` (19 keys, prefix `PLAYER_`) |
| Screenshots | `docs/screenshots/player_1.png` (officer, surrendered suspect, boy, prompt), `docs/screenshots/player_2.png` (cuffing with the hold ring), `docs/screenshots/player_3.png` (line-up: cadet, Rafi, officer, Meir, a boy) |

Every node tree is built in code; the `.tscn` files are tiny roots with a script.

## How to run and see it

```bash
cd <copy of the repo>
godot --headless --path . --import
godot --headless --path . -s res://tests/run_tests.gd            # 67 passed (36 foundation + 31 player)
godot --headless --path . --quit-after 200 res://actors/player/test/player_test.tscn
# play it (mouse look; Esc frees the mouse, a click captures it again):
godot --path . res://actors/player/test/player_test.tscn
# screenshots (stages itself, saves, quits):
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy \
    res://actors/player/test/player_test.tscn -- --shot=1 --out=/tmp/<you>/player_1.png      # or --shot=2 / --shot=3
```

The test arena: ground, a brick wall with a sidewalk, a high concrete wall (high cover), a low wall (low cover:
the officer crouches), crates, a 1.1 m fence to climb with Space, a suspect who always runs (left), a suspect
who always surrenders (right), and a boy. Keys as in CLAUDE.md §7.12: WASD, mouse / right stick, Shift sprint,
Space jump or climb, Ctrl crouch (toggle), C cover, V shoulder, G shout, F tackle (tap) / cuff (hold), E use.

## Player API (`PlayerController`, `actors/player/player.tscn`)

Origin at the feet. Exports: `tuning: PlayerTuning`, `arrest_tuning: ArrestTuning`, `look: HumanLook`
(patrol officer when empty), `input_enabled`, `capture_mouse`, `make_camera_current`.
Children made in `_ready()`: `Collision`, `Model` (HumanModel), `Health` (HealthComponent),
`RadioIdentity` (unit `&"player"`, call sign key `PLAYER_CALLSIGN`), `CameraRig/Pitch/SpringArm/Camera`
(top-level rig; spring arm collides with the world layer; cull mask `Constants.PLAYER_CAMERA_CULL_MASK`).
Physics: layer `PHYSICS_LAYER_CHARACTERS`, mask world + vehicles.

Signals:
- `shouted(origin, radius_m, line_key, kneel_command)` – G. Every ArrestableComponent within 20 m already got
  `receive_shout()`. `line_key` is `PLAYER_SHOUT_POLICE` ("משטרה! לא לזוז!") or `PLAYER_SHOUT_KNEEL` (second
  shout when someone has his hands up). Subtitle / voice line hook.
- `tackle_attempted(target, success)`, `cuff_started(target)`, `cuff_progressed(target, ratio)`,
  `cuff_cancelled(target)`, `suspect_cuffed(target)` – target is the suspect's body node.
- `interaction_started/progressed/completed/cancelled(interactable)`.
- `vehicle_enter_requested(vehicle)` – E on an Interactable of kind `enter_vehicle`; `vehicle` is its `target`
  (or the Interactable). No vehicle code here: the vehicle agent disables the player (`input_enabled = false`,
  hide) and takes over.
- `prompt_changed(action, text_key)` (`&""` = hide), `hold_progressed(ratio)` (negative = hide ring).
- `footstep(position, running)` – audio hook (the model emits one per foot plant).
- `cover_changed(in_cover)`, `crouch_changed(crouching)`, `shoulder_changed(right_shoulder)`,
  `wounded`, `revived`.

Methods (input calls them; missions, cut-scenes and tests may too): `try_shout() -> int`,
`press_takedown() -> bool`, `hold_takedown(delta) -> bool`, `release_takedown()`, `press_interact() -> bool`,
`hold_interact(delta) -> bool`, `release_interact()`, `revive(health = -1)`, `toggle_crouch()`,
`set_crouching(bool)`, `swap_shoulder()`, `toggle_cover() -> bool`, `set_facing_yaw(rad)`,
`set_view(yaw, pitch)`, `get_facing()`, `get_arrestables_in_radius(r)`, `find_tackle_target()`,
`find_cuff_target()`, `find_interactable()`, `get_prompt()`. Field `rng` (seed it for repeatable tackles),
`mode` (`Mode.NORMAL, LUNGE, TACKLE_RECOVER, FALLEN, CUFFING, INTERACTING, CLIMBING, WOUNDED`).

Rules implemented (CLAUDE.md §7.7, §7.8, partE §3): tackle only on a suspect in front (80° cone) within
2.5 m, chance 95 % / 75 % / 50 % by distance (≤1.5 / ≤2 / ≤2.5 m); good tackle = suspect down 4 s, cuffing then
takes 1 s; missed tackle = officer on the ground 1.5 s. Cuffing only on a kneeling or downed suspect, hold F
1.5 s; letting go, moving or walking away restarts it. A surrendered suspect who was not told to kneel has a
15 % chance to run when the officer comes within 4 m. Wounded: health 0 -> sits / crawls slowly, no actions,
`revive()` gets him up with 40 (normal difficulty value; pass another for easy / hard).
Kids: never a tackle or cuff target (the component refuses too); a shout makes a boy step back 1.5 m; E = talk.

## Components (`core/components/`) – how the world and missions use them

A person scene = body + `HumanModel` + components (composition). Components never call their parent; the owner
connects their signals. Numbers are exports (defaults from partE / CLAUDE.md) or `ArrestTuning`.

- **ArrestableComponent** (group `&"arrestable"`; officers find people through it). `State`: `FREE,
  SURRENDERED, KNEELING, FLEEING, DOWN, CUFFED`. Exports `is_child`, `surrender_chance`, optional `threat`
  (then the partE §3.2 score decides), `tuning`, `body`. Methods `receive_shout(origin, kneel) -> ShoutResponse`,
  `notify_officer_approach(distance)`, `can_be_tackled()`, `can_be_cuffed()`, `apply_tackle(success)`,
  `begin_cuff()`, `advance_cuff(delta)`, `cancel_cuff()`, `get_cuff_duration()`, `get_cuff_ratio()`,
  `force_state(state)` (kids stay FREE), `is_arrested()`, `tick(delta)`. Signals `state_changed`,
  `shouted_at`, `tackled`, `cuff_started`, `cuff_progressed`, `cuff_cancelled`, `arrested`, `stepped_back`.
  Missions: connect `arrested` for "arrest the target"; a clean arrest checks that no suspect ended FLEEING.
- **HealthComponent**: `max_health` 100, regen 5/s after 6 s, `damage_multiplier`, `can_regen`;
  `take_damage()`, `heal()`, `revive(health)`, `get_ratio()`; signals `health_changed`, `damaged`, `wounded`,
  `revived`. No death: 0 = wounded (suspects: "wounded and out of action", owner shows it).
- **ThreatComponent**: facts (`has_weapon`, `severe_crime`, `professional`, `vehicle_nearby`, `is_hurt`) and the
  partE §3.2 weights; `compute_surrender_score(aimed_at, extra_officers, dog_near, cornered, dark_alley)`,
  `choose_response(score, can_flee) -> Response.SURRENDER / FLEE / FIGHT` (stage 1 treats FIGHT as FLEE).
- **PerceptionComponent**: view cone + distance + line-of-sight ray on the world layer, close "hearing";
  `targets` array, staggered checks (`check_interval_s`); signals `target_seen`, `target_lost`;
  `last_known_positions`; static `is_in_cone(...)`.
- **RadioIdentity**: `unit_id`, `callsign_key`, `name_key`, `role`; `set_callsign()`, signal `callsign_changed`.
- **Interactable** (Node3D, group `&"interactable"`): `kind` (`use, talk, search, first_aid, install_camera,
  repair, enter_vehicle, door`), `prompt_key`, `hold_seconds` (negative = by kind: 2 / 4 / 10 / 20 s from
  `Constants.HOLD_*`, tap otherwise), `range_m`, `enabled`, `target`. Signals `interaction_started`,
  `interaction_progressed`, `interaction_completed(actor)`, `interaction_cancelled`. Put one under a door,
  a car door (kind `enter_vehicle`, `target` = the car), a camera pole, a wounded suspect (first aid) etc.
- **HoldTimer** (RefCounted): shared hold timing (`start`, `advance`, `cancel`, `get_ratio`).
- **ArrestTuning** (Resource): all arrest numbers; `ArrestTuning.get_default()`, `get_tackle_chance(d)`.

## Procedural people (`actors/common/`)

- `HumanLook` (Resource): `age` (ADULT / BOY), `height_m`, `build`, `skin_tone`, `hair_style`, `hair_color`,
  `beard`, `outfit` (POLICE, CADET, CIVILIAN, DETECTIVE, LEATHER_COAT), `shirt_color`, `long_sleeves`,
  `pants_color`, `jacket_color`, `has_jacket`, `shoes_color`, `hat` (NONE, POLICE_CAP, FLAT_CAP, KNIT_CAP,
  BALL_CAP), `hat_color`, `rank_stripes`. Presets: `police_officer(rng)`, `cadet()` (rank 1: light blue
  shirt, no cap – partB table), `partner_rafi()` (grey jacket over the uniform), `partner_meir()` (black
  leather coat, big build), `random_civilian(rng)`, `random_suspect(rng)`, `random_boy(rng)` (1.36–1.58 m).
  Men and boys only; every look follows the content rules of CLAUDE.md §2.
- Police uniform: dark navy shirt and trousers, peaked cap with black band, visor and silver cap badge, silver
  shield badge on the left chest, silver name bar, shoulder boards with silver rank stripes, blue shoulder
  patches with a silver rim on both sleeves, radio on the chest, duty belt with silver buckle, holster, pouch.
- `HumanMeshBuilder.build_mesh(look)`: one skinned `ArrayMesh`, rigid weights (one bone per vertex), surface 0 =
  vertex colours (matte), surface 1 = silver metal; about 3,000 vertices. Meshes are cached by
  `look.get_signature()`, so equal looks share one mesh. **Draw calls: 2 for police, 1 for a civilian without
  metal parts** (plus the same again in the shadow pass) – inside the ≤ 12 budget.
- `HumanModel` (Node3D, faces -Z): builds `Skeleton` (17 bones) + `Body`. Set `move_speed` (m/s, negative =
  backwards), `crouching`, `set_pose(Pose.X)`. Poses: `LOCOMOTION` (idle breathing / walk / run by speed,
  crouch walk), `HANDS_UP`, `KNEEL_HANDS_ON_HEAD`, `KNEEL_CUFFED`, `STAND_CUFFED`, `PRONE`, `PRONE_CUFFED`,
  `SIT_WOUNDED`, `LUNGE`, `KNEEL_WORK`, `STAND_WORK`, `SHOUT`, `CRAWL`. Blends smoothly (`blend_rate`);
  `snap_pose()`; `anim_interval_s` for cheap far updates; signal `footstep(left_foot)`;
  `get_bone_global_position(bone)`.
- `TestSuspect` (`test_suspect.tscn`, `test_boy.tscn`): the components wired together; exports `is_child`,
  `surrender_chance`, `may_flee_on_approach`, `flee_speed` (4.8, slower than the officer's sprint 6.2),
  `flee_area_radius`, `look_seed`, `look`; signals `arrested`, `searched`, `talked`. Runs away along open
  ground (12 ray-checked directions, re-planned every 0.3 s).

## HUD prompts (`ui/hud/prompts_hud.tscn`)

`PromptsHud.attach_player(player)` connects prompt, ring and shout subtitle. `show_prompt(action, text_key)`
-> "[F] לאזוק" / "[B] לאזוק" via `GameState.get_action_prompt()` and the key `PLAYER_PROMPT_BRACKETS`
(refreshes on `GameState.input_device_changed`), `set_progress(ratio)` (ring above the prompt),
`show_subtitle(key)`, static `format_prompt(action, key)`. The HUD agent may move the subtitle into its own
subtitle system later.

## What was verified (commands and results)

| Check | Result |
|---|---|
| `godot --headless --path . --import` (strings merged into a temp copy) | no errors, no warnings |
| `godot --headless --path . -s res://tests/run_tests.gd` | 67 passed, 0 failed (one expected foundation warning) |
| Strict copy: every `debug/gdscript/warnings/*` = error except `return_value_discarded` (the foundation code also discards returns), import + all tests + the arena scene | 67 passed, no script errors, scene exit 0 |
| `godot --headless --path . --quit-after 200 res://actors/player/test/player_test.tscn` | exit 0, no output besides the banner |
| xvfb screenshots `--shot=1`, `--shot=2`, `--shot=3` | looked at: officer in dark blue with cap, cap badge, chest badge, name bar, belt; suspect with hands up; boy; prompt "[G] על הברכיים"; cuffing pose with ring at 60 % and "[F] לאזוק"; line-up of all presets. Polished after looking: lighting of the arena, colour space of the vertex colours, uniform blues, shoulder shape, boy hair colours |
| `python3 tools/content_check.py --strict` (copy with these files and the merged strings) | 61 files, 0 findings, 0 warnings – OK |

Tests cover: hold timer frames, cuff 1.5 s and 1 s after a tackle, release restarts, down 4 s then kneel,
missed tackle, tackle chances, kids never tackled / cuffed / forced, shout radius 20 m and the second shout,
tackle range 2.4 m yes / 2.6 m no / behind no, full tackle-then-cuff with physics, search hold 2 s,
enter-vehicle signal, wounded / revive, prompt key, health regen, threat score, interactable times,
perception cone, model draw calls, every pose, boy sizes, mesh cache, footsteps.

## Known problems and notes

- Animation is procedural and simple (no IK): feet can slide a little on slopes and when turning on the spot;
  climbing is a scripted 0.6 s move over obstacles of 0.35–1.25 m.
- Cover is basic: snap to the wall in front (or where the camera looks), slide along it, crouch behind low
  cover, auto shoulder swap; no peeking or cover-to-cover yet (needs aiming / weapons, stage 2).
- The suspect's flee logic avoids walls with rays only (no navmesh); fine for open ground and the test arena.
- Shout reaches people through walls (radius only), as partE gives no line-of-sight rule for the shout.
- Ctrl crouch is a toggle.
- Vertex colours are converted to linear in the builder (`vertex_color_is_srgb` = false), so the result does
  not depend on how a renderer treats that flag; colours in `HumanLook` are ordinary sRGB values.
- Skinning on a real old iGPU not measured here (llvmpipe only).

## For the lead to merge

1. `localization/parts/player.csv` (19 keys, `PLAYER_*`) -> `python3 tools/merge_strings.py`, then import.
   `PLAYER_PROMPT_BRACKETS` = "[{key}] {action}" gives the "[F] לאזוק" form of partF; the foundation's
   `PROMPT_FORMAT` ("{key} – {action}") is left as it is.
2. No new autoloads, project settings or input actions (uses the foundation's `move_*`, `sprint`, `jump`,
   `crouch`, `cover`, `shoulder_swap`, `shout`, `takedown_cuff`, `interact`, `look_*`, `pause`).
3. Proposed constants (now exports in `ArrestTuning` / `PlayerTuning`; move to `core/constants.gd` or `data/`
   if you prefer): `SHOUT_RADIUS_M` 20, `TACKLE_RANGE_M` 2.5, `TACKLE_CHANCES` 0.95 / 0.75 / 0.5 at
   1.5 / 2 / 2.5 m, `TACKLE_DOWN_S` 4, `TACKLE_FAIL_RECOVER_S` 1.5, `CUFF_AFTER_TACKLE_S` 1.0,
   `CUFF_RANGE_M` 1.6, `FLEE_ON_APPROACH_CHANCE` 0.15 within 4 m, `KID_STOP_DISTANCE_M` 3, `KID_STEP_BACK_M` 1.5,
   `PLAYER_WALK_SPEED` 2.6, `PLAYER_SPRINT_SPEED` 6.2, `PLAYER_REVIVE_HEALTH` 40 (normal difficulty).
4. Scene path for menus / world: `res://actors/player/player.tscn` (player), `res://actors/player/test/player_test.tscn`
   (arena).
