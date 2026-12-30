# Combat, gear, injuries – hand-off (branch w/combat)

All of it runs in the real game world (`world/combat/combat_director.tscn`, in `data/world/game_world_extensions.tres`)
with the real keys. Pictures: `docs/screenshots/combat_{aim,wheel,photo}.png`.

## What exists
- **Data**: `data/weapons/*.tres` (31 items, `GearItemData`, made by `tools/data/build_gear_data.py`), `GearCatalog` (ids). Rank and
  price come only from `EconomySystem`. Numbers: `data/combat/combat_tuning.tres`, `data/combat/difficulty.tres` (`DifficultyRules`).
- **Player**: children `player.gear` (PlayerGear: aim, fire, reload, tools, views), `player.loadout` (PlayerLoadout: what he has),
  `player.gear.injury` (PlayerInjury). Aim RMB, fire LMB, R (twice = fast), Shift holds breath, C cover (peek with aim, blind fire
  without), 1-4, wheel button = gear wheel, Z camera, B binoculars, X forensic, L torch, T mark, F held behind an unaware man =
  silent takedown. Pad per partF §5, aim help by difficulty (never with the mouse).
- **Enemies**: `Suspect` + child `combat` (SuspectCombat): cover, peek, bursts, reload, flank, retreat, smoke, morale, giving up.
  Kinds: thief / gang_member (street), smuggler, boss_guard (soldier), professional, boss. `CombatGroup`: shooting turns, alarm, flanker.
- **Partners** (`Partner.combat`): armed after 0.3, cover, shoot at arms and legs only, first aid, cuff after the fight, ammunition
  box when the officer runs dry. Rafi / Meir kneel 20 s; recruited officers go to the hospital (`officer_injured`).
- **Injuries**: no wound is shown. Badly hurt (8 %) = 90 s, E held 4 s, ambulance that drives the real lanes with two medics.
  Player down: 60 / 30 / 15 s, partner lifts him; alone → `HospitalFlow` (Dr. Levi, fee, +4 h, checkpoint or station door).
- **Screens**: `CombatHud`, `GearWheel`, `ArmoryScreen` (station locker after 0.1, boot of every police car).

## API for mission authors
```gdscript
# A fight: men with the same "group" fight together. All keys: actors/criminals/suspect_config.gd
world.spawn_suspect({"archetype": &"boss_guard", "armed": true, "may_shoot": true, "group": &"warehouse",
        "hostile": true, "hostile_range_m": 30.0, "position": p, "yaw": y})       # ambush: opens fire on sight
suspect.combat.begin(world.player)                                                # start it yourself
CombatGroup.find(&"warehouse").on_friends_arrived()                               # reinforcements: morale +10
for i in DifficultyRules.guard_count(4): ...                                      # guards by difficulty
# A crime that justifies shooting even before somebody aims at the police
CombatState.begin_crime(&"robbery");  CombatState.end_crime(&"robbery")
# Stealth: guards see (cone, light) and hear; "detected" (subject = guard id) goes to MissionManager
world.spawn_suspect({"archetype": &"boss_guard", "guard": true, "patrol": [a, b], "group": &"yard", ...})
LightZone.place(world.world_root, lamp_position, 8.0)
guard.awareness.calm_down()                                                       # after a checkpoint
# No shooting (school, club, quarry store). The court and the club already have one.
NoShootZone.make(world.world_root, center, Vector3(20, 8, 20), NoShootZone.REASON_DANGER)
# Gear lent before its rank; goes back by itself when the mission ends or is given up
world.player.loadout.grant_temporary(GearCatalog.OLD_BINOCULARS)
world.player.loadout.set_weapons_allowed(false)                                   # talks, ceremonies
world.player.loadout.set_undercover(true)                                         # no visible weapon
# Photos: mission event "photo" with the subject id when the picture is good enough (people: their suspect id)
PhotoTarget.place(root, &"photo_ledger", at, 0.4, 45)
# Traces: visible with X, E collects; mission event "collected" / "lab_result" with the id
EvidenceTrace.place(root, &"trace_safe", EvidenceTrace.FINGERPRINT, at, Vector3.BACK)
EvidenceLog.has(&"trace_safe");  EvidenceLog.get_entries()                        # list for the tablet
# Doors: ram (2 hits), shotgun at the hinges, lock picks, partners' orders
var lock := LockableDoor.attach(door_node, Vector3.ZERO, 4, body, leaf)           # lock.opened(how)
AmmoBox.place(root, at);  SpikeStrip.place(root, at, facing, null)
Ambulance.send(root, at, lanes)                                                   # or CombatBus.ambulance_called.emit(at)
DroppedWeapon.drop(root, &"pistol", from, Vector3.FORWARD, &"id")
```
`CombatBus.get_bus()` has every event (shot_fired(shooter, in_danger, from, to, lethal), shot_prevented, trigger_blocked,
suspect_neutralized, life_saved, suspect_not_survived, officer_injured, hospital_visit, photo_taken, trace_collected, guard_alarmed,
door_opened, spike_strip_hit, combat_started / ended ...). It is static: connect methods of nodes; a lambda that does not use `self`
must be disconnected, or the engine crashes when it quits.
Points: the director gives mission score, the dispatch call report, or patrol XP (shot prevented +100, life saved +150, shot without
danger -100 once per burst, never in danger). Mission scripts must not add these again.

## Hooks for other areas
- **Lock-pick mini-game**: `LockableDoor.lockpick_handler = func(door, pins, actor)`; then `door.unlock(LockableDoor.HOW_PICKED, actor)` or
  `door.lockpick_failed()`. Without it E is held a second per pin.
- **Vehicles**: give a car `func on_spike_strip(strip)` or listen to `strip.strip_hit(vehicle)`; groups suspect_vehicles, police_vehicle, traffic_cars.
- **Dog**: `suspect.combat.on_dog_bark()`, `suspect.combat.dog_takedown(6.0, dog)`. Helicopter: a node in group `police_helicopters`.
- **Officers**: `officer_injured(id, &"light" | &"wounded" | &"severe")` = 1 / 3 / 7 days; `partner.combat.armed_override`.
- **Drone**: the item, its price and its picture exist (`GearCatalog.DRONE`); flying it is not here.
- **Station rooms**: buying gear needs the owned item `armory` (economy table); the locker says so.
- **Interactable.priority** (new): higher wins over nearer things.

## How to run
```
godot --headless --path . -s res://tests/run_tests.gd -- test_combat_
godot --headless --fixed-fps 30 --path . -s res://tests/play/run_combat.gd -- [part of a name] [--runs=3] [--log]
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy --resolution 1280x720 \
    -s res://tests/play/run_pictures.gd -- aim,cover,wheel,binoculars,photo,locker,down,hospital,forensic,throw,ambulance,partner /tmp
```

## Verified
- 105 unit tests in `tests/unit/test_combat_{rules,loadout,gear,enemies,world}.gd` (real keys where a key exists); whole suite: 584
  passed, 0 failed, no script errors; `content_check.py`: 0 findings.
- 10 simulated stories (real physics, AI and keys), each twice, 0 problems: three street men; six with a boss (5 of 6 arrested in about
  100 s, 42 shots fired at the police, 6 hits); boys crossing the yard (no shot ever with a boy in the line); first aid by Rafi and the
  ambulance; the officer lifted by Meir; two silent takedowns; stun grenade from the wheel + taser; and in the real game world a street
  fight with traffic, alone to the hospital ($300, four hours, station door), first aid by hand with E and the ambulance on the streets.
- Pictures of all twelve situations looked at and fixed. The HUD costs about 16 draw calls, the open wheel about 38 more. The city view it
  was measured in has about 700 without it, above the 500 of the low preset; that is not from this area and was not looked into.

## Known limits
- Rafi and Meir of mission 0.1 (`SlicePartner`) have no AI: they help the officer up, they do not fight. Use `world.spawn_partner(&"rafi")`.
- The South Quarter has no hospital building: he wakes on Dr. Levi's screen and walks on at the station door.
- When three soldiers stand in the open and one falls, the others often run (the plan's morale numbers); give them crates or
  `stands_ground`.
- Sounds were checked as files and through the buses, not by ear.
- "Jolt Physics job system exceeded the maximum number of jobs" may appear on a busy build machine; harmless.

## Edits outside my area
- `actors/player/player_controller.gd`, `player_tuning.gd`: gear children, aim camera, cover peek and next-cover run, silent takedown,
  hits, wounded camera, `Interactable.priority`.
- `actors/criminals/suspect.gd`, `suspect_config.gd` (`shoot_range_m` / `shoot_interval_s` gone, new keys documented there),
  `actors/officers/partner.gd`, `core/components/arrestable_component.gd` (needs_aid, cuff_time_factor, force_down),
  `core/components/interactable.gd` (priority), `actors/common/human_model.gd` (overlay for holding things).
- `actors/civilians/pedestrian_crowd.gd`, `actors/kids/{basketball_court,kid_brain,gang_lookout}.gd`: people and boys leave when it gets
  dangerous. `world/slice/slice_partner.gd`: group station_people.
- `data/economy/equipment_prices.tres`: three ammunition rows (partE §1.3) → `tests/unit/test_economy_system.gd` counts 92.
- `data/world/game_world_extensions.tres`: the director. It wraps `TrafficManager.obstacle_provider` (cars stop for the ambulance, medics,
  strips, suspects and partners on the road).

## Requests
- `.gitignore` has `build/`, which also hides `docs/build/`: the briefs are not in the worktrees.
- Tablet: an evidence page from `EvidenceLog.get_entries()` (`photo` = path of the small picture, `lab` = "", waiting, done).
- Mission 0.1 should call `loadout.use_restraint()` only through the normal cuffing; the single plastic tie is on his belt from the start.
