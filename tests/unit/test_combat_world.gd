extends TestCase
## Combat things in the world: spike strip, locked door, evidence and laboratory, boot stock, locker screen, gear
## wheel, HUD texts, hospital, and the CombatDirector in the real game world with the real keys.

const GAME_WORLD_SCENE: String = "res://world/game/game_world.tscn"
const DT: float = 1.0 / 60.0

var _yard: Node3D
var _player: PlayerController
var _world: GameWorld


func before_each() -> void:
	RankSystem.reset_state()
	EconomySystem.reset_state()
	MissionManager.reset_progress()
	CrimeSystem.reset_state()
	for flag: StringName in [PlayerLoadout.FLAG, TrunkStock.FLAG, EvidenceLog.FLAG]:
		GameState.flags.erase(flag)
	GameState.difficulty = DifficultyRules.NORMAL
	CombatState.reset()
	CombatGroup.reset_all()
	_yard = null
	_world = null
	_player = null


func after_each() -> void:
	for action: StringName in [&"gear_wheel", &"aim", &"fire"]:
		Input.action_release(action)
	for node: Node in [_yard, _world]:
		if node != null:
			remove_child(node)
			node.queue_free()
	Engine.time_scale = 1.0
	LockableDoor.lockpick_handler = Callable()
	MissionManager.reset_progress()
	RadioSystem.reset()
	RankSystem.reset_state()
	EconomySystem.reset_state()
	CrimeSystem.reset_state()
	CombatState.reset()
	for flag: StringName in [PlayerLoadout.FLAG, TrunkStock.FLAG, EvidenceLog.FLAG, GameWorld.WORLD_STATE_FLAG]:
		GameState.flags.erase(flag)


func _make_yard() -> void:
	_yard = Node3D.new()
	add_child(_yard)
	AIPlayground.make_ground(_yard, 80.0)
	_player = AIPlayground.make_player(_yard, Vector3.ZERO, false)
	_player.input_enabled = true
	_player.loadout.auto_save = false


func _reach_rank(rank: int) -> void:
	RankSystem.rank = rank
	if _player != null:
		_player.loadout.refresh()


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _spawn_world(done: Array[StringName] = []) -> GameWorld:
	for id: StringName in done:
		MissionManager.completed_missions.append(id)
	_world = (load(GAME_WORLD_SCENE) as PackedScene).instantiate() as GameWorld
	_world.show_briefing = false
	_world.enable_autosave = false
	_world.capture_mouse = false
	_world.with_life = false
	_world.restore_saved_state = false
	_world.record_world_state = false
	add_child(_world)
	_player = _world.player
	return _world


func _director() -> CombatDirector:
	for node: Node in _world.extension_nodes:
		if node is CombatDirector:
			return node as CombatDirector
	return null


# --- things --------------------------------------------------------------------------------------------------------------

func test_spike_strip_reports_each_vehicle_once() -> void:
	_make_yard()
	var strip: SpikeStrip = SpikeStrip.place(_yard, Vector3(0.0, 0.0, -10.0), Vector3.FORWARD, _player)
	var hits: Array[Node3D] = []
	strip.strip_hit.connect(func(car: Node3D) -> void: hits.append(car))
	var car: Node3D = Node3D.new()
	car.add_to_group(&"suspect_vehicles")
	_yard.add_child(car)
	for z: float in [-16.0, -13.0, -9.0, -6.0, -9.0, -13.0]:
		car.global_position = Vector3(1.0, 0.0, z)
		strip.check_vehicles()
	assert_eq(hits.size(), 1, "rolled over it: once")
	var beside: Node3D = Node3D.new()
	beside.add_to_group(&"suspect_vehicles")
	_yard.add_child(beside)
	for z: float in [-13.0, -9.0]:
		beside.global_position = Vector3(7.0, 0.0, z)
		strip.check_vehicles()
	assert_eq(hits.size(), 1, "the one beside it did not")


func test_lock_waits_for_the_mini_game() -> void:
	_make_yard()
	var post: Node3D = Node3D.new()
	_yard.add_child(post)
	var door: LockableDoor = LockableDoor.attach(post, Vector3.ZERO, 5)
	door.handle.interaction_completed.emit(_player)
	assert_true(door.locked, "without the set it stays shut")
	_player.loadout.grant_temporary(GearCatalog.LOCKPICK)
	var asked: Array[int] = []
	LockableDoor.lockpick_handler = func(_door: LockableDoor, pins: int, _actor: Node) -> void: asked.append(pins)
	door.refresh_for(_player.loadout)
	assert_eq(door.handle.hold_seconds, 0.0, "a tap opens the mini-game")
	door.handle.interaction_completed.emit(_player)
	assert_eq(asked, [5] as Array[int])
	assert_true(door.locked, "the mini-game decides")
	door.unlock(LockableDoor.HOW_PICKED, _player)
	assert_false(door.locked)
	LockableDoor.lockpick_handler = Callable()
	var second: LockableDoor = LockableDoor.attach(post, Vector3.ZERO, 4)
	second.refresh_for(_player.loadout)
	assert_eq(second.handle.hold_seconds, 4.0, "without a mini-game: a second per pin")


func test_evidence_goes_to_the_laboratory_and_can_be_lost() -> void:
	EvidenceLog.clear()
	EvidenceLog.add_item(&"print_1", &"fingerprint", "EVIDENCE_FINGERPRINT", Vector3.ZERO)
	EvidenceLog.add_item(&"print_1", &"fingerprint", "EVIDENCE_FINGERPRINT", Vector3.ZERO)
	assert_eq(EvidenceLog.get_entries().size(), 1, "one piece, once")
	assert_eq(EvidenceLog.find(&"print_1")["lab"], EvidenceLog.LAB_WAITING)
	assert_eq(EvidenceLog.update_lab().size(), 0)
	EvidenceLog.find(&"print_1")["ready_h"] = EvidenceLog.now_hours() - 1.0
	assert_eq(EvidenceLog.update_lab().size(), 1, "a day later the answer is there")
	assert_eq(EvidenceLog.find(&"print_1")["lab"], EvidenceLog.LAB_DONE)
	assert_near(EvidenceLog.lab_hours(&"fingerprint"), 24.0, 0.01)
	EvidenceLog.secure_all()
	EvidenceLog.add_item(&"case_1", &"shell_case", "EVIDENCE_SHELL_CASE", Vector3.ZERO)
	assert_eq(EvidenceLog.drop_unsecured(), 1, "what was not saved is lost")
	assert_true(EvidenceLog.has(&"print_1"))
	assert_false(EvidenceLog.has(&"case_1"))


func test_boot_has_a_small_stock() -> void:
	_make_yard()
	_reach_rank(6)
	EconomySystem.owned_items["spike_strip"] = 1
	_player.loadout.refresh()
	var car: StaticBody3D = AIPlayground.make_police_car_stub(_yard, Vector3(5.0, 0.0, 0.0))
	var stock: TrunkStock = TrunkStock.of(car)
	assert_eq([stock.get_count(TrunkStock.MAGAZINES), stock.get_count(TrunkStock.SPIKES), stock.get_count(TrunkStock.MEDKIT)], [4, 2, 1])
	assert_false(stock.take(TrunkStock.MAGAZINES, _player.loadout), "he has all his magazines")
	_player.loadout.consume_round(GearCatalog.PISTOL, 15)
	_player.loadout.swap_magazine(GearCatalog.PISTOL, true)
	assert_true(stock.take(TrunkStock.MAGAZINES, _player.loadout))
	assert_eq(stock.get_count(TrunkStock.MAGAZINES), 3)
	assert_eq(TrunkStock.of(car).get_count(TrunkStock.MAGAZINES), 3, "kept by the car")
	EconomySystem.add_income(EconomySystem.WALLET_STATION, 500, &"test")
	assert_eq(TrunkStock.get_refill_cost_near(_player), 20)
	assert_eq(TrunkStock.refill_near(_player, _player.loadout), 20)
	assert_true(stock.is_full())


# --- screens -------------------------------------------------------------------------------------------------------------

func test_locker_shows_wears_and_sells() -> void:
	_make_yard()
	_reach_rank(3)
	EconomySystem.add_income(EconomySystem.WALLET_STATION, 5000, &"test")
	var screen: ArmoryScreen = ArmoryScreen.new()
	_yard.add_child(screen)
	screen.setup(_player)
	screen.open_locker()
	assert_true(screen.is_open)
	assert_false(_player.input_enabled, "the officer stands still meanwhile")
	var by_id: Dictionary = {}
	for entry: Dictionary in screen.get_entries():
		by_id[entry["id"]] = entry
		assert_true(TestCase.has_hebrew_letter(tr(entry["name_key"] as String)), "name of %s" % entry["id"])
		assert_false((entry["status"] as String).is_empty(), "status of %s" % entry["id"])
	assert_true(by_id[GearCatalog.TASER]["locked"], "nothing is sold before the armory is built")
	EconomySystem.owned_items["armory"] = 1
	screen.rebuild()
	for entry: Dictionary in screen.get_entries():
		by_id[entry["id"]] = entry
	assert_eq(by_id[GearCatalog.PISTOL]["action"], &"put_back")
	assert_eq(by_id[GearCatalog.TASER]["action"], &"buy")
	assert_eq(by_id[GearCatalog.TASER]["status"], "$600")
	assert_true(by_id[GearCatalog.SHOTGUN]["locked"], "rank 9")
	var before: int = EconomySystem.station_funds
	assert_false(screen.use_card(GearCatalog.TASER), "the first press asks")
	assert_eq(EconomySystem.station_funds, before)
	assert_true(screen.use_card(GearCatalog.TASER), "the second buys")
	assert_eq(EconomySystem.station_funds, before - 600)
	assert_true(_player.loadout.has_item(GearCatalog.TASER))
	assert_true(screen.use_card(GearCatalog.PISTOL))
	assert_false(_player.loadout.has_item(GearCatalog.PISTOL))
	assert_true(screen.use_card(GearCatalog.PISTOL), "and takes it again")
	_player.loadout.consume_round(GearCatalog.PISTOL, 15)
	assert_eq(screen.get_fill_cost(), 20)
	screen.fill_all()
	assert_eq(screen.get_fill_cost(), 0)
	screen.close()
	assert_true(_player.input_enabled)


func test_gear_wheel_opens_slows_and_takes() -> void:
	_make_yard()
	_reach_rank(3)
	EconomySystem.owned_items["taser"] = 1
	_player.loadout.refresh()
	var wheel: GearWheel = GearWheel.new()
	_yard.add_child(wheel)
	wheel.setup(_player)
	Input.action_press(&"gear_wheel")
	for i: int in 30:
		await _frames(1)
		if wheel.is_open:
			break
	assert_true(wheel.is_open, "held: the wheel opens")
	assert_near(Engine.time_scale, DifficultyRules.gear_wheel_speed(), 0.001)
	wheel.point_at(GearCatalog.TASER)
	assert_eq(wheel.items[wheel.hovered].item_id, GearCatalog.TASER)
	Input.action_release(&"gear_wheel")
	for i: int in 10:
		await _frames(1)
	assert_false(wheel.is_open)
	assert_eq(_player.loadout.current, GearCatalog.TASER, "let go: it is in his hand")
	assert_near(Engine.time_scale, 1.0, 0.001)


func test_hud_texts() -> void:
	_make_yard()
	_reach_rank(3)
	var hud: CombatHud = CombatHud.new()
	_yard.add_child(hud)
	hud.setup(_player)
	_player.loadout.equip(GearCatalog.PISTOL)
	_player.loadout.consume_round(GearCatalog.PISTOL, 4)
	hud.refresh()
	assert_true(hud.get_ammo_text().begins_with("11 | 15"), hud.get_ammo_text())
	assert_true(hud.is_panel_visible())
	_player.gear.set_aiming(true)
	_player.gear.block_reason = LineOfFire.KID
	hud.refresh()
	assert_eq(hud.get_sign_text(), tr("COMBAT_HUD_BLOCKED"), "a clear sign why the trigger is locked")
	assert_true(TestCase.has_hebrew_letter(hud.sub_sign.text))
	_player.loadout.grant_temporary(GearCatalog.SHOTGUN)
	_player.loadout.equip(GearCatalog.SHOTGUN)
	hud.refresh()
	assert_eq(hud.get_ammo_text(), "6 + 12")
	_player.take_shot(500.0, null)
	assert_false(hud.is_panel_visible())


func test_hospital_takes_the_fee_the_time_and_the_loose_evidence() -> void:
	_make_yard()
	EconomySystem.add_income(EconomySystem.WALLET_PERSONAL, 1000, &"test")
	EvidenceLog.clear()
	EvidenceLog.add_item(&"loose", &"shell_case", "EVIDENCE_SHELL_CASE", Vector3.ZERO)
	var hospital: HospitalFlow = HospitalFlow.new()
	_yard.add_child(hospital)
	hospital.setup(_player)
	var day: int = TimeWeather.day
	TimeWeather.set_hour(9.0)
	_player.take_shot(500.0, null)
	_player.gear.injury.hospital_needed.emit()
	assert_true(hospital.is_running())
	assert_false(_player.input_enabled)
	hospital._arrive()
	assert_eq(EconomySystem.personal_funds, 700, "$300 on normal")
	assert_near(TimeWeather.hour, 13.0, 0.05, "four hours later")
	assert_eq(TimeWeather.day, day)
	assert_eq(hospital.last_evidence_lost, 1)
	assert_false(_player.health.is_wounded)
	assert_eq(_player.health.health, _player.health.max_health)
	hospital.leave(&"patrol")
	assert_true(_player.input_enabled)


# --- the game world -------------------------------------------------------------------------------------------------------

func test_director_scores_in_the_game_world() -> void:
	_spawn_world([&"m_0_1", &"m_0_2", &"m_0_3", &"m_0_4"])
	var director: CombatDirector = _director()
	if not assert_not_null(director, "loaded by the extension list"):
		return
	assert_not_null(director.hud)
	assert_true(get_tree().get_nodes_in_group(NoShootZone.GROUP).size() >= 1, "no shooting at the basketball court")
	var court: Vector3 = _world.get_location(&"loc_court").origin
	assert_not_null(NoShootZone.find_at(court + Vector3.UP), "the court itself")
	var bus: CombatBus = CombatBus.get_bus()
	var xp: int = RankSystem.xp
	bus.shot_prevented.emit(null)
	assert_eq(RankSystem.xp, xp + 100, "+100 on patrol")
	bus.life_saved.emit(null)
	assert_eq(RankSystem.xp, xp + 250, "+150")
	bus.shot_fired.emit(_player, true, Vector3.ZERO, Vector3.ONE, true)
	assert_eq(RankSystem.xp, xp + 250, "in danger nothing is taken")
	bus.shot_fired.emit(_player, false, Vector3.ZERO, Vector3.ONE, false)
	assert_eq(RankSystem.xp, xp + 250, "a rubber round is not a shot of that kind")
	bus.shot_fired.emit(_player, false, Vector3.ZERO, Vector3.ONE, true)
	bus.shot_fired.emit(_player, false, Vector3.ZERO, Vector3.ONE, true)
	assert_eq(RankSystem.xp, xp + 150, "-100 without danger, once for a burst")
	assert_eq(director.score_log.map(func(entry: Array) -> StringName: return entry[0] as StringName),
			[&"shot_prevented", &"life_saved", &"unjustified_shot"])


func test_locker_opens_with_e_after_the_first_mission() -> void:
	_spawn_world([&"m_0_1"])
	var director: CombatDirector = _director()
	var locker: Interactable = _world.station.get("weapons_locker") as Interactable
	assert_true(locker.enabled)
	assert_eq(locker.prompt_key, "COMBAT_PROMPT_LOCKER")
	locker.interaction_completed.emit(_player)
	assert_true(director.armory.is_open)
	director.armory.close()


func test_views_hide_the_everyday_hud() -> void:
	_spawn_world([&"m_0_1"])
	await _frames(3)
	var everyday: CanvasLayer = _world.hud as CanvasLayer
	assert_true(everyday.visible)
	_player.gear.set_view(PlayerGear.View.CAMERA)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(everyday.visible)
	_player.gear.set_view(PlayerGear.View.NONE)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(everyday.visible)


func test_partner_puts_an_ammo_box_down_once() -> void:
	_spawn_world([&"m_0_1", &"m_0_2", &"m_0_3", &"m_0_4"])
	var director: CombatDirector = _director()
	_player.loadout.auto_save = false
	_reach_rank(3)
	_player.loadout.equip(GearCatalog.PISTOL)
	_player.loadout.spare[GearCatalog.PISTOL] = []
	var partner: Partner = _world.spawn_partner(&"officer_5") as Partner
	partner.combat.armed_override = true
	partner.global_position = _player.global_position + Vector3(2.0, 0.0, 0.0)
	director._offer_ammo_box()
	assert_eq(_boxes(), 0, "not without a fight")
	CombatState.note_fight(_player.global_position)
	director._offer_ammo_box()
	director._offer_ammo_box()
	assert_eq(_boxes(), 1)
	for node: Node in _world.world_root.get_children():
		if node is AmmoBox:
			(node as AmmoBox).interaction_completed.emit(_player)
	assert_eq(_player.loadout.get_reserve(GearCatalog.PISTOL), 30)


func _boxes() -> int:
	return _world.world_root.get_children().filter(func(node: Node) -> bool: return node is AmmoBox).size()


func test_mission_loans_end_when_it_is_given_up() -> void:
	_spawn_world([&"m_0_1"])
	var director: CombatDirector = _director()
	MissionManager.active_mission_id = &"m_0_2"
	_player.loadout.grant_temporary(GearCatalog.OLD_BINOCULARS)
	_player.loadout.set_weapons_allowed(false)
	director._watch_abandoned_mission()
	assert_eq(_player.loadout.get_binoculars(), GearCatalog.OLD_BINOCULARS)
	MissionManager.active_mission_id = &""
	director._watch_abandoned_mission()
	assert_eq(_player.loadout.get_binoculars(), &"")
	assert_true(_player.loadout.weapons_allowed)


func test_traffic_stops_for_people_after_a_fight() -> void:
	_world = (load(GAME_WORLD_SCENE) as PackedScene).instantiate() as GameWorld
	_world.show_briefing = false
	_world.enable_autosave = false
	_world.capture_mouse = false
	_world.restore_saved_state = false
	_world.record_world_state = false
	add_child(_world)
	_player = _world.player
	var man: Suspect = _world.spawn_suspect({"archetype": &"thief", "position": _player.global_position + Vector3(5.0, 0.0, 0.0), "report_to_mission": false}) as Suspect
	await get_tree().create_timer(0.7).timeout
	var before: int = _world.life.crowd.get_road_positions().size() if _world.life.crowd != null else 0
	var obstacles: PackedVector3Array = _world.life.traffic.obstacle_provider.call()
	assert_true(obstacles.size() > before, "the crossing people and the man")
	assert_true(Array(obstacles).any(func(at: Vector3) -> bool: return at.distance_to(man.global_position) < 0.1))
