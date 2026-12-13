# Hand-off: AI (suspects, partners, gang kids, behaviour trees)

Area `ai`, session 2 (13.12.2026). Built and tested in `/tmp/ai/proj`, copied back into the owned folders only.
Beehave can't be downloaded, so the behaviour trees are our own small typed library in `core/bt/`.

## What was built

- **`core/bt/` – behaviour-tree library (typed, unit-tested).** `BTNode` (status SUCCESS / FAILURE / RUNNING,
  `reset()` aborts a running node), `BTSequence` (memory by default; `BTSequence.new(name, true)` is *reactive*:
  the conditions in front of a running action are checked again every tick, and the action is aborted when one
  fails), `BTSelector` (reactive priority, aborts the branch it leaves), `BTInverter`, `BTCondition` (Callable),
  `BTAction` (Callable + optional abort Callable), `BTCooldown`, `BTUtilitySelector` (scored choices, `pick_best`),
  `BTBlackboard` (typed getters), `BTRunner`.
  `AILod`: distance-staggered thinking per actor – ≤ 40 m every 0.1 s, 40–120 m every 0.5 s, beyond = no node
  work (`Constants.AI_*`), think delta capped at 1 s.
  `AISteering`: local steering on ray probes (12 directions, the body's two shoulder lines too, so no catching on
  corners), keeps going round an obstacle on the same side until the way is open (no dithering at a car or a wall),
  stuck detection with a side-step, follows `NavigationServer3D` paths automatically when the world map has
  regions (`use_navigation_map`).
- **`actors/criminals/` – the suspect** (`suspect.tscn`, `Suspect`, config in `SuspectConfig`).
  On the shout (G) the ArrestableComponent asks the suspect (new hook, below), and the suspect gathers the
  facts of the moment into the blackboard (officers within 15 m, a police dog within 10 m, cornered = fewer than
  2 open directions, dark alley at night, getaway car within 15 m, hurt, aimed at, earlier shouts) and runs a
  `BTUtilitySelector`: **surrender** (partE §3.2 score ≥ 70; cornered and unarmed or ≥ 40), **flee on foot**, **flee by car**
  (a node in group `suspect_vehicles` within 15 m or `config.vehicle`; gets in at the driver door, a simple
  kinematic `GetawayDriver` drives away and bails out when blocked), **hide** (a spot hidden from the officer
  behind world geometry; found within 3.5 m or seen → runs), **fight** (score < 40 and armed or brave; melee, or
  shooting only if `armed` and `may_shoot`; never with a kid in the line – `KidSafety`; gives up below 50 %
  health or when suppressing fire wore his courage down). Bosses try to run before they give up.
  Hands up (faces the officer), kneels on the second G; the run on approach (partE §3.3) comes from
  ArrestableComponent, the "uncuffed and left alone 20 s → may run" (partE §4.1, 50 %, no officer within 6 m)
  from the suspect. Tackle / cuff are the player's existing F code.
  Health 0 = **"פצוע ומנוטרל"**: sits holding his arm (`SIT_WOUNDED`), white bandage icon (`BandageIcon`,
  drawn in code), never attacks, cuffed as usual. Nothing graphic, no death.
  After cuffing: one Interactable (`SuspectHandle`) – **hold E 2 s = search** (reports each `items` entry as
  `collected`), **tap E = escort** (follows at the officer's right shoulder, lets go beyond 6 m). Near a police
  car (group `police_vehicle`, within 9 m) a **rear-door point** (`RearDoorPoint`, child "AIRearDoor") appears:
  E there puts him in (1 seat in a patrol car, 6 in a car in group `prisoner_van`).
  Escape: running modes beyond `escape_distance_m` (60) from the player for `escape_after_s` (60) →
  `MissionManager.notify_escape`. Arrest → `MissionManager.notify_arrest(suspect_id)` by itself.
  Archetypes: thief, gang_member, smuggler, boss_guard, professional, boss (numbers in `SuspectConfig`).
- **`actors/officers/` – partners** (`partner.tscn`, `Partner`, `PartnerProfile`): Rafi (נשר 2, discipline 8,
  marksman), Meir (נשר 3, discipline 5, fast, strong), recruited officers `officer_<n>` (seeded profile and
  look). Brain (reactive selector, highest first): hit → kneel 20 s → back at full health (never dies) ·
  riding in the car · **help the wounded player up** (runs, 2 s kneeling, `player.revive()`; time limit
  60 / 30 / 15 s and health 60 / 40 / 25 by `GameState.difficulty`; faster after "שוטר נפגע!") · get into the car ·
  **take cover** when a suspect fights within 25 m (spot hidden from him, hugging the crate / car / wall,
  crouched) · orders · follow (slot behind the player's shoulder, runs when far).
  Listens to `RadioSystem.command_issued` (recipients all / partners / own id) – the wheel's ack line is
  RadioSystem's; marks come from `RadioSystem.get_mark()`. Orders: follow_me, move_to (reports "בעמדה"), hold,
  guard, wait_signal (crouched), arrest_marked / pursue (shout → kneel → cuff; tackles a runner within 1.8 m;
  never a kid – kids are not found as targets), transport (takes the nearest cuffed suspect by the arm to the
  nearest police car's rear door), search_building (walks round the mark, reports clean), cover_me (+ non-lethal
  suppressing fire), flank, hold_fire ("אל תירו": no fire until the next cover_me), neutralize_marked (sneaks
  behind, cuffs), distract (`noise_made` signal), quiet_follow (15–25 m behind), breach_door (1.5 s) /
  pick_lock (6 s) (`door_opened` signal), return_patrol / return_station, well_done (mood +5, once per game hour).
  **Y / N**: when a suspect runs within 25 m while following, one partner (shared: one question per runner)
  opens `RadioSystem.open_request("AI_REQ_CHASE")`; discipline ≥ 6 asks again once before the timeout;
  discipline ≤ 3 goes without asking. Y = pursue.
  **Suppressing fire** (partE §1.5) does no damage: it lowers the fighter's courage; it is blocked – with a
  radio line – when a kid is in the line (`KidSafety`), when the player or another officer is in the line, on
  "don't shoot", or when the target has his hands up. Partners ride in the car as hidden passengers.
- **`actors/kids/kid_brain.gd` + `gang_kid.tscn` – gang kid** (`KidBrain`): a boy (HumanLook.random_boy), group
  `kids` + `gang_kids`, `ArrestableComponent.is_child = true` (never tackled, never cuffed; a shout only stops
  him). Hangs around, runs when an officer is within 14 m or a police car within 25 m, **stops within 3 m**
  (out of breath), E = **talk** (Interactable kind talk): the partner says on the radio "זה ילד... אני לוקח אותו
  בחזרה למועדון לגבריאל", trust in his district +2 (`CrimeSystem.apply_trust_event("youth_club_activity")`), he
  walks home / to the club and leaves the street. Goes home after 19:30. Never armed.
- **`actors/kids/kid_safety.gd` – `KidSafety.is_kid_in_line(from, to) -> bool`**: the one shared trigger block.
  A kid = any Node3D in group `kids` (court boys, lookouts, crowd boys, gang kids) or the body of an
  ArrestableComponent with `is_child`; hidden kids count too (fail-safe). The line is a tube 1.2 m wide at the
  muzzle that widens 3 cm per metre and continues 15 m past the target (where a miss goes). Every AI shot uses
  it; **the player's weapon code must call it too** (see requests).
- **`actors/actor_factory.gd` – `ActorFactory`** (static): `spawn_suspect(config, parent) -> Suspect`,
  `spawn_partner(id, parent, at, yaw) -> Partner`, `spawn_gang_kid(parent, at, district, home, seed) -> KidBrain`,
  `register_player(player)`, `register_police_car(car)`, `link_world(world)` (both of these for a node with
  `player` / `world_root`), `find_world_above(node)`, `partners_board(tree, vehicle)`, `partners_leave(tree)`.
  On the first spawn, when nobody put a player in group `player` yet, the factory finds the GameWorld above
  the parent (a node whose `player` property holds a Node3D) and links it, so suspects and partners see the
  player even before the extension below is listed.
- **`actors/officers/ai_world_link.tscn` – GameWorld extension** (`bind_world(world)`): puts `world.player`
  in group `player` and every `PoliceCar` under `world.world_root` in group `police_vehicle` (now and on
  `world_ready`), and boards / unboards the partners on `player_entered_vehicle` / `player_exited_vehicle`.
- **`actors/test/ai_playground.tscn`** (dev): ground, crates, the player, Rafi and Meir, three suspects, a police
  car, a gang kid. Static builders used by the tests. `-- --shot=<name> --out=<png>` plays one real situation
  with the ordinary player camera and saves a screenshot.
- **Strings**: `localization/parts/ai.csv` (25 keys: prompts, partner radio lines, the chase request, the kid
  line; Hebrew, masculine, no numbers or Latin in parentheses). Partner lines carry no call sign of their own
  (the radio HUD already shows "רפי:" / "מאיר:"), like the RADIO_ACK lines, so one recorded line fits every
  partner.
- **Voice rows**: `data/voice/parts/ai.csv` – the 19 radio lines (speaker rafi; the recruit's chase line
  officer) for the audio area's builder. Checked in the copy: the builder made all 19 (none skipped) and
  RadioSystem finds their line ids.

## How to run and see it

```
cd <copy>; godot --headless --path . --import
godot --headless --path . -s res://tests/run_tests.gd -- test_ai_     # 49 AI tests
godot --path . res://actors/test/ai_playground.tscn                   # watch it (WASD, G shout, F, E)
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
    res://actors/test/ai_playground.tscn -- --shot=surrender --out=/tmp/ai_surrender.png
#   shots: surrender, kneeling, tackle, partner_cover
```

Screenshots (default settings, ordinary player camera, real AI – nothing posed by hand):
`docs/screenshots/ai_surrender.png` (thief with hands up after G; Rafi and Meir within 15 m lift his score to 70 or more),
`ai_kneeling.png` (second G), `ai_tackle.png` (F on a runner: he is on the ground),
`ai_partner_cover.png` (an armed guard fights at 17 m; Rafi and Meir crouch behind the crates).

## Navigation: measured, steering chosen

| What (this build machine, headless) | Result |
|---|---|
| Run-time navmesh bake, 100 × 100 m, 60 buildings, cell 0.25 m | 55–64 ms, 763 polygons, main thread |
| → one 500 × 500 m chunk (25 × the area) | ≈ 1.4–1.6 s per chunk here, several s on the family's old CPU, again for every streamed chunk |
| One think of 20 actors (10 suspects, 6 officers, 4 kids, all < 40 m) | 0.45–0.58 ms (≈ 0.027 ms per actor) |
| One frame of the same 20 (LOD think + steering + move_and_slide) | 0.26–0.31 ms |
| 20 actors beyond 120 m (abstract) | 0.05–0.07 ms per frame, models hidden |

Run-time baking would stall the streaming on the target PC, so the AI steers on probes. Chases happen on open
streets and yards, which probes handle well (tested: round a crate, round a car to its far door). For long
detours the world can do either of two cheap things later: bake navmeshes **offline** in the chunk generator
(the AI follows them automatically when the navigation map has regions), or give suspects
`Suspect.flee_point_provider = func(from: Vector3, threat: Vector3) -> Vector3` that returns the next sidewalk /
lane-graph point away from the threat. The model animation cost (`HumanModel`) is not in these numbers: it
runs in the model's own `_process` (visuals / player area); AILod lowers it at mid range and hides the model
beyond 120 m.

## What was verified

- `godot --headless --path . --import`: clean.
- Whole suite in the copy, after taking in the audio area's copy-back (04:50 UTC): **353 passed, 0 failed**
  (AI: 49 – `test_ai_bt` 14, `test_ai_suspect` 10, `test_ai_partner` 16, `test_ai_kids` 6, `test_ai_perf` 3).
  Existing arrest component tests pass after the hook below.
- AI tests use the real `PlayerController` and the real RadioSystem / CrimeSystem / GameState autoloads, with
  simulated time (`set_manual_step(true)` + `step(1/60)`).
- `python3 tools/content_check.py`: 353 files, 0 findings, 0 warnings. `python3 tools/merge_strings.py` and
  `python3 tools/voice/build_voice_lines.py` run in the copy (their outputs are not copied back).
- Headless run of the playground for 600 frames: no errors. The four screenshots were looked at.

## Known problems and limits (honest)

- **Not built (content and time):** the rare "פצוע קשה" (hold E 4 s first aid + ambulance) and the "לא שרד"
  radio line. Health 0 is always "wounded and out of action". Nothing in the AI can kill anyone.
- Escorted suspect slides in the `STAND_CUFFED` pose (no walk-cuffed animation in HumanModel).
- The player is not slowed while escorting (player area).
- Partners in a car are hidden at the car's position (PoliceCar has no seats / passenger API).
- `GetawayDriver` is a simple kinematic driver, not the traffic system; it moves a VehicleBody3D as a frozen
  kinematic body. When it is blocked for 2.5 s the suspect gets out and runs (or gives up near an officer).
- Steering is local: a target far behind a long building may be reached slowly (stuck side-step) until the
  world gives a navmesh or flee-point provider (see above).
- AI numbers are proposals for balancing and live in `SuspectConfig` (per archetype) and as constants at the top
  of `Partner` / `KidBrain` – not in `data/` Resources yet.
- Suppressing fire checks kids (all of them, group `kids`), the player and officers, but not adult
  pedestrians: the crowd puts them in no group. It does no damage, so nobody can be hurt by it.
- Partners ignore the wheel's `surround` and `spikes` (no behaviour yet); `roadblock` = stand at the mark, no car.
  `plate_check`, `install_camera`, `repair_camera` and the `call_*` commands belong to other systems
  (cameras / dispatch) and are ignored by partners.
- Recruited officers have the fallback call sign "סיור" until the officers system registers them with a
  number (`RadioSystem.register_unit` before spawning keeps theirs). They answer "all" and their own id on
  the wheel; "partners" is Rafi and Meir only.
- In 2 of 7 full-suite runs Godot printed "1 RID allocations of type DummyMesh were leaked at exit" after the
  summary (an exit-time message of the headless dummy renderer; all tests passed both times). Never in 8 runs
  of the AI tests alone, never in 4 full runs without them. Not found; a guess is the static mesh cache in
  `human_mesh_builder.gd` together with suspects' random looks (no `look_seed`). Harmless for the game.

## Files outside my area that I changed

- `core/components/arrestable_component.gd` (player area): new optional `surrender_decider: Callable`
  (`func() -> bool`) checked first in `_decide_surrender()`. Empty = the old behaviour; all old tests pass.
  **Please keep it when the player area copies its version back.** The suspect sets it by name, so without
  it everything still compiles, but the shout is decided by the component alone (no fight / hide / car
  choice), Godot warns "Suspect: ArrestableComponent has no surrender_decider", and 7 AI tests fail –
  checked in a scratch copy with the old component.
- New file `data/voice/parts/ai.csv` in the audio area's folder for other areas' voice rows (the way
  `docs/handoff/audio.md` asks for it), and an empty `data/voice/parts/.gdignore` beside it: without it Godot
  imported the CSV as a translation (two `.translation` files). The folder is read only by the Python builder,
  like `localization/parts/` (which has the same `.gdignore`). Nothing of the audio area was changed.

## For the lead / other areas (requests)

1. **GameWorld**: `spawn_suspect(config)` → `ActorFactory.spawn_suspect(config, world_root)`;
   `spawn_partner(id)` → `ActorFactory.spawn_partner(id, world_root, <beside the player>)`.
   Add `res://actors/officers/ai_world_link.tscn` to `data/world/game_world_extensions.tres` – it is what makes
   the partners get in and out of the car with the player (or call `ActorFactory.partners_board` /
   `partners_leave` on the vehicle signals yourself). The player and the police cars are linked by the factory
   on the first spawn anyway.
2. Police cars must be in group `police_vehicle` (LIFE's lookouts and my rear door use it); the extension does
   it for `PoliceCar` nodes. The station's prisoner van (later) goes in group `prisoner_van` too.
3. **Missions**: AI suspects report `arrested` (MissionManager.notify_arrest), `escaped`, `collected` (search
   finds) and `loaded` themselves – do **not** also call `MissionManager.connect_arrestable` on them (double
   count), or pass `"report_to_mission": false` in the config.
4. **Player area**: when the player's weapons arrive (rank 3), call `KidSafety.is_kid_in_line(muzzle, aim_point)`
   before every shot and block the trigger. Optionally slow the player while `Suspect.escort_officer == player`.
5. **Visuals**: a walk-cuffed pose (STAND_CUFFED + legs) for escorting.
6. **Strings and voice**: after merging `localization/parts/ai.csv` (`python3 tools/merge_strings.py`, then
   `--import`), run `python3 tools/voice/build_voice_lines.py` so the 19 rows of `data/voice/parts/ai.csv` get
   into `data/voice/voice_lines.csv` (the audio area's file, so I did not copy it). Until then the AI radio
   lines are subtitles only.
7. Groups the AI reads (please keep): `player`, `police_officers` (partners join it), `partners`, `suspects`,
   `suspect_vehicles`, `police_vehicle`, `prisoner_van`, `police_dogs` (the dog later: +25 to surrender),
   `kids`, `gang_kids`, `markable` (a marked node by name for arrest / distract orders).
8. New class names: `BTNode`, `BTComposite`, `BTSequence`, `BTSelector`, `BTInverter`, `BTCondition`, `BTAction`,
   `BTCooldown`, `BTUtilitySelector`, `BTBlackboard`, `BTRunner`, `AILod`, `AISteering`, `Suspect`,
   `SuspectConfig`, `SuspectHandle`, `RearDoorPoint`, `GetawayDriver`, `BandageIcon`, `Partner`, `PartnerProfile`,
   `KidBrain`, `KidSafety`, `ActorFactory`, `AIWorldLink`, `AIPlayground`.
