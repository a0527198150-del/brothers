# Hand-off: systems (rank, economy, crime, save)

Author: systems agent, 2026-12-12. Godot 4.7.2, GDScript, static typing. Owner of `autoload/rank_system.gd`,
`autoload/economy_system.gd`, `autoload/crime_system.gd`, `autoload/save_system.gd`, `data/ranks/`,
`data/economy/`, `data/districts/` and `tests/unit/test_{rank,economy,crime,save}_system.gd`.
The four stubs were replaced; autoload names and every signal the foundation declared are unchanged
(new signals were only added).

## What was built

| System | What it does |
|---|---|
| RankSystem | 20 ranks from plan 00 / CLAUDE.md §7.4 with the exact XP thresholds (data). Rank 20 also needs the story flag `shadow_arrested` (GameState flag). `add_xp(source, amount, clean, self_transport)`: mission XP fixed; +50% clean and +25% self-transport only for `&"dispatch"` / `&"open_world"`. Flat bonuses (+100 shot prevented, +150 life saved, -200 civilian hurt, -100 unjustified shot). XP never below 0, rank never down. `rank_up` per rank reached, `unlock_granted` per unlock, `rank_unlocks_granted(rank, ids)` for the ceremony cards, pending ceremonies queue (no popup mid-chase), officer caps and free officers per rank, ceremony size, soft mission gates (1.10 ≥ 6 ... 5.10 ≥ 19 and 97,000 XP), +500 XP once per cleaned district. |
| EconomySystem | Two wallets (station fund, personal). Salary 500 + 150 × rank to the personal wallet, **weekly** (see "Plan contradictions"), weekly city budget 500 × rank after mission `m_0_4`, officer wages $100/day per recruited officer (station may go into debt; `station_debt_over_limit` beyond $5,000) – all paid at 08:00 game time from `TimeWeather.hour_changed`, with catch-up when the clock jumps. Mission money = base × grade (×1.25 / ×1.1 / ×1 / ×0.9 at 1,400 / 1,150 / 900) × 2 if clean. Fixed dispatch / open-world money. Bounties $10k/15k/20k/30k/50k (personal, once each). District grant $20,000 (station, once, from `CrimeSystem.district_cleaned`). Hospital fees $0/$300/$800 (personal, never below 0). Purchases with checks (rank, mission, required item, owned / max count, money, frozen fund) and signals. Donation personal → station only. Vehicle repair = 10% of price per damage stage. 89 priced items in 5 tables. |
| CrimeSystem | Crime and trust 0–100 per district (7 districts, data). Tiers 75–100 / 50–74 / 25–49 / above 0 and below 25 / exactly 0. Floor 35 while the district's mafia head is free; crime never above the district's start value; `arrest_boss(id)` removes the floor, and the next morning step (07:00 game time, or `complete_pending_cleanups()` from the chapter-end scene) drops the district to 0 → `district_cleaned` once → $20,000 + 500 XP; a clean district stays ≤ 10. Events from partA (+2 unanswered call, +3 crime succeeded, +1 car escaped, +2 idle day; -2 car stopped, -4 hotspot, -1/hour own patrol max -3/day, dispatch arrest -1..-3, side mission -3..-6, story mission -5..-12), clean arrest ×1.5 only in dispatch / open world, patrol units per day (cruiser -3, motorcycle -2, K9 -2, detectives -1, half from the 4th unit), idle-day rise at day end. Arrest crime deltas per suspect type (partE §4.3). Criminal cars `ceil(crime × 0.08)` by day / `ceil(crime × 0.12)` by night, capped at half of `Constants.QUALITY_TRAFFIC_CAP[level]`, 0 at crime 0 (matches the partA table exactly). Trust events, trust tiers, +5 trust per crime tier improved. |
| SaveSystem | `user://saves/slot_1..3.json` (manual) + `auto_a.json` / `auto_b.json` (slot 0, two autosaves taking turns, newest by `"sequence"`). JSON with `"version"` first. Atomic write: `<file>.tmp` → check it parses → old file to `<file>.bak` → rename. Load falls back to `.bak` (and for slot 0 to the other autosave), emits `backup_used`. Refuses newer versions, migration chain (`migrations` dictionary). Autosave triggers: end of mission (`MissionManager.mission_completed`), rank up, `request_autosave(&"station")`, every `Constants.AUTOSAVE_INTERVAL_S` of free patrol; blockers (`block_autosave(&"chase")`). Autosave is **off** until the game scene sets `SaveSystem.autosave_enabled = true`. Optional 320×180 thumbnail `slot_N.png`. |

## Files

| Path | What |
|---|---|
| `autoload/rank_system.gd`, `economy_system.gd`, `crime_system.gd`, `save_system.gd` | the four systems (replaced stubs; `.uid` files unchanged) |
| `data/ranks/rank_data.gd` (`RankData`), `rank_table.gd` (`RankTable`), `rank_table.tres` | the ladder and XP rules |
| `data/economy/shop_item_data.gd` (`ShopItemData`), `price_table.gd` (`PriceTable`), `economy_config.gd` (`EconomyConfig`), `arrest_reward_data.gd` (`ArrestRewardData`), `arrest_reward_table.gd` (`ArrestRewardTable`), `economy_tables.gd` (`EconomyTables`, paths only) | resource classes |
| `data/economy/economy_config.tres`, `arrest_rewards.tres`, `equipment_prices.tres` (29), `vehicle_prices.tres` (12), `station_rooms.tres` (23), `services_prices.tres` (5), `personal_shop.tres` (20) | all money numbers |
| `data/districts/district_data.gd` (`DistrictData`), `crime_config.gd` (`CrimeConfig`), `crime_config.tres`, `south_quarter.tres`, `old_market.tres`, `industrial.tres`, `harbor.tres`, `downtown.tres`, `hill.tres`, `outskirts.tres` | districts and crime / trust rules |
| `tests/unit/test_rank_system.gd` (15), `test_economy_system.gd` (18), `test_crime_system.gd` (15), `test_save_system.gd` (11) | 59 tests |
| `localization/parts/systems.csv` | 177 strings (rank names, unlocks, shop items, districts, tiers, wallets, grades, purchase failures, save messages) |

Every gameplay number is in a `.tres` (the class scripts have neutral defaults). New `.gd` files have `.uid` files
next to them – commit both.

## How to run

```bash
cd <copy of the repo>
python3 tools/merge_strings.py && godot --headless --path . --import
godot --headless --path . -s res://tests/run_tests.gd                 # all tests
godot --headless --path . -s res://tests/run_tests.gd -- _system      # only the four systems
```

## What was verified (in `/tmp/systems/proj`, a copy)

| Check | Result |
|---|---|
| `godot --headless --path . --import` | no errors, no warnings |
| `godot --headless --path . -s res://tests/run_tests.gd` (strings merged) | **95 passed, 0 failed** (36 foundation + 59 systems); only the expected AudioDirector "missing.wav" warning |
| Same on a fresh copy of the repo + only my files, strings **not** merged | 95 passed, 0 failed, import clean (the tests read the Hebrew from `strings.csv` or `parts/systems.csv`, so they pass before and after the merge) |
| `godot --headless --path . -s res://tests/run_tests.gd -- _system` | 59 passed, 0 failed (only the four systems) |
| Strict check A: fresh copy + my files without my 4 test files; `untyped_declaration`, `inferred_declaration`, `inference_on_variant`, every `unsafe_*` and the usual warnings set to error | import clean, 36 passed, no script errors (all my autoloads and data classes compiled) |
| Strict check B: same copy with my test files; every warning that is on by default, plus `untyped_declaration`, set to error | 95 passed, no script errors |
| `godot --headless --path . --quit-after 120` (main menu) | no errors |
| `python3 tools/content_check.py` | 0 findings, 0 warnings |

The new test files call methods on instances of the autoload scripts typed as `Node` (the autoloads have no
`class_name`), so only the opt-in `unsafe_method_access` / `unsafe_call_argument` warnings would flag them; with
the project's own warning settings they are clean. The production scripts are clean in both checks.

## Save contract (for every other system)

A system that keeps state across saves adds two methods and a line in `SaveSystem.SECTIONS`:

```gdscript
## Save contract: this system's section of the save file.
func get_save_state() -> Dictionary:      # JSON-safe only: int/float/bool/String/Array/Dictionary,
	return {"state_version": 1, ...}       # String keys, no StringName keys, no Objects / Nodes / Vector3
## Save contract: restores what get_save_state() returned.
func apply_save_state(state: Dictionary) -> void:
	# JSON gives every number back as float: convert (int / type_convert) and give defaults for
	# missing keys, so older saves still load. Start from the new-game state, then apply.
```

- `SaveSystem.SECTIONS` (section in the file → autoload), applied in this order on load:
  `game_state` → GameState, `missions` → MissionManager, `time` → TimeWeather, `crime` → CrimeSystem,
  `rank` → RankSystem, `economy` → EconomySystem, `radio` → RadioSystem, `cameras` → CameraSystem.
  An autoload without the methods is skipped. TimeWeather's existing `get_state()` / `apply_state()` are used
  as they are. GameState and MissionManager have small built-in adapters inside SaveSystem (chapter, player
  names, flags; completed missions) until their owners add the two methods – then the methods win.
- File layout (version 1): `{"version": 1, "saved_at": "YYYY-MM-DDTHH:MM:SS", "game_version", "slot",
  "summary": {"rank", "xp", "day", "minute_of_day", "station", "personal", "chapter"}, "sequence" (autosaves
  only), "game_state": {...}, "missions": {...}, "time": {...}, "crime": {"districts": [{"id", "crime",
  "trust", "boss_free", "cleaned", "pending_clean", "activity_today", "patrol_removed_today",
  "patrol_units"}]}, "rank": {...}, "economy": {...}}`. This follows partG "save format" in content; the
  top-level keys are per system instead of partG's example keys (`player`, `funds`, `districts`...).
- A structural change to the file: raise `Constants.SAVE_FORMAT_VERSION` (lead) and register a step
  `SaveSystem.migrations[old_version] = func(data: Dictionary) -> Dictionary: ...`. A change inside one
  section only: bump that system's `state_version` and handle it in its `apply_save_state`.
- Cameras / wanted plates / evidence clips (CLAUDE.md §7.9) belong to the CameraSystem section; clips as
  separate files next to the save are that system's job.

## Wiring between systems (signals, connected in `_ready`)

- `CrimeSystem.district_cleaned(d)` → `EconomySystem` pays $20,000 once, `RankSystem` adds 500 XP once.
- `TimeWeather.hour_changed` → `EconomySystem.process_clock(day, hour)` (salary, budget, wages at 08:00) and
  `CrimeSystem` (07:00: pending cleanups). `TimeWeather.day_changed` → `CrimeSystem.process_day_end()`.
- `GameState.flag_changed` → `RankSystem` re-checks rank 20.
- `RankSystem.rank_up` and `MissionManager.mission_completed` → `SaveSystem.request_autosave` (deferred).

## How other agents use it (typical calls)

- Mission end (mission agent): `RankSystem.add_xp(&"story", xp)`; `EconomySystem.award_mission_reward(id, base, score, clean)`;
  `CrimeSystem.apply_event(d, &"story_mission", -8.0)`; for the chapter finale `CrimeSystem.arrest_boss(&"snake")`,
  `EconomySystem.award_bounty(&"snake")`, then `CrimeSystem.complete_pending_cleanups()` in the chapter-end scene.
- Open-world arrest (arrest agent): `RankSystem.award_open_world_arrest(type, clean, self_transport)`,
  `EconomySystem.award_open_world_arrest(type)`, `CrimeSystem.apply_arrest(d, type, &"open_world", clean)`.
  Suspect types: `&"petty"`, `&"gang_member"`, `&"armed_soldier"`.
- Dispatch call: `RankSystem.add_xp(&"dispatch", xp, clean, self_transport)`, `EconomySystem.award_fixed_station_income(money, &"dispatch")`,
  `CrimeSystem.apply_event(d, &"dispatch_arrest", -2.0, clean)`.
- Shops / station UI: `EconomySystem.get_items_in_category(&"equipment")`, `can_purchase(id)`,
  `get_purchase_block_reason(id)` + `get_purchase_fail_key(reason)`, `purchase(id)`; names `tr(item.name_key)`.
- Cameras (camera agent): `EconomySystem.purchase(&"security_camera")` ($1,000, needs `monitor_corner`),
  `purchase(&"camera_repair")` ($200), `owns(&"camera_room")`.
- Traffic (world agent): `CrimeSystem.get_criminal_car_count(d, TimeWeather.is_night, GameState.quality_level)`.
- HUD: `CrimeSystem.get_tier(d)`, `get_tier_name_key(t)`, `get_tier_color(t)`, `crime_changed`, `tier_changed`;
  `RankSystem.get_rank_name_key()`, `get_progress_to_next_rank()`; `EconomySystem.funds_changed`.
- Officers (officer agent): `RankSystem.get_officer_cap()`, `get_free_officers_at(rank)`; set
  `EconomySystem.paid_officers`; react to `station_debt_over_limit` (mood) and to donations
  (`income_received(&"station", amount, &"donation")`, mood +3 in `economy_config.tres`).
- Game scene: `SaveSystem.autosave_enabled = true` when gameplay starts; `request_autosave(&"station")` on entering
  the station; `block_autosave(&"chase")` / `unblock_autosave(&"chase")`; manual save only when
  `SaveSystem.can_manual_save()`. New game: `reset_state()` on RankSystem, EconomySystem, CrimeSystem.

## Plan contradictions found and how they were resolved

1. **Salary period.** The task asked for salary "per in-game day"; plan 00, CLAUDE.md §7.5 and partD all say
   **weekly** (500 + 150 × rank), and partD's totals (about $23,000 of salary over the game) only work weekly.
   Implemented weekly: `salary_period_days = 7`, first pay day 7, 08:00. Daily is one number away
   (`salary_period_days = 1`, `salary_first_day = 1` in `data/economy/economy_config.tres`). Lead to decide.
2. **Crime scale.** The stub said 0.0–1.0; every plan part says 0–100. Implemented 0–100 (`crime`, `trust` arrays).
3. **Autosave slots.** The task said "3 slots + autosave"; CLAUDE.md §7.9 and partG say 3 manual + 2 autosaves
   taking turns. Implemented both: slot 0 = `auto_a.json` / `auto_b.json`.
4. **Tier "1–24" with fractional crime.** Arrest deltas are fractional (-0.5, ×1.5 = -0.75), so crime can be 0.5.
   Anything above 0 and below 25 is "almost clean"; only exactly 0 is "clean".
5. **Bonus stacking** (not stated): clean +50% and self-transport +25% are both on the base XP (×1.75 together).
6. **Hospital fee with too little money** (not stated): the personal wallet is charged what it has, never below 0.
7. **Trust for a better tier:** partA "+5 for passing a crime tier downward" – applied +5 per tier crossed
   (cleaning 35 → 0 crosses two tiers: +10).
8. **Armory and garage as prerequisites:** partD says nothing can be bought without the armory and the garage
   restores the old cruiser, so every priced armory item has `required_item = armory` and
   `old_cruiser_repair` ($1,500, rank 2) needs `garage` ($6,000, rank 2).
9. **Station debt:** wages are always paid; the fund may go below -$5,000; the signal tells the officer system
   (plan: "mood drops", "nobody is fired").

## Known problems / not done

- Not done: garage (Buddy) upgrades table, uniform hats / watches price ranges, helicopter weekly upkeep is a
  service item but not charged automatically, confiscated raid money (`add_income(&"station", x, &"raid")` works),
  the challenge list, officer XP. Mission ids are assumed to be `m_<chapter>_<n>` (partG example).
- During `load_from_slot`, the time section is applied before crime / economy; a jump of the clock can make the
  old (pre-load) state fire `hour_changed` work, which is then overwritten by the loaded sections. End state is
  correct, but a UI that toasts `salary_paid` during a load could show one.
- The `.tres` files were written by `ResourceSaver` (a one-off generator kept outside the repo); edit them in the
  editor or by hand from now on.

## For the lead to merge

- `localization/parts/systems.csv` → `python3 tools/merge_strings.py`, then `--import`.
- No new autoloads, project settings, input actions or constants. Uses `Constants.DISTRICT_COUNT`,
  `QUALITY_TRAFFIC_CAP`, `CRIMINAL_CARS_MAX_FRACTION`, `SAVE_DIR`, `SAVE_FORMAT_VERSION`, `MANUAL_SAVE_SLOTS`,
  `AUTOSAVE_INTERVAL_S`, `GAME_VERSION`.
- Decide item 1 above (weekly vs daily salary).

## Exact APIs

### RankSystem API (`res://autoload/rank_system.gd`)

- `signal xp_gained(amount: int, total: int)` – Emitted when XP is added (amount > 0).
- `signal rank_up(new_rank: int)` – Emitted once for every rank reached (several in a row if one big award jumps ranks).
- `signal unlock_granted(unlock_id: StringName)` – Emitted once for every unlock id granted by a new rank.
- `signal xp_lost(amount: int, total: int)` – Emitted when a penalty takes XP away (`amount` > 0 is the XP removed).
- `signal rank_unlocks_granted(new_rank: int, unlock_ids: Array[StringName])` – Emitted after rank_up with everything the new rank opened (for the ceremony cards).
- `const FIRST_RANK: int = 1`
- `const RANK_TABLE_PATH: String = "res://data/ranks/rank_table.tres"`
- `const STATE_VERSION: int = 1` – Format of this system's section in the save file.
- `var xp: int` – Total experience points.
- `var rank: int` – Current rank, starting at FIRST_RANK.
- `var unlocks: Array[StringName]` – Ids of everything unlocked so far.
- `var pending_ceremonies: Array[int]` – Ranks reached whose ceremony was not shown yet (oldest first). The UI pops them after the mission.
- `var cleaned_districts_rewarded: Array[int]` – District indexes that already gave their one-time "district cleaned" XP.
- `var table: RankTable` – The loaded ladder and rules.
- `func reset_state() -> void` – Back to a new game: rank 1, 0 XP, the rank-1 unlocks. No signals.
- `func is_unlocked(unlock_id: StringName) -> bool` – True when the unlock id was granted.
- `func get_rank_data(rank_number: int) -> RankData` – Row of `rank_number` in the ladder, or null.
- `func get_max_rank() -> int` – Highest rank number (20).
- `func get_rank_name_key(rank_number: int = 0) -> String` – Translation key of the name of `rank_number` (the current rank when 0).
- `func get_xp_required(rank_number: int) -> int` – Total XP needed for `rank_number`.
- `func get_xp_to_next_rank() -> int` – XP still missing to the next rank (0 at the top rank).
- `func get_progress_to_next_rank() -> float` – Progress 0..1 between the current rank and the next one (1.0 at the top).
- `func get_unlocks_for_rank(rank_number: int) -> Array[StringName]` – Unlock ids that `rank_number` opens.
- `static func get_unlock_name_key(unlock_id: StringName) -> String` – Translation key of an unlock id (UNLOCK_<ID in upper case>).
- `func get_officer_cap(rank_number: int = 0) -> int` – Recruited-officer cap (on top of the two partners) at `rank_number` (the current rank when 0).
- `func get_free_officers_at(rank_number: int) -> int` – Officers that join for free when `rank_number` is reached.
- `func get_ceremony_size(rank_number: int) -> StringName` – Ceremony size of `rank_number`: &"small", &"large" or &"huge".
- `func compute_rank_for_xp(total_xp: int, flags_met: bool) -> int` – The rank that `total_xp` earns; `flags_met` = the rank-20 story flag is set. Pure: changes nothing.
- `func compute_xp(source: StringName, amount: int, clean_arrest: bool = false, self_transport: bool = false) -> int` – XP that an award of `amount` from `source` is worth. Fixed sources (missions, challenges...) return the amount unchanged. Dispatch and open-world arrests add +50% for a clean arrest and +25% for driving the suspect in yourself (both on the base amount, rounded).
- `func add_xp(source: StringName, amount: int, clean_arrest: bool = false, self_transport: bool = false) -> int` – Adds XP from `source`: &"mission", &"story", &"side", &"spy", &"partner", &"challenge", &"dispatch", &"open_world", &"district_cleaned" or &"debug". The bonuses count only for &"dispatch" and &"open_world". Returns the XP actually added (negative for a penalty).
- `func add_bonus_xp(bonus_id: StringName) -> int` – Adds a flat dispatch / open-world bonus or penalty by id: &"shot_prevented" (+100), &"life_saved" (+150), &"civilian_hurt" (-200), &"unjustified_shot" (-100). Returns the XP change.
- `func award_open_world_arrest(suspect_type: StringName, clean_arrest: bool, self_transport: bool = false) -> int` – XP for an open-world arrest of `suspect_type` (partE §4.3, data/economy/arrest_rewards.tres) with the clean and self-transport bonuses. Returns the XP added (0 for an unknown type).
- `func is_rank_flag_met(rank_number: int) -> bool` – True when the story flag of `rank_number` is set, or the rank needs none.
- `func can_start_mission(mission_id: StringName) -> bool` – Soft gate before a chapter's last mission: true when the player may start `mission_id`.
- `func has_pending_ceremony() -> bool` – True while a reached rank still waits for its ceremony.
- `func pop_pending_ceremony() -> int` – Takes the oldest rank that waits for its ceremony (0 when none).
- `func get_save_state() -> Dictionary` – Save contract: this system's section of the save file (JSON-safe values only).
- `func apply_save_state(state: Dictionary) -> void` – Save contract: restores what get_save_state() returned (numbers may arrive as floats from JSON). Emits no signals.

### EconomySystem API (`res://autoload/economy_system.gd`)

- `signal funds_changed(station_funds: int, personal_funds: int)`
- `signal purchase_made(item_id: StringName, cost: int)`
- `signal purchase_failed(item_id: StringName, reason: StringName)` – A purchase was refused. `reason`: &"unknown_item", &"rank_too_low", &"mission_required", &"item_required", &"already_owned", &"max_count", &"not_enough_money", &"station_frozen".
- `signal income_received(wallet: StringName, amount: int, source: StringName)` – Money came in. `wallet` is &"station" or &"personal"; `source` says from what.
- `signal expense_paid(wallet: StringName, amount: int, source: StringName)` – Money went out (purchases excluded: see purchase_made).
- `signal salary_paid(amount: int, day: int)` – The salary was paid (personal wallet).
- `signal station_debt_over_limit(debt: int)` – The station is deeper in debt than the limit after paying wages (officers' mood drops).
- `const WALLET_STATION: StringName = &"station"`
- `const WALLET_PERSONAL: StringName = &"personal"`
- `const STATE_VERSION: int = 1` – Format of this system's section in the save file.
- `var station_funds: int` – Money of the police station.
- `var personal_funds: int` – The player's own money.
- `var owned_items: Dictionary` – Owned items: item id (String) -> count.
- `var bounties_paid: Array[StringName]` – Mafia heads whose bounty was paid.
- `var grants_paid: Array[int]` – District indexes whose city grant was paid.
- `var paid_officers: int` – Recruited officers on the payroll (set by the officer system; the partners are not counted).
- `var station_frozen: bool` – True while the station fund is frozen (suspension, missions 5.7-5.8): no station purchases.
- `var next_salary_day: int` – Game day of the next salary and of the next weekly city budget.
- `var next_budget_day: int`
- `var last_wage_day: int` – Last game day on which the daily wages were paid.
- `var config: EconomyConfig` – Rules and prices.
- `var price_tables: Array[PriceTable]`
- `func reset_state() -> void` – Back to a new game: opening grant, empty wallet, nothing owned. No signals.
- `func get_funds(wallet: StringName) -> int` – Money in `wallet` (&"station" or &"personal").
- `func get_item(item_id: StringName) -> ShopItemData` – The shop item with `item_id`, or null.
- `func get_price(item_id: StringName) -> int` – Price of `item_id` (-1 when unknown).
- `func get_owned_count(item_id: StringName) -> int` – How many of `item_id` are owned.
- `func owns(item_id: StringName) -> bool` – True when at least one `item_id` is owned.
- `func get_items_in_category(category: StringName) -> Array[ShopItemData]` – Items of one category (e.g. &"equipment"), in table order.
- `func compute_salary(rank_number: int) -> int` – Salary for `rank_number`: salary_base + salary_per_rank * rank (500 + 150 x rank).
- `func compute_weekly_budget(rank_number: int) -> int` – Weekly city budget for `rank_number` (500 x rank).
- `func get_grade(score: int) -> StringName` – Grade id of a mission score: &"excellent" (1400+), &"very_good" (1150-1399), &"good" (900-1149), &"pass" (below 900).
- `func get_grade_multiplier(score: int) -> float` – Money multiplier of a mission score (x1.25 / x1.1 / x1 / x0.9).
- `func compute_mission_reward(base_reward: int, score: int, clean_arrest: bool) -> int` – Mission money = base x grade multiplier x 2 when the arrest was clean (rounded to whole dollars). XP is not affected (RankSystem gives mission XP unchanged).
- `func compute_vehicle_repair_cost(vehicle_price: int, damage_stages: int) -> int` – Repair cost of a vehicle: 10% of its price for each damage stage.
- `func get_hospital_fee(difficulty: StringName) -> int` – Hospital fee of `difficulty` (&"easy", &"normal", &"hard"); 0 when unknown.
- `func get_purchase_block_reason(item_id: StringName) -> StringName` – Why `item_id` cannot be bought now (&"" when it can). See purchase_failed for the ids.
- `static func get_purchase_fail_key(reason: StringName) -> String` – Translation key of a purchase_failed reason (PURCHASE_FAIL_<REASON>).
- `static func get_grade_name_key(grade: StringName) -> String` – Translation key of a grade id from get_grade() (GRADE_<ID>).
- `static func get_wallet_name_key(wallet: StringName) -> String` – Translation key of a wallet (&"station" -> WALLET_STATION, &"personal" -> WALLET_PERSONAL).
- `func can_purchase(item_id: StringName) -> bool` – True when `item_id` can be bought now.
- `func purchase(item_id: StringName) -> bool` – Buys `item_id` from its wallet after every check. Emits purchase_made and funds_changed, or purchase_failed. Free (handed-out) items are taken the same way, at cost 0.
- `func add_income(wallet: StringName, amount: int, source: StringName) -> bool` – Adds `amount` (> 0) to `wallet` from `source`. Returns false for a bad amount.
- `func pay_expense(wallet: StringName, amount: int, source: StringName, allow_debt: bool = false) -> bool` – Pays `amount` (> 0) from `wallet` for `source` (tow, damage...). The station may go into debt only when `allow_debt`; the personal wallet never goes below 0 (returns false).
- `func donate_to_station(amount: int) -> bool` – Moves `amount` from the personal wallet to the station ("donation"). The other way does not exist.
- `func award_mission_reward(mission_id: StringName, base_reward: int, score: int, clean_arrest: bool) -> int` – Pays a mission's money to the station: base x grade x2 when clean. Returns the amount paid.
- `func award_fixed_station_income(amount: int, source: StringName) -> int` – Fixed money of a dispatch call or other fixed station income (never multiplied).
- `func award_open_world_arrest(suspect_type: StringName) -> int` – Fixed station money for an open-world arrest of `suspect_type` (partE §4.3).
- `func award_bounty(boss_id: StringName) -> int` – Personal bounty for a mafia head (&"snake", &"baron", &"captain", &"fox", &"shadow"), once each. Returns the amount paid (0 when unknown or already paid).
- `func award_district_grant(district: int) -> int` – City grant for a cleaned district, once per district. Returns the amount paid.
- `func charge_hospital_fee(difficulty: StringName) -> int` – Hospital fee after the player was hurt and no partner came: from the personal wallet, as much as there is (the wallet never goes below 0). Returns the amount charged.
- `func process_clock(day: int, hour: float) -> void` – Pays every salary, weekly budget and daily wage that is due at game `day` and `hour` (catches up when the clock jumped). Called on every game hour; safe to call again.
- `func get_save_state() -> Dictionary` – Save contract: this system's section of the save file (JSON-safe values only).
- `func apply_save_state(state: Dictionary) -> void` – Save contract: restores what get_save_state() returned. Emits funds_changed once.

### CrimeSystem API (`res://autoload/crime_system.gd`)

- `signal crime_changed(district: int, value: float)`
- `signal trust_changed(district: int, value: float)`
- `signal district_cleaned(district: int)`
- `signal tier_changed(district: int, old_tier: int, new_tier: int)` – The crime tier of a district changed (0 = controlled ... 4 = clean).
- `signal boss_arrested(boss_id: StringName)` – A mafia head was arrested; his districts will be cleaned at the next morning step.
- `const CONFIG_PATH: String = "res://data/districts/crime_config.tres"`
- `const STATE_VERSION: int = 1` – Format of this system's section in the save file.
- `const TIER_CONTROLLED: int = 0`
- `const TIER_DANGEROUS: int = 1`
- `const TIER_RECOVERING: int = 2`
- `const TIER_ALMOST_CLEAN: int = 3`
- `const TIER_CLEAN: int = 4`
- `var crime: Array[float]` – Crime meter per district, 0 .. 100.
- `var trust: Array[float]` – Trust meter per district, 0 .. 100.
- `var boss_free: Array[bool]` – True while the district's mafia head is free (not arrested yet), per district.
- `var cleaned: Array[bool]` – True once the district reached 0 and became "clean" (the grant and XP were given), per district.
- `var pending_clean: Array[bool]` – True when the head was arrested and the district waits for the morning step, per district.
- `var activity_today: Array[bool]` – Police activity (calls, arrests, patrol) seen today, per district.
- `var patrol_removed_today: Array[float]` – Crime already removed today by the player's own patrol (positive), per district.
- `var patrol_units: Array[Array]` – Patrol units posted per district: an Array of unit type ids (&"cruiser", &"motorcycle", &"k9", &"detectives") for each district.
- `var config: CrimeConfig` – Rules and the seven districts.
- `var districts: Array[DistrictData]`
- `func reset_state() -> void` – Back to a new game: start values of every district. No signals.
- `func get_district_data(district: int) -> DistrictData` – The DistrictData of `district`, or null.
- `func get_district_index(district_id: StringName) -> int` – Index of the district with `district_id` (-1 when unknown).
- `func get_district_name_key(district: int) -> String` – Translation key of the district name.
- `func get_crime(district: int) -> float` – Crime 0..100 of `district`.
- `func get_trust(district: int) -> float` – Trust 0..100 of `district`.
- `func get_crime_min(district: int) -> float` – Lowest crime the district may have now: the floor (35) while its mafia head is free, else 0.
- `func get_crime_max(district: int) -> float` – Highest crime the district may have now: its start value, or 10 once it was cleaned.
- `func get_tier_for_value(value: float) -> int` – Tier of a crime value: TIER_CONTROLLED (75-100), TIER_DANGEROUS (50-74), TIER_RECOVERING (25-49), TIER_ALMOST_CLEAN (1-24, i.e. above 0 and below 25), TIER_CLEAN (0).
- `func get_tier(district: int) -> int` – Crime tier of `district`.
- `func get_tier_id(tier: int) -> StringName` – Tier id (&"controlled", &"dangerous", &"recovering", &"almost_clean", &"clean").
- `func get_tier_name_key(tier: int) -> String` – Translation key of the tier name shown on the crime meter.
- `func get_tier_color(tier: int) -> Color` – Color of the tier (red, orange, yellow, green, green).
- `func get_trust_tier_for_value(value: float) -> int` – Trust tier of a trust value: 0 suspicious (0-24), 1 careful (25-49), 2 cooperative (50-74), 3 with you (75-100).
- `func get_trust_tier(district: int) -> int` – Trust tier of `district`.
- `func get_trust_tier_name_key(tier: int) -> String` – Translation key of a trust tier.
- `func compute_criminal_car_count(crime_value: float, is_night: bool, quality_level: int) -> int` – Max criminal cars for a crime value: ceil(crime x 0.08) by day, ceil(crime x 0.12) by night, never more than half of the traffic cap of `quality_level` (Constants.QUALITY_TRAFFIC_CAP x Constants.CRIMINAL_CARS_MAX_FRACTION), and 0 at crime 0.
- `func get_criminal_car_count(district: int, is_night: bool, quality_level: int) -> int` – Max criminal cars around the player in `district` now.
- `func set_crime(district: int, value: float) -> float` – Sets the crime of `district` inside the allowed range (floor / start value / cleaned cap). Emits crime_changed and tier_changed; a tier that improves raises trust (+5). Returns the new value.
- `func change_crime(district: int, delta: float) -> float` – Changes the crime of `district` by `delta` (clamped by the rules). Returns the new value.
- `func apply_event(district: int, event_id: StringName, amount: float = 0.0, clean_arrest: bool = false) -> float` – Applies a crime event from crime_config.tres: &"call_unanswered" (+2), &"crime_succeeded" (+3), &"criminal_car_escaped" (+1), &"idle_day" (+2), &"criminal_car_stopped" (-2), &"hotspot_cleared" (-4), &"player_patrol_hour" (-1, at most -3 a day). For the variable events &"dispatch_arrest" (-1..-3), &"side_mission" (-3..-6) and &"story_mission" (-5..-12) pass `amount` (clamped to the range; 0 = the mildest). `clean_arrest` with an arrest event multiplies a reduction by 1.5. Returns the change actually applied.
- `func apply_arrest(district: int, suspect_type: StringName, context: StringName, clean_arrest: bool) -> float` – Crime change of an arrest of `suspect_type` (partE §4.3: petty -0.5, gang member -1, armed soldier -2). `context` is &"dispatch", &"open_world" or &"mission"; a clean arrest multiplies the reduction by 1.5 only in a dispatch call or the open world. A clean arrest also raises trust (+1). Returns the change applied.
- `func record_activity(district: int) -> void` – Marks police activity in `district` today (stops the idle-day rise).
- `func add_patrol_unit(district: int, unit_type: StringName) -> bool` – Posts a patrol unit of `unit_type` in `district`.
- `func remove_patrol_unit(district: int, unit_type: StringName) -> bool` – Takes one patrol unit of `unit_type` off `district`.
- `func compute_patrol_delta(district: int) -> float` – Daily crime change of the patrol units in `district`: full for the first three units, half from the fourth on (strongest units count first).
- `func change_trust(district: int, delta: float) -> float` – Changes trust of `district` by `delta` (0..100). Returns the new value.
- `func apply_trust_event(district: int, event_id: StringName, amount: float = 0.0) -> float` – Applies a trust event from crime_config.tres (e.g. &"fast_response" +1, &"pedestrian_hit" -5). Variable events (&"resident_side_mission" +3..+5, &"civilian_car_hit_chase" -1..-5) take `amount` (0 = the mildest). Returns the new trust.
- `func arrest_boss(boss_id: StringName) -> Array[int]` – The mafia head `boss_id` was arrested: the floor of his districts is gone now, and they drop to 0 at the next morning step (complete_pending_cleanups). Returns the affected district indexes.
- `func complete_pending_cleanups() -> Array[int]` – The morning step after a head's arrest (chapter-end scene, or the morning hour): every district that waits drops to 0 and becomes clean; district_cleaned is emitted once per district (the economy pays the $20,000 grant, the rank system the 500 XP). Returns the cleaned indexes.
- `func process_day_end() -> void` – End of a game day: +2 in every district with a free head and no police activity today, the patrol units' daily reduction, then the daily counters start again.
- `func get_save_state() -> Dictionary` – Save contract: this system's section of the save file (JSON-safe values only).
- `func apply_save_state(state: Dictionary) -> void` – Save contract: restores what get_save_state() returned. Emits crime_changed and trust_changed for every district so the world can refresh.

### SaveSystem API (`res://autoload/save_system.gd`)

- `signal saved(slot: int)`
- `signal loaded(slot: int)`
- `signal save_failed(slot: int, reason: StringName)` – Saving failed (`reason`: &"bad_slot", &"write_failed", &"rename_failed", &"dir_failed").
- `signal load_failed(slot: int, reason: StringName)` – Loading failed (`reason`: &"bad_slot", &"missing", &"corrupt", &"newer_version", &"migration_failed").
- `signal backup_used(slot: int, path: String)` – A file was broken and its backup (or the other autosave) was used.
- `const AUTOSAVE_SLOT: int = 0` – Slot used for autosave.
- `const SECTIONS: Array[Array] = [` – Section name in the save file -> autoload name. Applied in this order on load.
- `const MANUAL_FILE_FORMAT: String = "slot_%d.json"`
- `const AUTOSAVE_FILES: Array[String] = ["auto_a.json", "auto_b.json"]`
- `const THUMBNAIL_FORMAT: String = "slot_%d.png"`
- `const TMP_SUFFIX: String = ".tmp"`
- `const BACKUP_SUFFIX: String = ".bak"`
- `const THUMBNAIL_SIZE: Vector2i = Vector2i(320, 180)`
- `var slot: int` – Slot of the last save or load.
- `var save_dir: String` – Folder of the save files (tests point it to a temporary folder).
- `var autosave_enabled: bool` – Autosave on its triggers (end of mission, rank up, station, every 10 real minutes of free patrol). Off until gameplay starts; the game scene turns it on.
- `var autosave_blockers: Array[StringName]` – Reasons that block autosave right now (e.g. &"chase", &"shooting"); see block_autosave().
- `var autosave_timer: float` – Real seconds of free patrol since the last autosave.
- `var migrations: Dictionary` – Migration steps: from-version (int) -> Callable(data: Dictionary) -> Dictionary.
- `func is_valid_slot(slot_number: int) -> bool` – True for 0 (autosave) and 1 .. Constants.MANUAL_SAVE_SLOTS.
- `func get_slot_path(slot_number: int) -> String` – Path of a manual slot's file.
- `func get_autosave_paths() -> Array[String]` – Paths of the two autosave files.
- `func can_manual_save() -> bool` – Manual saves are allowed only in free patrol (no mission running).
- `func can_autosave() -> bool` – Autosave by the timer is allowed in free patrol only, with no blocker (chase, shooting...).
- `func block_autosave(reason: StringName) -> void` – Blocks autosave while `reason` lasts (e.g. &"chase").
- `func unblock_autosave(reason: StringName) -> void` – Ends a block started with block_autosave().
- `func request_autosave(reason: StringName) -> bool` – Autosaves now for `reason` (&"mission_end", &"station", &"rank_up"...) when allowed. The end of a mission always may save. Returns true when it saved.
- `func collect_save_data(slot_number: int) -> Dictionary` – Everything that goes into a save file, "version" first.
- `func save_to_slot(slot_number: int, thumbnail: Image = null) -> bool` – Saves the game to `slot_number` (0 = autosave, 1..3 manual). `thumbnail` (optional) is written as slot_N.png at 320x180 for the load screen. Emits saved or save_failed.
- `func write_json_atomic(path: String, data: Dictionary) -> StringName` – Writes `data` as JSON to `path` safely: .tmp first, the old file to .bak, then rename. Returns &"" on success or a failure reason.
- `func has_save(slot_number: int) -> bool` – True when `slot_number` has a readable save (its file, its backup or, for 0, either autosave).
- `func get_slot_info(slot_number: int) -> Dictionary` – Short info for the load screen: {"exists", "saved_at", "summary", "version"}.
- `func read_slot_data(slot_number: int) -> Dictionary` – The parsed, valid, migrated data of a slot, or {} when there is none. Uses the backup / the other autosave when a file is broken (emits backup_used).
- `func load_from_slot(slot_number: int) -> bool` – Loads `slot_number` into every participating system. Emits loaded or load_failed.
- `func apply_save_data(data: Dictionary) -> void` – Hands every section of `data` to its system (SECTIONS order).
- `func migrate(data: Dictionary) -> Dictionary` – Brings `data` up to Constants.SAVE_FORMAT_VERSION with the registered migration steps. Returns {} when a step is missing or the file is newer than this game.
- `func delete_slot(slot_number: int) -> void` – Deletes a manual slot (its file, backup and thumbnail).

