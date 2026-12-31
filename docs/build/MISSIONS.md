# Writing missions – the author's guide

You read this file and your missions in `docs/plan/partC-missions.md`. Nothing else is needed (characters and how they talk:
`docs/plan/partB-characters.md`). One mission = one file `missions/story/<id>.gd`, its texts and its lines. A mission is done when
the bot plays it from start to end in the real world, and every beat of partC is in it.

Good examples to open next to this file: `m_0_3.gd` (night, guards, orders to the partners, lock, dog), `m_1_1.gd` (chapter opening,
clues, getaway car), `m_1_2.gd` (street camera, undercover, a branch with a weaker case), `m_1_3.gd` (escort, a consequence days later).

## 1. The ten-minute path

1. Read the mission in partC. Write its beats as steps on paper: *who does the player have to talk to, find, follow, arrest*.
2. Find the places: `godot --headless --path . -s res://missions/tools/stage_map.gd -- places market` (section 5).
3. Write `missions/story/<id>.gd`: `define()`, `places()`, `cast()`, then the little moments in `on_step()` / `on_event()`.
4. Texts into `localization/parts/missions_<yours>.csv`, lines into `data/dialogues/<yours>.csv` (section 7).
5. `python3 tools/merge_strings.py --update && godot --headless --path . --import`
6. `godot --headless --path . -s res://missions/tools/lint.gd -- <id>` until it says `fine`.
7. `godot --headless --fixed-fps 30 --path . -s res://tests/play/run_play.gd -- <id> --verbose` until it says `PASS` with
   `helped 0 times`.
8. Pictures of the key moments (section 9). Look at them.
9. `python3 tools/content_check.py`, commit (with the `.uid` file).

**Ids** are file names: `m_<chapter>_<n>` story, `s_<district>_<n>` side (`south market industrial harbor downtown hill outskirts`),
`spy_<n>`, `p_rafi_<n>` / `p_meir_<n>` partner. From the id come by themselves: the text prefix (`m_1_4` → `MISSION_1_4`,
`s_south_1` → `MISSION_S_SOUTH_1`, `spy_1` → `MISSION_SPY_1`, `p_rafi_1` → `MISSION_P_RAFI_1`), the short dialogue id (`m14`,
`s_south_1`, `spy_1`, `p_rafi_1`), order, chapter, "needs the one before / opens the next" of story missions, the unlock rule of side
missions (first three with the chapter, two more at trust 40, two at 60), daytime for spies.

## 2. A complete mission

```gdscript
extends MissionScript
## 1.4 (shortened): Noam knows where the collector sleeps. He jumps out of the attic window; over the roofs after him.
## Meir drives below and tells where he turns. On the last roof there is no way on: he sits down, out of breath.

const HEAD_START_S: float = 1.2
const ROOF_M: float = 14.2


func define(b: MissionBuilder) -> MissionData:
	b.in_district(SOUTH).reward(900, 900).arrest().day().par(420.0)       # XP and base money exactly as in partC
	b.landmarks([&"attic_st2"]).gives([&"unlock_partner_meir_1"])         # building that must stand; flags at the end
	b.goal(&"house").goal(&"catch")                                        # MISSION_1_4_OBJ_HOUSE, MISSION_1_4_OBJ_CATCH
	b.bonus(&"photo").done_when(&"photographed", "bed")                    # MISSION_1_4_OPT_PHOTO
	b.bonus(&"close").kept_unless(&"lost_him")                             # kept, unless this event comes

	b.step(&"drive").drive_to(&"street", 12.0).goal(&"house")               # hint MISSION_1_4_HINT_DRIVE
	b.step(&"door").talk(&"neighbour").goal(&"house")                       # E; he says the dialogue m14_door
	b.step(&"attic").go_to(&"attic", 3.0).goal(&"house").closing(&"m14_window")
	b.step(&"roofs").chase(&"collector", 1, true).goal(&"catch").context(&"chase").opening(&"m14_roofs").on_radio()
	b.step(&"calm").ask(&"collector").answer(&"water", &"", 25).answer(&"silent").goal(&"catch").no_checkpoint()
	b.step(&"cuff").arrest(&"collector").goal(&"catch").closing(&"m14_end")
	return b.done()


func places() -> Dictionary:
	return {
		&"street": pos(Vector3(1500.0, 0.0, 1636.0), 180.0),                 # x, y, z of the world; where one there looks
		&"door": spot("attic_st2", "door").or_at(pos(Vector3(1502.0, 0.0, 1640.0), 0.0)),
		&"attic": spot("attic_st2", "attic").or_at(pos(Vector3(1504.0, 0.0, 1639.0), 0.0)),
		&"roof_1": pos(Vector3(1512.0, ROOF_M, 1660.0)),
		&"roof_2": pos(Vector3(1530.0, ROOF_M, 1662.0)),
		&"dead_end": pos(Vector3(1548.0, ROOF_M, 1662.0)),
	}


func cast() -> Array[CastEntry]:
	return [
		partner(&"meir").to(&"door"),                                         # on stage until the end of the step "door"
		person(&"neighbour", &"door", &"resident").looks_at(&"player").to(&"attic"),
		photo_target(&"bed", &"attic", 1.2).from(&"attic"),
		suspect(&"collector", &"attic", &"tall_collector").moved(Vector3(3.0, 0.0, 0.0)).from(&"attic").calm()
				.runs([&"^roof_1", &"roof_2", &"^dead_end"]).speed(5.0),
		area(&"gap", &"roof_2", 2.0).from(&"roofs"),
	]


func on_step(step_id: StringName) -> void:
	match step_id:
		&"roofs":
			stage.after(HEAD_START_S, stage.wake.bind(&"collector", &"run"))


func on_event(event_id: StringName, subject_id: StringName) -> void:
	match event_id:
		&"route_point":
			if subject_id == &"collector:roof_2":
				stage.dialogue(&"m14_below", true)                             # Meir on the radio, from the street
		&"reached":
			if subject_id == &"gap":
				vars["jumped"] = true                                          # saved with the checkpoint


func autoplay(bot: MissionBot, step_id: StringName) -> bool:
	if step_id == &"attic":
		await bot.photo(&"bed")                                                # the bonus first ...
	return false                                                               # ... then the bot's own way
```

## 3. `define(b)`: the file, the goals, the steps

`b.done()` at the end. Every method returns something, so write in chains.

### The file
| Call | |
|---|---|
| `in_district(SOUTH)` | `SOUTH MARKET INDUSTRIAL HARBOR DOWNTOWN HILL OUTSKIRTS` |
| `reward(xp, money)`, `trust(10)` | exactly the numbers of partC. Never `crime()` – the chapter's fall is spread by itself |
| `arrest()` | there is an arrest: a clean one doubles the money |
| `any_time()`, `day()`, `night()`, `hours(16, 18)`, `on_weekday(MissionSchedule.THURSDAY)` | when it may start. The player can press "wait at the station" and the clock runs |
| `starts_at(18.3)` | runs the clock to this hour at the start |
| `weather(&"rain")` | `clear cloudy rain fog storm` |
| `needs_rank(6)`, `needs_rank(19, 97000)` | gate; Rafi says the line. The boss missions (x.10) have it from the rank table |
| `rest_after()` | "let's rest until tomorrow" before the next mission |
| `par(420)` | seconds for the full time bonus (about 1.3 × what the bot needs walking) |
| `boss(&"baron")` | the head of the family falls here (bounty, crime floor gone): `snake baron captain fox shadow` |
| `evidence(&"ledger_2", &"baron", 12)` | a piece for the case of a boss; 4th argument = a bonus id: only when it was done |
| `gives([...])`, `cameras([...])` | flags and free cameras at the end |
| `landmarks([&"bank"])` | the building is built before it starts and stays until the end |
| `needs([...])`, `opens([...])` | extra missions before / after (the chain of the story is automatic) |
| `opens_after(&"m_1_8")`, `opens_with_trust(40)`, `opens_with_flag(&"x")` | side, spy and partner missions |
| `peaceful()` | nobody can be hurt: no "no civilian was hurt" line in the report |
| `no_intro()`, `intro(id)`, `outro(id)`, `no_outro()` | the dispatcher's first and last line are `<short>_intro` / `<short>_outro` when they exist |

**How it is offered** (default by id: story – Rafi, side – a resident with a white exclamation mark, spy – a boy with an orange
basketball, partner – his badge): `offered_by_resident(&"grocer", &"place")`, `offered_by_note()` (board in the lobby),
`offered_by_phone(&"mayor")`, `offered_by_camera(&"south_grocery_corner")` (Shalom calls), `offered_by_spy(&"dudi", &"place")`,
`offered_by_badge(&"meir")`. Its lines: `<short>_offer`. The place is one of `places()`.

**Goals**: `goal(&"catch")` is a line of the objective list (`_OBJ_CATCH`); each step names its goal, the last one ticks it.
**Bonuses**: `bonus(&"photo", 150)` with `done_when(event, "subject prefix", count)`, or `kept_unless(event)`, or a step with
`.fast(60, &"quick")` / `.completes(&"photo")`; `.hidden()` shows it only when it is done.

### Steps
`b.step(&"name")` + **one** type + modifiers. The hint is always `PREFIX_HINT_<NAME>` (say what to do, not how it ends).

| Type | Ends when |
|---|---|
| `go_to(place, 4)` | he is there |
| `drive_to(place, 10)` | same; `drive_to(place, 10, true)` only in a car |
| `sneak_to(place)` | there; add `.unseen()` when partC says "without being seen" |
| `escort(who, place)` | both are there |
| `race([places], 12)` + `.limit(90)` | every place passed in order |
| `talk(who)` | the dialogue `<short>_<step>` was heard (E, or he walks up: `walks_up()`) |
| `say(id)`, `radio(id)` | the lines are over (they play by themselves, face to face / on the radio) |
| `yes_no(who, flag)` | Y or N on the radio window; flag true / false; answers `<short>_<step>_yes` / `_no` |
| `ask(who)` + 2–4 `.answer(&"id", next_step, points)` | a choice on the screen (1–4); flag `<short>_<step>` = the id; `.limit(8).default_answer(&"id")` |
| `chase(prefix)`, `chase(id, 1, true)` | arrested (true: brought down is enough) |
| `arrest(prefix, 3)`, `raid(prefix, 6)` | so many of them arrested |
| `chase_car(driver)` | the car stopped and the driver arrested |
| `take_down(prefix, 3)` | silent takedowns from behind (an arrest also counts) |
| `defend(place, 60, 20)` | the time is over |
| `mark(prefix, 4)`, `spot(prefix)`, `photo(prefix)` | marked with T / looked at / caught with the evidence camera Z |
| `listen(point)`, `tail(who)`, `tail_car(id)` | the talk was heard / he reached the end unnoticed |
| `collect(prefix, 5)`, `search(prefix)` | picked up. `search` hides the marker for 40 seconds. Also finds what a cuffed suspect `carries()` (hold E on him) |
| `use(prefix)` | E at a `use_point`, or at `weapons_locker` / `monitor_chair` of the station |
| `evacuate(crowd, 8)` | so many are safe |
| `command(&"meir", &"wait_signal")` | the order was given on the radio wheel |
| `buy(&"item")` | owned |
| `minigame(&"lock", {"pins": 3})`, `minigame_at(point, &"cable", {...})` | solved (section 6) |
| `scene()` | the pictures of `shots(step)` are over (section 6) |
| `wait(5)`, `wait_for(event, "subject")` | time / an event |
| `boat_to boat_chase boat_rescue train_ride drone helicopter` | same idea on the water, on rails, in the air |
| `custom("res://missions/special/x.gd", {...})` | your own runner (extends `MissionStepRunner`, calls `complete()`) – the last resort |

A target is always an id **or a prefix**: `arrest(&"thief_", 3)` counts `thief_1 thief_2 thief_3`. Never let another thing on stage
begin with the same letters.

| Modifier | |
|---|---|
| `goal(id)` | its line in the objective list |
| `opening(id)`, `closing(id)`, `on_radio()` | lines at the start / end (default ids `<short>_<step>_start` / `_end`) |
| `limit(60, "KEY")` | countdown on the HUD; running out fails the step |
| `fails_on(event, "KEY")`, `unseen()`, `escape_ok()` | what fails it. Without `escape_ok()` a suspect who gets away fails the step |
| `on_fail(&"harder")` | **a failure becomes a harder continuation**: goes on there instead of the fail screen |
| `then(&"step")`, `ends_mission()`, `jump(event, &"step", "subject")` | branches |
| `only_if(flag)`, `unless(flag)`, `only_when(_my_check)` | skipped when not true (`_my_check() -> bool` may look at `vars`) |
| `score(-150, "KEY")` | points with a line in the report |
| `marker(id)`, `no_marker()`, `hint("KEY")`, `radius(m)` | where the arrow points, another hint |
| `context(&"stealth")` | radio wheel: `stealth chase combat` |
| `no_checkpoint()` | a step in the middle of an action: a retry starts before it |

A branch, as in 1.2 (arrested before the money changed hands → a weaker case, the story goes on):
```gdscript
b.step(&"money").wait_for(&"money_handed_over").jump(&"alerted", &"early").then(&"arrest")
b.step(&"early").say(&"m12_early").score(-150, "MISSION_1_2_SCORE_EARLY")
b.step(&"arrest").arrest(&"eddie")
b.step(&"rafi").talk(&"rafi", &"m12_money").only_when(_has_changed_hands)
b.step(&"rafi_weak").talk(&"rafi", &"m12_weak").only_when(_was_too_early)
```

## 4. `cast()`: who and what is on stage

`[factory(id, place).method().method(), ...]`. Everything stands there from `from(step)` to `to(step)` (both included; without them:
the whole mission), or `during([steps])`, or only after `stage.spawn(id)` with `on_call()`. `only_if("var")`, `only_if("not:loc_x")`.
`moved(Vector3)` and `turned(deg)` put several things at one place. Everything is taken away at the end by itself.

### People
Characters come from `data/characters/people.json` (all named people of partB are there with look, voice and name; also `resident
shopkeeper worker sailor clerk driver guard suspect snake_man baron_man captain_man fox_man racer shadow_man gang_kid` …). Without a
third argument the id itself is the character. New face: add a line there and its voice in `data/voice/voice_profiles.json`.

| | |
|---|---|
| `person(&"shaul", &"counter")` | `.says(id)` small talk outside the talk step · `.sits()` · `.pose(&"work")` (`hands_up work kneel_work crouch cuffed sit lie`) · `.looks_at(&"player")` |
| | `.walks_up(14)` comes to you, the talk starts by itself · `.walks([a, b], loop, pause, run)` · `.in_group_of(&"leader")` |
| `kid(&"noam", &"door")` | a boy: by day only, never near a fight. `.follows(28)` escort · `.spies()` at his post, goes home by himself |
| `partner(&"rafi")`, `partner(&"meir", &"place").waits()` | `follows` is the default; `.waits_hidden()`. Without a cast line they just follow as always |
| `person(&"courier", …).tailed([route], [stops])` | for `tail()`: suspicion on the HUD, stops and looks back, gives a second chance |
| `guard(&"guard_1", &"gate")` | `.patrols([a, b], 3)` · `.sees(8, 25, 90)` metres dark / lit, angle · `.sits()` · `.sleepy()` · `.hidden()` only the dog finds him · `.only_warns()` · `.fights()` / `.runs()` when the alarm goes |
| `suspect(&"thief", &"door", &"snake_man")` | **choose what he does at the first shout**: `.gives_up()` `.runs([route])` `.fights()` `.hides()` `.runs_to_car(&"car", [route])`; nothing = the scored decision of partE. `.runs_now()` at once |
| | `.speed(4.8)` (the player sprints 6) · `.armed(shoots)` · `.carries(["ledger"])` · `.calm()` nobody can shout at him until `stage.wake()` · `.gets_away()` cannot be caught, gone at the end of his route |
| `crowd(&"shoppers", &"hall", 8, &"exit")` | frightened people, E or a shout sends them out (max 14) |
| `dog()` | Raam is always with Meir; use `stage.dog()` |

In a route `&"^roof_2"` = a jump or a climb to that place (nobody can grab him in the air).

### Things
| | |
|---|---|
| `item(&"ledger", &"desk", &"notebook")` | E picks it up → `collected` |
| `use_point(&"switch", &"wall", "KEY", 1.5)` | E (held 1.5 s) → `interacted`. `.with({"model": &"power_panel"})` · `.again()` · `.always()` · `.noisy(12)` |
| `prop(&"table", &"place", &"table")` | scenery. `.solid(false)` · `.sized(Vector3(2,1,1))` · `.colored(c)` · `.labeled("KEY")` |
| `photo_target(&"plate", &"car", 1.2)`, `spot_target(…)` | for Z / for looking. Size in metres |
| `listen_point(&"window", &"wall", &"m16_talk", 3.5)` | the talk is heard line by line while he stays there |
| `area(&"gate", &"gate", 4)` | events `reached` / `left`. `.again()` |
| `zone(&"search", &"park", 60)` | a circle on the maps |
| `fire(&"fire_1", &"desk", 1.4).with({"burns": 90.0})`, `smoke(…)` | hold E puts it out → `extinguished`; too late → `burnt_down` |
| `lamp(&"hall", &"ceiling", 9, false)` | `stage.set_light(&"hall", true)`. Suspects see farther in light |
| `climb(&"escape", [bottom, middle, roof])` | E up and down, partners come along → `climbed`, `climbed_down` |
| `barrier(&"door", &"gate", Vector3(3, 2.4, 0.2)).with({"model": &"door"})` | blocks until `stage.open_barrier(&"door")` |
| `shortcut(&"noam_1")` | opens a green gate of `data/world/shortcuts.json` (add your own passages there) |
| `vehicle(&"van", &"kerb", &"van")` | `sedan van truck bus pickup`. `.colored(c)` · `.drives([route], 35, loop)` · `.driven_by(&"driver", &"snake_man")` · `.flees([route], 55)` · `.waits_to_flee([route])` + `stage.vehicles.flee(id)` · `.broken(600)` · `.after_stop(&"surrender")` |
| `boat(…)` | same methods |

Prop models: `crate crate_police box bag gun_case batons cuffs_box vests radios papers notebook folder cork_board office_set chessboard
photo money envelope key phone mobile laptop camera radio_set toolbox tire tires barrel pallet crates_stack container table chair bench
shelf cabinet power_panel generator cone barrier fence door door_frame ladder rack dumpster can basketball car_wreck motorbike
tire_tracks sticker billboard_note`. A new one is 5–15 lines of boxes and cylinders in `missions/stage/stage_props.gd` (one mesh, one draw call).

Something none of this does: `person(…).acts(&"my_file", {…})` with `missions/stage/behaviours/my_file.gd` (extends `StageBehaviour`:
`begin() tick(delta) on_event() on_step() end()`; report your own events with `stage.report()`).

## 5. `places()`: one table, nothing scattered

`pos(Vector3(x, y, z), yaw)` world · `at(&"loc_court", offset, yaw)` relative to a location (offset in its own axes: x right, z back) ·
`near(…)` the same in world axes · `spot("bank", "vault", offset, yaw)` a spot of a landmark, with `.or_at(pos(…))` when the building
may be missing. **Yaw 0 looks north (−z)**, 90 west, 180 south, −90 east: that is where a person, a car or the front of a prop there looks.

x grows to the east, z to the south. South Quarter: Street n lies at z = 1545 + 82·(n−1), avenues at x = 1060, 1300, 1560 (Liberty,
the main street), 1820; half a road is 7 m, then a sidewalk of 4 m, then the houses.

```bash
M="godot --headless --path . -s res://missions/tools/stage_map.gd --"
$M places market                     # location ids with this text, with coordinates
$M map 1500 1700 1560 1760 1         # from above: # wall, . free, letters = locations; last number = metres per letter
$M map 1430 2210 1480 2250 1 13.4    # the same on a roof 13.4 m up
$M route 1520 1719 1551 1786         # a way a man can walk, as pos(...) lines: escape routes, patrols
$M free 1532 1722                    # the nearest free spot
$M heights 1450 2230                 # every floor and roof over a point
$M sees 1451 14.9 2190  1448 1.2 2212   # can this eye see that point, and what is in the way
```
The lint tells you about people inside walls and locations that do not exist.

## 6. The moments: hooks, `stage`, cut-scenes, small games

`on_start()` · `on_step(id)` its cast already stands · `on_event(event, subject)` · `on_step_done(id)` · `on_tick(delta)` (short!) ·
`on_end(success)`. Remember things in `vars["name"]` (numbers, texts, booleans): they are saved with the checkpoint. **Never in member
variables** – a load makes a new script object. `on_step(step)` runs again after a load, so it must set up its step completely.

| `stage.` | |
|---|---|
| `after(2.0, _function)` | later (dropped when the mission ends or goes back) |
| `dialogue(id, on_radio)`, `say(who, "KEY")`, `toast("KEY")` | lines in the middle of a step |
| `actor(id)`, `place_position(name)`, `get_entry(id)` | nodes and points |
| `spawn(id)`, `retire(id)`, `put(id, place)`, `bring(id)` | comes / is gone / stands there at once / comes running from behind the player |
| `send(id, [places], run)`, `leave(id, [places])` | walks there (events `walk_point` "id:0", `walk_done` id) / and is gone |
| `wake(id, &"run")` | `react run fight surrender` – the end of `calm()`; `run(id, [route])` with another route |
| `order(&"meir", Partner.ORDER_HOLD, &"place", &"target")` | `ORDER_FOLLOW HOLD MOVE_TO WAIT_SIGNAL GUARD ARREST COVER_ME DISTRACT …` |
| `dog().track(actor(id))`, `.guard()`, `.take_down()`, `.stay()`, `.follow()` | Raam |
| `report(&"my_event", &"subject")` | your own events: for `wait_for`, `jump`, bonuses |
| `score(25, "KEY")` | points with a report line |
| `move_player(place)`, `put_car(place)`, `fetch_car()` | only behind a cut or a black picture (`scenes.blink(_function)`) |
| `move_group(transform)` | the player and whoever walks with him |
| `plain_clothes()` | no uniform until the mission ends (or `plain_clothes(false)`) |
| `set_light(id, on)`, `set_landmark(&"bank", &"lights:hall", &"off")`, `open_barrier(id)`, `noise(point, 15)` | |
| `is_restored()` | this start comes from a save |

Also: `MissionManager.set_flag_later(&"flag", 2)` (true in two mornings), `GameState.set_flag`, `EconomySystem.give_item`, `world.` for
everything of the town, `TimeWeather.set_hour()` behind a cut.

**Events** you can wait for, jump on, react to (subject in brackets): `reached left (area)` · `interacted collected (id)` ·
`marked spotted photographed (id)` · `alerted (suspect: he noticed the police)` · `tackled arrested escaped (suspect)` ·
`neutralized detected found warned (guard)` · `heard (listen point)` · `tail_nervous tail_noticed tail_lost tail_arrived (id)` ·
`route_point ("thief:alley_2")` · `walk_point walk_done (id)` · `drive_done car_broke_down (vehicle)` · `vehicle_entered (vehicle)` ·
`evacuated ("crowd_3")` · `extinguished burnt_down (fire)` · `climbed climbed_down (climb)` · `minigame_done (game)` ·
`monitor_opened monitor_closed` · `kid_home escort_lost (boy)` · `choice_yes choice_no (flag)` · `radio_command ("meir:wait_signal")` ·
`call_accepted` · `shortcut_used`. Report `civilian_hurt needless_shot life_saved civilian_saved evidence_lost` for their points.

**Cut-scenes**: `b.step(&"opening").scene()` and
```gdscript
func shots(scene_id: StringName) -> Array[SceneShot]:
	return [
		shot(&"street", &"house", 4.5).from(Vector3(24, 9, -9)).at(Vector3(0, 3, 0)).moves_to(Vector3(17, 7, -8)).lens(52)
				.title("STAGE_CHAPTER_2", "STAGE_CHAPTER_2_SUB").fades_in(),
		shot(&"rafi", &"rafi", 3.0).from(Vector3(1.2, 1.6, -1.6)).at(Vector3(0, 1.5, 0)).lens(36).says(&"m21_board"),
		shot(&"gate", &"van", 5.0).on_camera(&"market_gate", "STAGE_CAMERA_RECORDED").says(&"m21_tape"),
	]
```
`from` = camera offset from its place, `at` = offset of what it looks at (world axes), `lens` 30 close – 65 wide, `.does(_function)` when
the shot starts, `.on_camera(id)` = through a street camera of `data/cameras/`, grey and grainy. Every chapter opens and closes with one
(titles `STAGE_CHAPTER_n`, `STAGE_CHAPTER_n_SUB`); the player skips with Space. Keep them under 20 seconds. Two rules of film: something
moves in every shot, and the camera stands at eye height or clearly above it.

**Small games** (`ui/minigames/<id>_minigame.gd`, extends `Minigame`): `lock` `{"pins": 3}`, `cable` `{"cables": 5}`, `serials` `{"items": [...], "enough": 3}` (things against a list, events `item_matched`; see `m_1_5.gd`), `microphone` `{"talk": "m16_door", "at": 0.66, "drift": 0.1, "others": [...], "notes": {5: "KEY"}}` (a directional microphone turned like a radio dial; see `m_1_6.gd`) and the ones the
minigame area adds. `minigame()` opens with the step, `minigame_at(point, …)` with E at a use point. Leaving with Esc is no failure.

## 7. Texts, lines, voices

**Never Hebrew in the script** (only in the `##` title line). Keys into `localization/parts/missions_<yours>.csv` (`keys,he`; a text with
a comma in double quotes; `״` and `׳` instead of quotes and geresh):

```
MISSION_1_4_TITLE  _PLACE  _TIME  _SOURCE  _SUSPECTS  _GEAR  _TEAM  _NOTE  _UNLOCK      the file (partC: the briefing of 1.2 is the model)
MISSION_1_4_OBJ_<GOAL>   _OPT_<BONUS>                        objective lines: infinitive, "לעצור את אדי וולש"
MISSION_1_4_HINT_<STEP>                                      what to do now: imperative, short; {done} {total} are filled in
MISSION_1_4_CHOICE_<STEP>   _CHOICE_<STEP>_<ANSWER>            ask() / yes_no()
MISSION_1_4_PROMPT_<X>   _SCORE_<X>   _FAIL_<X>               your own prompts, report lines, fail reasons
DLG_M14_<DIALOGUE>_<N>                                       lines
```
Lines: `data/dialogues/<yours>.csv`, `dialogue_id,line_no,speaker,text_key` – speakers are character ids, `dispatch` (Shalom),
`player`. When a new `.csv` appears in `data/dialogues/`, set its import to *Keep File* (copy the `.import` of `stage.csv`, change the
file name). Voices: `python3 tools/voice/build_voice_lines.py` makes the rows of every spoken line by itself; a word that the Windows
voice would say wrong gets a row in `data/voice/parts/`. The lead rebuilds `strings.csv` and `voice_lines.csv` on merge.

**How people talk**
- Short. One thought per line, at most ~90 letters, 1–4 lines per talk. What a man says while he walks, not what a report says.
- Everybody has a voice (partB): **Rafi** dry and exact, one fact, sometimes a crooked joke. **Meir** warm, loud, in the middle of things,
  talks to Raam. **Shalom** calm radio: "נשר 1, כאן מוקד. … עבור." **Shaul** moans and helps. The **Snake's** men boast; the **Baron**
  speaks of business; the **Fox** never says anything directly. **Boys** are quick and proud, never cute.
- Radio: call signs first (`נשר 1` the player, `נשר 2` Rafi, `נשר 3` Meir), then the thing, then `עבור` or `סוף`.
- The player rarely speaks (speaker `player`); his answers are the choices.
- Always masculine. No numbers or Latin letters in brackets inside a Hebrew line (the brackets turn round).
- Every mission has one line somebody will quote at the table. Find it in partC ("הרגע של אמת") or write it.
- **Content (absolute, CLAUDE.md §2)**: men and boys only, also in passing (no mother, no sister); nobody dies, no blood; boys are never
  touched, chased, armed or near a fight, and only out by day; no religion, gambling words, drugs, alcohol, hostages, real brands.

## 8. The bot

`run_play.gd` starts a fresh game in which your mission is open (everything before it done), puts in `MissionBot`, and the bot plays with
the real keys: walks, drives, talks, shouts, tackles, uses the radio wheel, the binoculars, the camera and the choice panel.

```bash
P="godot --headless --fixed-fps 30 --path . -s res://tests/play/run_play.gd --"
$P m_1_4 --verbose          # every step, and every five seconds where he is and what the target does
$P m_1_4@early              # another way through (variants())
$P m_1_4~roofs              # plays to the step "roofs", saves, loads into a new world, plays on
$P chapter=1    $P all      # tools/ci/play_parallel.sh 3 all   for the long list
```
`PASS … helped 0 times` is the aim: "helped" means he was lifted over a place he could not walk to, and the player will not be. A mission
that stands still for four minutes fails with its step, the hint and who is where.

He knows every step type. Where your mission needs more, write `autoplay(bot, step_id)`: do the special thing and return `true` (step
done by you) or `false` (now his own way). Useful: `await bot.walk_to(point, reach, run, sneak)`, `walk_to_place(name)`, `use(id)`,
`talk(id)`, `photo(id)`, `photo_from_here(id)` (zooms in, does not walk), `press_action(&"flashlight")`, `mark(id)`, `spot(id)`, `arrest(id)`, `take_down(id)`, `search(id)`, `take_shortcut(id)`, `drive_to(point)`,
`command(who, order, place)`, `run_course([places])` (roofs and fences: jumps over gaps, climbs, takes a ladder after a fall), `wait(s)`, `until(func, s)`, `wait_for(event, subject, s)`; before a choice `bot.answers[&"step"] = &"answer"`.
Give every branch a variant:
```gdscript
func variants() -> Array[StringName]:
	return [&"early"]
```
and in `autoplay()`: `if bot.variant == &"early" and step_id == &"money": await bot.arrest(&"eddie", true); return true`. A variant that has
to fail once first: `bot.may_fail = 1`.

## 9. Pictures

```bash
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy --resolution 960x540 \
  --fixed-fps 8 -s res://tests/play/run_play.gd -- m_1_4 --shots=/tmp/shots
```
One picture per step and per shot of a scene; `--every=2` adds one every two seconds of play (chases). Look for: people inside furniture, things in the air, dark faces, a camera in a wall, a
hint that says something else than the picture.

## 10. Mistakes everybody makes once

- **The corner is a wall.** Blocks are solid; use the map tool, not your imagination. Alleys between houses are 3–4 m.
- **Prefix clash**: `take_down(&"guard", 3)` and a `guard_hidden` on stage → he counts too. Name them `guard_in_1 …`.
- **A roof chase**: copy `m_1_4.gd` – a landmark with `k.roof_guard()` (nobody falls off by mistake), gaps of at most 3 m with something soft and a
  ladder below, `^` places in his route, his speed by the distance in `on_tick`, one step (checkpoint) per part of the way.
- **After a load he stands at his first place**: a man who runs through several steps needs `_goes_on(place, rest of the way)` in each of them (`m_1_4.gd`).
- **He runs before the player is there**: a suspect without `.calm()` reacts to a shout from 20 m. With `.calm()` he waits for `wake()`.
- **The chase is over in two seconds** because the route starts behind the player. The first point lies away from where he comes.
- **State in a member variable**: gone after a load. Use `vars`.
- **`on_step` assumes the step before**: after a load only the current step's `on_step` runs.
- **The mission needs the car and he came on foot**: `stage.fetch_car()` in the opening, never assume a distance under 200 m.
- **Everything is on the radio**: people who stand next to you talk to you (`say`, `talk`), the radio is for those who are away.
- **A step without anything to do**: cut it, or give the player something to look at, decide or find.
- **A place in only one lighting**: play it at its own hour; night scenes need a lamp where the eye should go.
- **`as` in a condition**: write `(x as Suspect) != null` with brackets.
- GDScript: static types everywhere, numbers as constants at the top, `##` on every function that is not a hook.

## 11. What you may touch

Your own `missions/story/*.gd`, `localization/parts/missions_<yours>.csv`, `data/dialogues/<yours>.csv` (+ `.import`), new props in
`stage_props.gd` and new characters in `people.json` (add at the end of the list: others add too), passages in `shortcuts.json`. Need
something from the framework? Write a behaviour file or a `custom()` step first; if it helps everybody, tell the lead in your report
instead of changing `mission_stage.gd` in ten branches at once.
