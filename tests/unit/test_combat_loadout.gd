extends TestCase
## What the officer carries (partE §7.2-7.3, canon §3): ranks, purchases, places on the belt, magazines, refill
## prices, things lent by a mission, undercover clothes, places without weapons, saving.

var _loadout: PlayerLoadout
var _notes: Array[String] = []


func before_each() -> void:
	RankSystem.reset_state()
	EconomySystem.reset_state()
	MissionManager.reset_progress()
	CombatState.reset()
	GameState.flags.erase(PlayerLoadout.FLAG)
	_notes.clear()
	_make()


func after_each() -> void:
	_drop()
	GameState.flags.erase(PlayerLoadout.FLAG)
	RankSystem.reset_state()
	EconomySystem.reset_state()
	MissionManager.reset_progress()


func _make() -> void:
	_loadout = PlayerLoadout.new()
	add_child(_loadout)
	_loadout.note.connect(func(key: String) -> void: _notes.append(key))


func _drop() -> void:
	if is_instance_valid(_loadout):
		_loadout.free()


func _reach_rank(rank: int) -> void:
	RankSystem.rank = rank
	_loadout.refresh()


func _finish(missions: Array[StringName]) -> void:
	for id: StringName in missions:
		if not MissionManager.completed_missions.has(id):
			MissionManager.completed_missions.append(id)
	_loadout.refresh()


func test_first_day_only_hands_camera_and_one_tie() -> void:
	assert_true(_loadout.has_item(GearCatalog.HANDS))
	assert_true(_loadout.has_item(GearCatalog.CAMERA), "the evidence camera is his from the start")
	assert_false(_loadout.has_item(GearCatalog.PISTOL))
	assert_false(_loadout.has_item(GearCatalog.BATON))
	assert_false(_loadout.has_item(GearCatalog.HANDCUFFS))
	assert_eq(_loadout.get_uses(GearCatalog.PLASTIC_CUFFS), 1, "one plastic tie in mission 0.1")
	assert_eq(_loadout.current, GearCatalog.HANDS)
	assert_true(_loadout.has_restraint())
	assert_eq(_loadout.use_restraint(), GearCatalog.PLASTIC_CUFFS)
	assert_false(_loadout.has_restraint(), "it was the only one")


func test_missions_and_ranks_unlock() -> void:
	_finish([&"m_0_1", &"m_0_2", &"m_0_3"])
	assert_true(_loadout.has_item(GearCatalog.BATON), "the baton after 0.3")
	_reach_rank(2)
	assert_true(_loadout.has_item(GearCatalog.HANDCUFFS))
	assert_true(_loadout.has_item(GearCatalog.FLASHLIGHT))
	assert_false(_loadout.has_item(GearCatalog.PISTOL), "the pistol waits for rank 3")
	_reach_rank(3)
	assert_true(_loadout.has_item(GearCatalog.PISTOL))
	assert_eq(_loadout.vest, GearCatalog.VEST_1)
	assert_eq(_loadout.get_loaded(GearCatalog.PISTOL), _loadout.get_magazine_size(GearCatalog.PISTOL))
	assert_false(_loadout.has_item(GearCatalog.TASER), "the taser is bought")
	assert_false(_loadout.has_item(GearCatalog.FORENSIC_BASIC))
	_finish([&"m_0_4"])
	assert_eq(_loadout.get_forensic_kit(), GearCatalog.FORENSIC_BASIC, "the kit after 0.4")


func test_buying_puts_it_on() -> void:
	_reach_rank(3)
	EconomySystem.add_income(EconomySystem.WALLET_STATION, 20000, &"test")
	assert_false(EconomySystem.purchase(GearCatalog.TASER), "the armory room comes first")
	EconomySystem.owned_items["armory"] = 1
	assert_true(EconomySystem.purchase(GearCatalog.TASER))
	assert_true(_loadout.has_item(GearCatalog.TASER))
	assert_eq(_loadout.get_loaded(GearCatalog.TASER) + _loadout.get_reserve(GearCatalog.TASER), 4, "four cartridges")
	assert_false(EconomySystem.purchase(GearCatalog.SHOTGUN), "rank 9")


func test_belt_has_four_places_and_two_long_guns() -> void:
	_reach_rank(16)
	for id: StringName in [&"taser", &"pepper_spray", &"rubber_rifle", &"shotgun", &"special_rifle", &"riot_shield"]:
		EconomySystem.owned_items[String(id)] = 1
	_loadout.refresh()
	assert_true(_loadout.belt.size() <= _loadout.get_belt_slots())
	assert_eq(_loadout.hand.size(), 2, "two long things at most")
	assert_false(_loadout.take(GearCatalog.RIFLE), "no place left")
	_loadout.put_back(_loadout.hand[0])
	assert_true(_loadout.take(GearCatalog.RIFLE))
	assert_true(_loadout.has_item(GearCatalog.RIFLE))


func test_put_back_stays_in_the_locker() -> void:
	_reach_rank(3)
	assert_true(_loadout.equip(GearCatalog.PISTOL))
	_loadout.put_back(GearCatalog.PISTOL)
	assert_eq(_loadout.current, GearCatalog.HANDS)
	_loadout.refresh()
	assert_false(_loadout.has_item(GearCatalog.PISTOL), "refresh does not hang it on him again")
	assert_true(_loadout.take(GearCatalog.PISTOL))


func test_magazines_are_counted_one_by_one() -> void:
	_reach_rank(3)
	var size: int = _loadout.get_magazine_size(GearCatalog.PISTOL)
	var total: int = _loadout.get_loaded(GearCatalog.PISTOL) + _loadout.get_reserve(GearCatalog.PISTOL)
	for i: int in 6:
		assert_eq(_loadout.consume_round(GearCatalog.PISTOL), 1)
	assert_eq(_loadout.get_loaded(GearCatalog.PISTOL), size - 6)
	assert_eq(_loadout.swap_magazine(GearCatalog.PISTOL, false), 0)
	assert_eq(_loadout.get_loaded(GearCatalog.PISTOL), size, "the fullest one goes in")
	assert_eq(_loadout.get_loaded(GearCatalog.PISTOL) + _loadout.get_reserve(GearCatalog.PISTOL), total - 6, "calm: the half-full one is kept")
	_loadout.consume_round(GearCatalog.PISTOL, 4)
	assert_eq(_loadout.swap_magazine(GearCatalog.PISTOL, true), size - 4, "in a hurry it falls to the ground")
	assert_eq(_loadout.get_loaded(GearCatalog.PISTOL) + _loadout.get_reserve(GearCatalog.PISTOL), total - 6 - size)
	assert_true(_loadout.add_magazine(GearCatalog.PISTOL, size - 4), "and can be picked up")


func test_tube_guns_load_round_by_round() -> void:
	_loadout.grant_temporary(GearCatalog.SHOTGUN)
	var item: GearItemData = GearCatalog.get_item(GearCatalog.SHOTGUN)
	assert_eq(_loadout.get_loaded(GearCatalog.SHOTGUN) + _loadout.get_reserve(GearCatalog.SHOTGUN), item.rounds_max)
	assert_false(_loadout.load_round(GearCatalog.SHOTGUN), "full")
	_loadout.consume_round(GearCatalog.SHOTGUN)
	assert_true(_loadout.load_round(GearCatalog.SHOTGUN))
	assert_eq(_loadout.get_loaded(GearCatalog.SHOTGUN), item.magazine_size)
	assert_eq(_loadout.get_mode(GearCatalog.SHOTGUN), GearItemData.MODE_SHELL)
	assert_eq(_loadout.toggle_mode(GearCatalog.SHOTGUN), GearItemData.MODE_RUBBER)


func test_refill_is_paid_from_the_station_fund() -> void:
	_reach_rank(3)
	EconomySystem.add_income(EconomySystem.WALLET_STATION, 1000, &"test")
	assert_eq(_loadout.get_refill_cost(), 0)
	_loadout.consume_round(GearCatalog.PISTOL, 15)
	_loadout.swap_magazine(GearCatalog.PISTOL, true)
	_loadout.consume_round(GearCatalog.PISTOL, 5)
	assert_eq(_loadout.get_refill_cost(), 40, "two magazines at $20")
	var before: int = EconomySystem.station_funds
	assert_eq(_loadout.refill_at_armory(), 40)
	assert_eq(EconomySystem.station_funds, before - 40)
	assert_eq(_loadout.get_refill_cost(), 0)
	assert_eq(_loadout.get_loaded(GearCatalog.PISTOL), _loadout.get_magazine_size(GearCatalog.PISTOL))


func test_temporary_items_go_back_after_the_mission() -> void:
	assert_true(_loadout.grant_temporary(GearCatalog.PISTOL, 2))
	assert_true(_loadout.has_item(GearCatalog.PISTOL), "lent before its rank")
	assert_eq(_loadout.get_spares(GearCatalog.PISTOL).size(), 1, "two magazines: one inside, one spare")
	assert_true(_loadout.equip(GearCatalog.PISTOL))
	_loadout._on_mission_completed(&"m_test")
	assert_false(_loadout.has_item(GearCatalog.PISTOL))
	assert_eq(_loadout.current, GearCatalog.HANDS)


func test_places_without_weapons() -> void:
	_reach_rank(3)
	_loadout.equip(GearCatalog.PISTOL)
	_loadout.set_weapons_allowed(false)
	assert_eq(_loadout.current, GearCatalog.HANDS)
	assert_false(_loadout.equip(GearCatalog.PISTOL))
	assert_true(_notes.has("COMBAT_NOTE_NOT_ALLOWED"))
	for item: GearItemData in _loadout.get_wheel_items():
		assert_false(item.item_id == GearCatalog.PISTOL, "not in the wheel")
	_loadout.set_weapons_allowed(true)
	assert_true(_loadout.equip(GearCatalog.PISTOL))


func test_undercover_has_no_visible_weapon() -> void:
	_reach_rank(3)
	_loadout.equip(GearCatalog.PISTOL)
	_loadout.set_undercover(true)
	assert_eq(_loadout.current, GearCatalog.HANDS)
	assert_false(_loadout.equip(GearCatalog.PISTOL), "nobody draws in a quiet street")
	CombatState.begin_crime(&"test")
	assert_true(_loadout.equip(GearCatalog.PISTOL), "in danger he may")
	assert_false(_loadout.undercover, "and the disguise is over")
	CombatState.reset()


func test_mouse_wheel_goes_round_the_quick_items() -> void:
	_reach_rank(3)
	_finish([&"m_0_1", &"m_0_2", &"m_0_3"])
	EconomySystem.owned_items["taser"] = 1
	_loadout.refresh()
	var seen: Array[StringName] = []
	for i: int in 4:
		seen.append(_loadout.cycle(1))
	assert_eq(seen, [GearCatalog.BATON, GearCatalog.TASER, GearCatalog.PISTOL, GearCatalog.HANDS] as Array[StringName])
	assert_eq(_loadout.cycle(-1), GearCatalog.PISTOL)


func test_state_survives_save_and_load() -> void:
	_reach_rank(9)
	EconomySystem.owned_items["shotgun"] = 1
	_loadout.refresh()
	_loadout.consume_round(GearCatalog.PISTOL, 7)
	_loadout.consume_round(GearCatalog.SHOTGUN, 2)
	_loadout.toggle_mode(GearCatalog.SHOTGUN)
	_loadout.vest_condition = 12.0
	_loadout.put_back(GearCatalog.HANDCUFFS)
	# As the save file does it: through JSON, numbers come back as float.
	var text: String = JSON.stringify(GameState.flags[PlayerLoadout.FLAG])
	_drop()
	GameState.flags[PlayerLoadout.FLAG] = JSON.parse_string(text)
	_make()
	assert_eq(_loadout.get_loaded(GearCatalog.PISTOL), 8)
	assert_eq(_loadout.get_loaded(GearCatalog.SHOTGUN), 4)
	assert_eq(_loadout.get_mode(GearCatalog.SHOTGUN), GearItemData.MODE_RUBBER)
	assert_near(_loadout.vest_condition, 12.0, 0.01)
	assert_false(_loadout.has_item(GearCatalog.HANDCUFFS), "left in the locker")


func test_hospital_on_hard_costs_ammunition() -> void:
	_reach_rank(3)
	var before: int = _loadout.get_reserve(GearCatalog.PISTOL)
	_loadout.lose_ammo(0.5)
	assert_true(_loadout.get_reserve(GearCatalog.PISTOL) < before)
	assert_true(_loadout.get_loaded(GearCatalog.PISTOL) > 0, "the one in the pistol stays")


func test_upgrades_of_the_pistol() -> void:
	_reach_rank(12)
	var before: int = _loadout.get_magazine_size(GearCatalog.PISTOL)
	EconomySystem.owned_items["extended_magazine"] = 1
	_loadout.refresh()
	assert_true(_loadout.get_magazine_size(GearCatalog.PISTOL) > before, "extended magazine")


func test_ammo_box_of_the_partner() -> void:
	_reach_rank(3)
	assert_false(_loadout.take_ammo_box(), "nothing is missing")
	for i: int in 3:
		_loadout.consume_round(GearCatalog.PISTOL, 15)
		_loadout.swap_magazine(GearCatalog.PISTOL, true)
	var before: int = _loadout.get_loaded(GearCatalog.PISTOL) + _loadout.get_reserve(GearCatalog.PISTOL)
	assert_true(_loadout.take_ammo_box())
	var after: int = _loadout.get_loaded(GearCatalog.PISTOL) + _loadout.get_reserve(GearCatalog.PISTOL)
	assert_eq(after, before + 2 * _loadout.get_magazine_size(GearCatalog.PISTOL), "two magazines")
