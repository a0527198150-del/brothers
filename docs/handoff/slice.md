# Hand-off: slice (stage 1 – first playable slice)

Author: slice agent, 2026-12-13. Godot 4.7.2, Compatibility. Built and tested in `/tmp/slice/proj` (a copy);
only the files below were copied back. Nothing owned by other agents was changed.

## What was built

| Area | Files |
|---|---|
| Main menu | `ui/menus/main_menu.tscn` + `.gd` – badge, title, subtitle, "משחק חדש" / "המשך" (disabled without a save) / "בדיקת חומרה" (opens the stage-0 menu, `Constants.MAIN_MENU_SCENE_PATH`) / "יציאה". Same look as `stage0_menu` (background shader, siren bars, Rubik title), RTL, keyboard + pad (`MenuFocus`). |
| New game | `ui/menus/new_game.tscn` + `.gd` – first name (default "יוסף חיים") and family name (default "שגיא") in two fields (empty field = default; Enter moves on / starts), "לצאת לדרך" / "חזרה" (Esc too). `apply_new_game(first, family)` (static): names into `GameState.player_name` / `player_family_name`, flags cleared, chapter 0, `RankSystem` / `EconomySystem` / `CrimeSystem.reset_state()`, `MissionManager.reset()`, `RadioSystem.reset()`, clock 10:00, no rain / fog, road wet 0.6 ("after a night of rain", it dries by itself). Then opens the slice. |
| Slice scene | `world/slice/slice_main.tscn` + `slice_main.gd` (`SliceMain`) – instances `world/test/stage0_street.tscn` (debug camera off), the player (`actors/player/player.tscn`, cadet look) on the sidewalk in front of "המכולת של שאול" (first view: the shop front, the officer and Rafi), the police car (`vehicles/police_car.tscn`) at the street's spawn point (parking lane across the street), `PromptsHud`, `RadioHud`, `MissionTracker`, `BriefingCard`, the status HUD; `TimeWeather` runs. Enter / exit the car, Esc to the menu, briefing, demo and screenshot modes. |
| Mission 0.1 | `missions/special/mission_0_1_director.gd` (`Mission01Director`) – the props 0.1 needs on the street, location registration, events, thief, scripted demo (see "What is playable" below). |
| People | `world/slice/slice_partner.gd` (`SlicePartner`) – HumanModel body with a talk `Interactable` and a name label; stands still (Meir, Buddy) or follows the player (Rafi). |
| Numbers | `world/slice/slice_settings.gd` (`SliceSettings`, Resource with exported defaults): start hour, wetness, where people / rooms / thief are, partner speeds, car interaction range, enter / exit cooldown, demo timing. |
| Status HUD | `ui/hud/slice_hud.gd` (`SliceHud`, CanvasLayer 18) – physical top-left panel: rank name (gold) + officer name, XP bar + "ניסיון X מתוך Y", station fund and personal money, crime meter of הרובע הדרומי (bar + value + tier name in the tier colour from `CrimeSystem`), day and clock. Refreshes on `xp_gained`, `rank_up`, `funds_changed`, `crime_changed`, clock every 0.25 s. |
| Capture tool | `world/slice/slice_capture.gd` – `-s` script: opens any scene, waits N frames, saves a PNG (used for the menu shots). |
| Strings | `localization/parts/slice.csv` – 32 keys `SLICE_*` |
| Tests | `tests/unit/test_slice_scene.gd` (7), `tests/unit/test_slice_mission.gd` (1) |
| Screenshots | `docs/screenshots/slice_newgame.png`, `slice_mainmenu.png`, `slice_onfoot.png`, `slice_briefing.png`, `slice_chase.png`, `slice_driving.png` |

## How to run

```bash
# in a copy of the repo (never in the shared repo), strings merged first
python3 tools/merge_strings.py && godot --headless --path . --import
godot --path . res://ui/menus/main_menu.tscn                 # play: menu -> new game -> slice
godot --path . res://world/slice/slice_main.tscn             # straight into the slice (briefing of 0.1 first)
godot --headless --path . --audio-driver Dummy res://world/slice/slice_main.tscn -- --demo --fast --quit
#   plays 0.1 by itself: prints "SLICE_DEMO COMPLETED {...}", exit code 0 when completed
godot --headless --path . -s res://tests/run_tests.gd -- slice      # the 8 slice tests
# screenshots (xvfb, llvmpipe):
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy \
  --resolution 1280x720 res://world/slice/slice_main.tscn -- --shot=onfoot --out=/abs/onfoot.png
#   --shot=briefing | onfoot | chase (demo until the cuff ring is half full) | driving
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy \
  --resolution 1280x720 -s res://world/slice/slice_capture.gd -- --scene=res://ui/menus/new_game.tscn --out=/abs/ng.png
```

## What is playable (keys as CLAUDE.md §7.12)

1. Main menu → משחק חדש → type the names (or keep the defaults) → לצאת לדרך.
2. The slice opens with the briefing card of 0.1 ("[E] התחל משימה" or "[Esc] אחר כך"). Put off? Talk to Rafi (E)
   to open it again.
3. Mission 0.1, start to finish, with the real systems:
   - tour: blue ring + beam + label at each station room (חדר הצוות, תאי המעצר, המוסך) – walk into it;
   - talk to Rafi and Meir (E), open the weapons locker (E) – only the person / object of the current step
     answers E;
   - the dispatcher's call (radio), run to the grocery – the thief appears in the doorway after the call,
     and runs when you get within 8 m (chase step);
   - catch him: sprint (Shift), F behind him (≤ 2.5 m, in front of you) = tackle; Meir's line; hold F = cuffs;
   - the water choice: Y / N on the radio request;
   - result panel (MissionTracker): score, grade, 300 XP (RankSystem), $1,000 station fund for a clean arrest
     (EconomySystem, base $500 × grade × 2), 0.2 unlocked, autosave (SaveSystem, on in normal play).
4. Free roam after it: walk the street, E by the police car = get in (officer hidden, car takes input and its
   camera; W/S/A/D, Space, F siren, R tone, H horn, C camera), E in the car = get out on the driver side
   (officer camera back). Q radio wheel, T marks and J log (RadioHud), G shout (player) – from the missions / player areas.
5. HUD: rank, XP bar, money, crime meter (85, "בשליטת הפשע" in red), clock. Esc: first press frees the mouse
   (a click captures it again), second press goes back to the main menu (in the car: one press). Leaving to the
   menu leaves a running mission (it stays available) and quiets the radio (`SliceMain.leave_to_menu()`).
6. "המשך" in the main menu loads the newest save (autosave first) and opens the slice; with 0.1 completed there is
   no briefing and no thief (free roam).

## What is simplified (and why)

- **No station building in the stage-0 street**: the three station rooms of 0.1 are marked spots on the north
  sidewalk west of the junction, with a big "התחנה" label over them; Meir stands at the staff room, Buddy at
  the garage spot, the weapons locker is a metal box by the cells spot. When the real station exists, only the
  positions in `Mission01Director._compute_places()` / `SliceSettings` change (location ids stay).
- **Rafi** is a simple follower (walks / runs after the officer, stops 2.6 m away; stays put while you drive).
  His and everyone's lines come from the mission dialogues on the radio HUD. No Beehave / AI tree yet.
- **The thief** is `TestSuspect` (surrender chance 0, flee speed 4.6 < sprint 6.2, flee area 45 m around the
  grocery). He has no "escape": the optional objective "catch him before street 5" is always met. partC's
  basketball-court fence jump is not modelled (the street has no court).
- **Street 3 vs Street 4**: the briefing text says the grocery is on Street 3; in the stage-0 street it is on
  Street 4 (world sign). Content left as written (missions area owns the text).
- **The demo / test run teleports** the officer between steps (like the missions demo) but uses the real
  `PlayerController.press_takedown()` / `hold_takedown()` for the tackle and the cuffs.
- **Partner name labels** are drawn without an outline (with an outline the Label3D fill rendered dark under
  `no_depth_test`); readable, but low contrast on white awnings.
- Not done: pause menu, manual save, settings, the monitor corner, dispatch calls, 0.2+ (0.2 unlocks but has no
  places in this street).

## Verified (in `/tmp/slice/proj` and in a fresh copy of the repo, strings merged)

| Check | Result |
|---|---|
| `godot --headless --path . --import` | no errors, no warnings |
| `godot --headless --path . -s res://tests/run_tests.gd` in a **fresh copy of the repo at 00:52 UTC** (other areas' latest files, strings merged: 147 keys added, no conflicts) | **224 passed, 0 failed**, no ERROR lines (only the other areas' expected warnings: missing WAV, m_9_9, unknown dialogue) |
| `... -s res://tests/run_tests.gd -- slice` | 8 passed: scenes load; slice builds street / player / car / HUDs / thief / Rafi, registers locations, player starts by the grocery, thief absent before the call, only Rafi answers E before the mission; talking to Rafi opens the briefing and its start button starts 0.1; new-game defaults (from the CSV) and `apply_new_game` resets rank / XP / missions; new-game fields (empty = default, typed name); enter car (car controlled, officer hidden, input off, same press cannot exit) and exit (car released, officer visible on the driver side, his camera current); money / number format; **0.1 completed by the scripted run** with a real tackle and real cuffs, 300 XP, station fund up, 0.2 unlocked, HUD shows the XP |
| `godot --headless ... res://world/slice/slice_main.tscn -- --demo --fast --quit` | `SLICE_DEMO COMPLETED` score 1100, grade good, 300 XP, $1,000, clean; exit 0 |
| `--quit-after 300` of the slice, main menu and new game, headless (fresh copy, 00:52) | no output besides the banner |
| Strict copy: `untyped_declaration`, `unused_*`, `shadowed_*`, `integer_division`, `narrowing_conversion` = error | import clean, 8 slice tests pass |
| Strict copy with every `unsafe_*` = error | no warning in the slice's 7 game scripts (they load; the capture tool `slice_capture.gd` was not in that check); `test_slice_scene.gd` uses `Variant as X` (opt-in warning only); other areas' scripts (MissionManager, radio wheel) do not pass that setting |
| `python3 tools/content_check.py` | fresh copy (00:52): 249 files, 0 findings, 0 warnings (no Hebrew in code: the tests read the expected names from `slice.csv`) |
| Leave-to-menu check (temporary script, copy only) | 0.1 running → `leave_to_menu()` → no active mission, radio idle, current scene MainMenu |
| Screenshots (xvfb, looked at and fixed) | new game: RTL card, fields with the default names, buttons; main menu: badge, title, 4 buttons, "המשך" dimmed, version; on foot: officer under "המכולת של שאול", Rafi with his name, HUD in the top-left corner (was clipped at first – the panel grew toward the screen edge in the RTL layout; now re-placed after each refresh); chase: officer kneeling over the downed thief, cuff ring at ~50 %, "[F] לאזוק", tracker "תיק 0.1 – יום ראשון / החזק כדי לאזוק [F]", radio feed; driving: police car with light bar on Street 4, HUD, "[E] לצאת מהניידת"; briefing card of 0.1 over the street. BiDi: every number / money value is its own Label ("$5,000" one LTR run), so no reordering; "יום 1" + "12:02" separate. |

## For the lead to merge

1. **Main scene (recommended)**: `application/run/main_scene = "res://ui/menus/main_menu.tscn"` in `project.godot`,
   and `Constants.MAIN_MENU_SCENE_PATH` stays the stage-0 menu (it is the "בדיקת חומרה" target) – or add
   `Constants.STAGE0_MENU_SCENE_PATH` for it and point `MAIN_MENU_SCENE_PATH` at the new menu; then change the
   one line in `main_menu.gd` (`_on_hardware`). `main_menu.gd`, `new_game.gd` and `slice_main.gd` have local consts
   for the menu, new-game and slice paths – proposed constants: `NEW_GAME_SCENE_PATH`, `SLICE_SCENE_PATH`.
2. `python3 tools/merge_strings.py` for `localization/parts/slice.csv` (32 keys). The slice tests that check the
   default names need the merged `strings.csv` (tr()), like the other areas' tests.
3. No new autoloads, input actions or project settings. `SliceSettings` holds the slice's numbers as exported
   defaults; move them to `data/` (a `.tres`) when the real station / city replaces the stage-0 street.
4. Optional: add `res://ui/menus/main_menu.tscn`, `new_game.tscn`, `world/slice/slice_main.tscn` to
   `tests/unit/test_scenes.gd` (already covered by `test_slice_scene.gd`).

## Known problems

- On llvmpipe the slice runs at single-digit fps (CPU rendering); not measured on a GPU.
- 0.1 cannot fail in the slice (nothing reports "escaped" for the thief), so the tracker's fail panel
  (retry / restart / abandon) is not reached. If a later version lets him escape, the director must put him
  back at the door and allow the chase again on retry (`_chase_started`, `set_thief_present`).
- The screenshots were taken in `/tmp/slice/proj` before the world-look agent's latest changes; the slice
  itself ran clean in the fresh copy with those changes.
