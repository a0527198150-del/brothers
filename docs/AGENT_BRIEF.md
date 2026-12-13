# Brief for every build agent – "משטרת טרומדוור" (Trumdor Police)

Read this whole file before you touch anything.

## What we are building
A 3D open-world police game in Hebrew for Windows, built in Godot 4.7.2 (Compatibility renderer).
The full design is in `docs/plan/` (Hebrew). The technical rules are the ```markdown block at the end of
`docs/plan/partG-tech-build.md` (section "הוראות בנייה ל-Claude Code") – it becomes CLAUDE.md. Where this brief
and that block differ, this brief wins (it reflects what this build machine can do).

## Machine and tools
- Repo working copy: `/home/user/brothers-game` (git; the lead commits – you do NOT commit or push).
- Godot: `/usr/local/bin/godot` = Godot 4.7.2 stable official, Linux x86_64. Export templates for
  windows_release_x86_64 and web (nothreads + threads) are installed.
- Headless check: `cd /home/user/brothers-game && godot --headless --path . --import` (first time / after new
  assets), then `godot --headless --path . --quit-after 120 res://path/scene.tscn` or a test script with
  `godot --headless --path . -s res://tests/run_tests.gd`. Read ALL errors and warnings in the output and fix them.
- Screenshots (real rendering via Mesa llvmpipe, slow but works):
  `xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 res://some_scene.tscn`
  plus a small script that waits N frames, saves `get_viewport().get_texture().get_image().save_png(...)`
  and quits. Look at your PNGs with the Read tool. Expect low fps on this machine; that is fine.
- No network downloads of assets: kenney.nl, polyhaven, ambientcg, fonts.google.com and GitHub raw are blocked
  here. Do not try other hosts to get around that. Everything visual is built procedurally in code (meshes,
  materials, shaders, noise textures) or drawn by Python (PIL is NOT guaranteed; plain Python can write
  PNG/WAV with zlib/struct/wave). Sounds are synthesized (Python `wave` + math) into `audio/`.
- Do not install anything (no apt, no pip, no npm), do not change system settings.
- Only files in the repo. Never write outside `/home/user/brothers-game` except temp files in `/tmp/<yourname>/`.

## Content rules (absolute)
- All player-facing text Hebrew, via `tr("KEY")` with keys in `localization/strings.csv` (columns `keys,he`).
  Never hard-code Hebrew in code or scenes.
- Men and boys only. No women or girls of any age anywhere: models, crowds, drivers, pictures, posters, names,
  voices, text. A person in text is always masculine.
- No blood, no gore, no death shown. Kids never harmed and never in the line of fire.
- No religious content or houses of worship, no gambling/casino/lottery (not even the words), no drugs,
  no alcohol emphasis, no hostages, no real brands/logos/company names. Instrumental music only.
- Haredi-family tone. Game name "משטרת טרומדוור". Police emblem: silver badge, police cap on top,
  crossed pistol and rifle in their own colours, text "משטרת טרומדוור".

## Code conventions (from the plan, enforced)
- GDScript only, static typing everywhere (`var x: float = 0.0`, `func f(a: int) -> void:`).
- snake_case files/folders, PascalCase `class_name`, UPPER_SNAKE constants, past-tense signals.
- No magic numbers: gameplay numbers in `core/constants.gd` or Resources under `data/`.
- Signals between systems; children never call parents. Composition over inheritance.
- Autoloads hold data/ids only, never world Nodes.
- Short `_process`; heavy work on timers/staggered.
- Scenes: keep `.tscn` files small and valid; prefer building node trees in code from a tiny root scene when
  that is simpler and safer. Every `.tscn`/`.tres` you write by hand must load without errors headless.
- Performance target: old Intel iGPU, 8 GB RAM, 30 fps. Compatibility renderer only. No SSAO, SSR, SDFGI,
  VoxelGI, volumetric fog, Decals, compute shaders. Few draw calls (MultiMesh for repeated props),
  few lights (night: emissive materials + max 8 point lights near camera), no shadows for point lights.

## Shared files – ownership
- `project.godot`, `autoload/*` stubs, `core/constants.gd`, `localization/strings.csv`: owned by the lead.
  If you need a new autoload, project setting, input action or constant, DO NOT edit those files – put it in
  your hand-off note (see below) and, for strings, write your rows to `localization/parts/<area>.csv`
  (same `keys,he` header). The lead merges them. Exception: the foundation agent creates these files.
- Each agent owns only its own folders (named in its task).

## Hand-off note
When done, write `docs/handoff/<area>.md`: what you built, file list, how to run/see it, what you verified
(commands + result), known problems, anything the lead must merge (settings, actions, autoloads, strings).
Your final message to the lead: a short summary of the same.

## Parallel work (important)
Several agents run at the same time. Do NOT run Godot inside `/home/user/brothers-game` (concurrent imports
corrupt `.godot/`). Instead:
1. `mkdir -p /tmp/<area> && cp -r /home/user/brothers-game /tmp/<area>/proj && rm -rf /tmp/<area>/proj/.git`
2. Work, import, test, screenshot inside `/tmp/<area>/proj`.
3. When done, copy ONLY the folders/files you own back into `/home/user/brothers-game` (plus your
   `localization/parts/<area>.csv` and `docs/handoff/<area>.md`, and screenshots into `docs/screenshots/<area>_*.png`).
   Never overwrite files you don't own there.
Hard deadline: run `date -u`; your hand-off must be copied back by 01:00 UTC. Plan your work to fit, keep it
working and tested at each step, and stop adding features in time to verify and copy back.
Read `docs/handoff/foundation.md` for the exact APIs (autoloads, input action names, buses, shader globals, constants).

## Hebrew with numbers (bidi)
Don't put numbers or Latin words inside parentheses in a Hebrew line ("(FPS 60, 25.5 קמ״ש)" renders out of order). Put the number after a colon, or in its own Label, or wrap it with U+200F (RLM) marks. Check every Hebrew+number line in a screenshot.

## Graphics levels (decided by the user, 13.12)
Two levels: "רגילה" = Compatibility (the default for the family PC, all §9 limits apply) and "גבוהה" = Forward+ (SSR, SSAO, SDFGI, volumetric fog, soft shadows, more lights), chosen in settings, takes effect after restart, falls back automatically to רגילה. See core/graphics/graphics_level.gd and docs/handoff/look.md. HIGH-only effects are turned on only when Forward+ is really running; every material must work in both. The "Compatibility only / no SSR..." rules in CLAUDE.md apply to רגילה.

## Session 2 (13.12 morning) – overrides
- The "hard deadline 01:00 UTC" above is replaced: your hand-off must be copied back by **07:30 UTC 13.12**
  (check `date -u` often). Keep the game working and tested at every step; stop adding features at 07:00 UTC
  and verify, then copy back. A smaller thing that works beats a bigger thing that half works.
- Tests: add unit tests for every formula or rule you write (`tests/unit/test_<area>_*.gd`, see
  `tests/test_case.gd`). The whole suite must still pass in your copy before you copy back.
- Content check: `python3 tools/content_check.py` must report 0 findings in your copy.
- Strings: `localization/parts/<area>.csv`, then in your copy run `python3 tools/merge_strings.py` so tr() works
  there; do NOT copy `localization/strings.csv` back (the lead merges).
- Screenshots of what you built (xvfb, default "רגילה" settings, ordinary in-game camera, nothing staged) into
  `docs/screenshots/<area>_*.png` – they are shown to the family as honest previews.

## The game world contract (session 2)
- The playable world is `res://world/game/game_world.tscn`, root script `GameWorld` (class_name), in group
  `game_world`. It owns: the South Quarter chunk streamer, the station on Street 4, the player, the police car(s),
  traffic and street life, TimeWeather driving, the HUD layers, mission directors.
- Other systems plug in as **extension scenes** listed in `data/world/game_world_extensions.tres`
  (`GameWorldExtensions`, a Resource with `@export var scenes: Array[String]`). GameWorld instances each listed
  scene that exists (skips missing ones with a warning), adds it as a child, then calls
  `bind_world(world: GameWorld) -> void` on its root if it has that method.
- GameWorld public API (stable, typed): `player: Node3D`, `get_player_position() -> Vector3`,
  `get_player_vehicle() -> Node3D` (null on foot), `layout: DistrictLayout` (South Quarter layout),
  `world_root: Node3D` (where to add 3D things), `hud_root: Node` (where to add CanvasLayers),
  `get_location(id: StringName) -> Transform3D` (mission locations from the layout, + station rooms),
  `spawn_suspect(config: Dictionary) -> Node3D`, `spawn_partner(id: StringName) -> Node3D`,
  signals `player_entered_vehicle(vehicle)`, `player_exited_vehicle(vehicle)`, `world_ready()`.
  Until the AI agent's scenes exist, `spawn_suspect` uses `actors/common/test_suspect.tscn`.
