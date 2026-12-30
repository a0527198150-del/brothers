class_name CombatScenarios
extends Node
## Simulated fire-fights and long combat stories with the real physics, real AI and real keys (CombatBot):
##   godot --headless --fixed-fps 30 --path . -s res://tests/play/run_combat.gd -- [name] [--runs=3] [--log]
## Names: see SCENARIOS. Exit code 0 = everything as it should be.

const LIMIT_S: float = 180.0

var _runs: int = 1
var _log: bool = false
var _filter: String = ""
var _failures: Array[String] = []


signal finished(problems: int)


## Reads the arguments and plays every scenario that fits (run_combat.gd calls it).
func run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--runs="):
			_runs = maxi(1, arg.get_slice("=", 1).to_int())
		elif arg == "--log":
			_log = true
		else:
			_filter = arg
	for i: int in 3:
		await get_tree().process_frame
	var names: Array[String] = []
	for method: Dictionary in (get_script() as GDScript).get_script_method_list():
		var method_name: String = method["name"]
		if method_name.begins_with("play_") and (_filter.is_empty() or method_name.contains(_filter)):
			names.append(method_name)
	for method_name: String in names:
		for run: int in _runs:
			CombatState.reset()
			CombatGroup.reset_all()
			seed(run * 77 + 5)
			await call(method_name)
			for i: int in 3:
				await get_tree().physics_frame
	print("== combat play: %d scenario runs, %d problems ==" % [names.size() * _runs, _failures.size()])
	for failure: String in _failures:
		print("   PROBLEM: %s" % failure)
	finished.emit(_failures.size())


func _arena() -> CombatArena:
	var arena: CombatArena = CombatArena.new()
	arena.name = "Arena"
	add_child(arena)
	return arena


func _close(arena: CombatArena, title: String, seconds: float) -> void:
	print("%-22s %5.1f s  shots %s  player hit %d x, health %d  arrested %d of %d" % [title, seconds, str(arena.shots),
			arena.hits_on_player, int(arena.player.health.health), arena.count_arrested(), arena.enemies.size()])
	if _log:
		print("       enemy hits %d, blocked %s" % [arena.enemy_hits, str(arena.blocked)])
		for enemy: Suspect in arena.enemies:
			if is_instance_valid(enemy):
				print("       %s mode %s state %s health %d morale %d at %s" % [enemy.suspect_id, Suspect.Mode.keys()[enemy.mode],
						ArrestableComponent.State.keys()[enemy.arrestable.state], int(enemy.health.health), enemy.combat.get_morale(), str(enemy.global_position.round())])
		for partner: Partner in arena.partners:
			if is_instance_valid(partner):
				print("       %s order %s at %s shots %d blocked %d" % [partner.partner_id, partner.order, str(partner.global_position.round()), partner.combat.shots_fired, partner.shots_blocked])
		print("       player at %s mode %d" % [str(arena.player.global_position.round()), arena.player.mode])
	if _log or not _failures.is_empty():
		for line: String in arena.log_lines:
			print("      ", line)
	_check(arena.kid_line_shots.is_empty(), "%s: shots with a boy in the line: %s" % [title, str(arena.kid_line_shots)])
	if arena.bot != null:
		arena.bot.release_all()
	arena.queue_free()


func _check(condition: bool, text: String) -> void:
	if not condition:
		_failures.append(text)


func _fight(arena: CombatArena, limit: float = LIMIT_S) -> float:
	var start: float = arena.time_s
	var quiet_s: float = 0.0
	while arena.time_s - start < limit:
		await get_tree().physics_frame
		if arena.count_arrested() >= arena.enemies.size():
			break
		# Only men on the run are left: enough after a while.
		quiet_s = quiet_s + get_physics_process_delta_time() if arena.count_arrested() + _escaped(arena) >= arena.enemies.size() else 0.0
		if quiet_s > 45.0:
			break
	return arena.time_s - start


func _escaped(arena: CombatArena) -> int:
	var count: int = 0
	for enemy: Suspect in arena.enemies:
		# An arrested man may already sit in the patrol car.
		if is_instance_valid(enemy) and enemy.arrestable.is_arrested():
			continue
		if not is_instance_valid(enemy) or enemy.mode == Suspect.Mode.ESCAPED or enemy.mode == Suspect.Mode.IN_VEHICLE:
			count += 1
		elif enemy.mode == Suspect.Mode.FLEE_FOOT:
			count += 1
	return count


## The officer, Rafi and Meir against three men of the street with pistols.
func play_three_street_men() -> void:
	var arena: CombatArena = _arena()
	arena.arm_player()
	arena.add_partner(PartnerProfile.RAFI, Vector3(-5.0, 0.05, 7.0))
	arena.add_partner(PartnerProfile.MEIR, Vector3(5.0, 0.05, 7.5))
	arena.add_enemy({"archetype": &"gang_member", "position": Vector3(-3.0, 0.05, -10.0)})
	arena.add_enemy({"archetype": &"gang_member", "position": Vector3(3.0, 0.05, -11.0)})
	arena.add_enemy({"archetype": &"gang_member", "position": Vector3(0.0, 0.05, -17.0)})
	arena.add_bot()
	var seconds: float = await _fight(arena)
	_check(arena.is_over(), "three street men: the fight never ended")
	_check(seconds > 4.0, "three street men: over too fast (%.1f s)" % seconds)
	_close(arena, "three street men", seconds)


## Six: four soldiers, a professional with a rifle and a vest, and their boss.
func play_six_with_boss() -> void:
	var arena: CombatArena = _arena()
	arena.arm_player([GearCatalog.PISTOL, GearCatalog.VEST_3, GearCatalog.STUN] as Array[StringName])
	arena.add_partner(PartnerProfile.RAFI, Vector3(-5.0, 0.05, 7.0))
	arena.add_partner(PartnerProfile.MEIR, Vector3(5.0, 0.05, 7.5))
	arena.add_partner(&"officer_3", Vector3(-7.0, 0.05, 8.5))
	for i: int in 4:
		arena.add_enemy({"archetype": &"boss_guard", "position": Vector3(-6.0 + 4.0 * float(i), 0.05, -12.0 - 2.0 * float(i % 2))})
	arena.add_enemy({"archetype": &"professional", "position": Vector3(9.0, 0.05, -15.0)})
	arena.add_enemy({"archetype": &"boss", "position": Vector3(0.0, 0.05, -20.0)})
	arena.add_bot()
	var seconds: float = await _fight(arena, 240.0)
	_check(arena.is_over(), "six with boss: the fight never ended")
	_close(arena, "six with boss", seconds)


## Boys keep walking through the middle of the yard: nobody may fire while one of them is in a line.
func play_boys_walk_through() -> void:
	var arena: CombatArena = _arena()
	arena.arm_player()
	arena.add_partner(PartnerProfile.RAFI, Vector3(-5.0, 0.05, 7.0))
	arena.add_enemy({"archetype": &"boss_guard", "position": Vector3(-3.0, 0.05, -10.0)})
	arena.add_enemy({"archetype": &"boss_guard", "position": Vector3(3.0, 0.05, -11.0)})
	arena.add_enemy({"archetype": &"professional", "position": Vector3(0.5, 0.05, -17.0)})
	for i: int in 3:
		var kid: KidBrain = ActorFactory.spawn_gang_kid(arena, Vector3(-20.0 - 6.0 * float(i), 0.05, -1.0 + float(i)))
		kid.set_manual_step(true)
		arena.kids.append(kid)
	arena.add_bot()
	var start: float = arena.time_s
	while arena.time_s - start < 60.0 and not arena.is_over():
		await get_tree().physics_frame
		for i: int in arena.kids.size():
			var x: float = -22.0 + fmod((arena.time_s - start) * 1.7 + 15.0 * float(i), 44.0)
			arena.kids[i].global_position = Vector3(x, 0.05, -1.0 + float(i))
	_close(arena, "boys walk through", arena.time_s - start)


## A man is badly hurt: Rafi gives first aid by himself, the ambulance comes on its own clock, takes him, and he counts
## as arrested and saved.
func play_first_aid_and_ambulance() -> void:
	var arena: CombatArena = _arena()
	var rafi: Partner = arena.add_partner(PartnerProfile.RAFI, Vector3(-1.5, 0.05, 8.0))
	var man: Suspect = arena.add_enemy({"archetype": &"gang_member", "hostile": false, "may_shoot": false, "armed": false, "position": Vector3(-6.0, 0.05, -4.0)})
	var saved: Array[Node3D] = []
	var on_saved: Callable = func(who: Node3D) -> void: saved.append(who)
	CombatBus.get_bus().life_saved.connect(on_saved)
	await _wait(0.5)
	man.take_hit(500.0)
	var injury: SevereInjury = man.make_severe()
	_check(not man.arrestable.can_be_cuffed(), "first aid: he can be cuffed before he was helped")
	var start: float = arena.time_s
	while arena.time_s - start < 130.0 and man.mode != Suspect.Mode.IN_VEHICLE:
		await get_tree().physics_frame
	CombatBus.get_bus().life_saved.disconnect(on_saved)
	_check(injury.is_stable, "first aid: Rafi did not help")
	_check(saved.size() == 1 and saved[0] == man, "first aid: not saved")
	_check(man.arrestable.is_arrested(), "first aid: not arrested in the hospital")
	_check(rafi.order == Partner.ORDER_FOLLOW, "first aid: Rafi does not follow again")
	var took: float = arena.time_s - start
	_check(took > 40.0 and took < 110.0, "first aid: it took %.0f s" % took)
	await _wait(20.0)
	_check(not is_instance_valid(arena.ambulances[0]) or arena.ambulances[0].state >= Ambulance.State.DRIVING_OUT, "first aid: the ambulance never left")
	_close(arena, "first aid + ambulance", took)


## The officer is hit down: his partner comes, he stands up with the health of the difficulty.
func play_player_is_helped_up() -> void:
	var arena: CombatArena = _arena()
	arena.add_partner(PartnerProfile.MEIR, Vector3(9.0, 0.05, 10.0))
	await _wait(0.5)
	arena.player.take_shot(400.0, null)
	_check(arena.player.health.is_wounded and arena.player.gear.injury.is_down(), "helped up: he is not down")
	var start: float = arena.time_s
	while arena.time_s - start < 40.0 and arena.player.health.is_wounded:
		await get_tree().physics_frame
	_check(is_equal_approx(arena.player.health.health, DifficultyRules.rescue_health()), "helped up: health %d" % int(arena.player.health.health))
	_close(arena, "player helped up", arena.time_s - start)


## Two guards in the dark: from behind, crouched, F held. No shot, no alarm, both in cuffs.
func play_silent_takedowns() -> void:
	var arena: CombatArena = _arena()
	var hour: float = TimeWeather.hour
	TimeWeather.set_hour(1.0)
	var alarms: Array[Node3D] = []
	var on_alarm: Callable = func(who: Node3D) -> void: alarms.append(who)
	CombatBus.get_bus().guard_alarmed.connect(on_alarm)
	arena.player.loadout.grant_temporary(GearCatalog.HANDCUFFS)
	for at: Vector3 in [Vector3(-2.0, 0.05, -3.0), Vector3(6.0, 0.05, -5.0)]:
		arena.add_enemy({"archetype": &"boss_guard", "guard": true, "hostile": false, "yaw": 0.0, "position": at})
	var bot: CombatBot = arena.add_bot()
	bot.enabled = false
	arena.player.global_position = Vector3(-4.0, 0.05, 3.0)
	await _wait(0.4)
	bot.tap(&"crouch")
	await _wait(0.2)
	var start: float = arena.time_s
	for guard: Suspect in arena.enemies:
		while arena.time_s - start < 70.0 and not guard.arrestable.is_arrested():
			await get_tree().physics_frame
			var to_him: Vector3 = guard.global_position - arena.player.global_position
			# From behind: first to the point at his back.
			var behind: Vector3 = guard.global_position - guard.get_facing() * 1.1 - arena.player.global_position
			var way: Vector3 = to_him if behind.length() < 0.5 or to_him.length() < 1.3 else behind
			arena.player.set_view(atan2(-way.x, -way.z), -0.1)
			var close: bool = Vector2(to_him.x, to_him.z).length() < 1.25
			bot.press(&"move_forward", not close)
			bot.press(&"takedown_cuff", close)
		bot.press(&"takedown_cuff", false)
		await _wait(0.3)
	CombatBus.get_bus().guard_alarmed.disconnect(on_alarm)
	TimeWeather.set_hour(hour)
	_check(arena.count_arrested() == 2, "silent: %d of 2 arrested" % arena.count_arrested())
	_check(alarms.is_empty(), "silent: somebody raised the alarm")
	_check(arena.shots.is_empty(), "silent: shots were fired")
	_close(arena, "silent takedowns", arena.time_s - start)


## Without one lethal round: a stun grenade among three armed men (chosen in the gear wheel, thrown with the real
## button), then the taser and the cuffs.
func play_stun_grenade_and_taser() -> void:
	var arena: CombatArena = _arena()
	arena.arm_player([GearCatalog.STUN, GearCatalog.TASER, GearCatalog.VEST_3, GearCatalog.HANDCUFFS] as Array[StringName])
	arena.add_partner(PartnerProfile.RAFI, Vector3(-5.0, 0.05, 7.0)).combat.armed_override = false
	arena.player.loadout.equip(GearCatalog.HANDS)
	for i: int in 3:
		arena.add_enemy({"archetype": &"gang_member", "position": Vector3(-1.5 + 1.5 * float(i), 0.05, -9.5), "hostile_range_m": 26.0, "morale": 85})
	var wheel: GearWheel = GearWheel.new()
	arena.add_child(wheel)
	wheel.setup(arena.player)
	var bot: CombatBot = arena.add_bot()
	bot.enabled = false
	await _wait(0.3)
	bot.press(&"gear_wheel", true)
	await _wait(0.4)
	_check(wheel.is_open, "grenade: the wheel did not open")
	wheel.point_at(GearCatalog.STUN)
	bot.press(&"gear_wheel", false)
	await _wait(0.4)
	_check(arena.player.loadout.current == GearCatalog.STUN, "grenade: not in the hand")
	bot.look_at_point(Vector3(0.0, 0.0, -8.6))
	bot.press(&"fire", true)
	await _wait(0.5)
	bot.look_at_point(Vector3(0.0, 0.0, -8.6))
	await _wait(0.1)
	bot.press(&"fire", false)
	await _wait(2.4)
	var dazed: int = 0
	for enemy: Suspect in arena.enemies:
		dazed += 1 if enemy.combat.is_stunned() or PlayerGear.has_given_up(enemy) or enemy.mode == Suspect.Mode.FLEE_FOOT else 0
	_check(dazed >= 2, "grenade: only %d of 3 were dazed" % dazed)
	arena.player.loadout.equip(GearCatalog.TASER)
	bot.taser_only = true
	bot.uses_cover = false
	bot.enabled = true
	var seconds: float = await _fight(arena, 120.0)
	_check(int(arena.shots.get("player", 0)) == 0, "grenade: he fired a real round")
	_check(arena.count_arrested() >= 1, "grenade: nobody arrested")
	for enemy: Suspect in arena.enemies:
		_check(is_instance_valid(enemy) and enemy.health.health >= enemy.health.max_health, "grenade: %s is hurt" % enemy.suspect_id)
	_close(arena, "stun grenade + taser", seconds)


func _street(with_life: bool) -> CombatStreet:
	var street: CombatStreet = CombatStreet.new()
	street.name = "Street"
	street.with_life = with_life
	add_child(street)
	return street


## In the real game world: three armed men at a crossing, the officer with two armed partners, the HUD, the director,
## the traffic and the passers-by, who run.
func play_world_street_fight() -> void:
	var arena: CombatStreet = _street(true)
	await _wait(1.0)
	arena.arm_player([GearCatalog.PISTOL, GearCatalog.VEST_2, GearCatalog.HANDCUFFS] as Array[StringName])
	arena.add_partner(PartnerProfile.RAFI, CombatStreet.SPOT + Vector3(-2.5, 0.0, 1.5))
	arena.add_partner(PartnerProfile.MEIR, CombatStreet.SPOT + Vector3(2.5, 0.0, 1.5))
	for i: int in 3:
		arena.add_enemy({"archetype": &"boss_guard", "position": CombatStreet.SPOT + Vector3(-5.0 + 5.0 * float(i), 0.0, -25.0 - 2.0 * float(i % 2))})
	var bot: CombatBot = arena.add_bot()
	bot.uses_cover = false
	var seconds: float = await _fight(arena, 200.0)
	_check(arena.is_over(), "street fight: it never ended")
	_check(arena.count_arrested() + _escaped(arena) == 3, "street fight: %d arrested, %d away" % [arena.count_arrested(), _escaped(arena)])
	_close(arena, "street fight (world)", seconds)


## In the real game world, alone and shot down: the ambulance, Dr. Levi, the fee, four hours later at the station door.
func play_world_alone_to_hospital() -> void:
	var arena: CombatStreet = _street(false)
	await _wait(0.6)
	EconomySystem.add_income(EconomySystem.WALLET_PERSONAL, 500, &"test")
	var money: int = EconomySystem.personal_funds
	var hour: float = TimeWeather.hour
	# Alone: Rafi, who walks with him from the first day, and Meir wait far away.
	var people: WorldPeople = arena.world.people
	for partner: Partner in [people.rafi, people.meir]:
		partner.global_position = arena.player.global_position + Vector3(400.0, 0.0, 0.0)
		partner.give_order(Partner.ORDER_HOLD, partner.global_position)
	arena.player.take_shot(500.0, null)
	var hospital: HospitalFlow = arena.get_director().hospital
	var start: float = arena.time_s
	while arena.time_s - start < 30.0 and hospital.step != HospitalFlow.Step.HOSPITAL:
		await get_tree().physics_frame
	_check(hospital.step == HospitalFlow.Step.HOSPITAL, "hospital: nobody came")
	_check(EconomySystem.personal_funds == money - 300, "hospital: the fee was %d" % (money - EconomySystem.personal_funds))
	await _wait(4.0)
	hospital._patrol.pressed.emit()
	await _wait(2.0)
	_check(not arena.player.health.is_wounded and arena.player.input_enabled, "hospital: he does not stand again")
	_check(absf(fposmod(TimeWeather.hour - hour, 24.0) - 4.0) < 0.4, "hospital: %.1f hours passed" % fposmod(TimeWeather.hour - hour, 24.0))
	var door: Vector3 = arena.world.get_location(&"loc_station_door").origin
	_check(arena.player.global_position.distance_to(door) < 3.0, "hospital: he is not at the station door")
	_close(arena, "alone to the hospital", arena.time_s - start)


## In the real game world: a badly hurt man, the officer gives first aid with the real key (E held four seconds), the
## ambulance drives through the streets.
func play_world_first_aid_by_hand() -> void:
	var arena: CombatStreet = _street(false)
	await _wait(0.6)
	var man: Suspect = arena.add_enemy({"archetype": &"gang_member", "hostile": false, "armed": false, "may_shoot": false,
			"position": CombatStreet.SPOT + Vector3(0.0, 0.0, -1.2)})
	await _wait(0.4)
	man.take_hit(500.0)
	var injury: SevereInjury = man.make_severe()
	await _wait(0.4)
	var bot: CombatBot = arena.add_bot()
	bot.enabled = false
	arena.player.set_facing_yaw(0.0)
	bot.press(&"interact", true)
	await _wait(4.6)
	bot.press(&"interact", false)
	_check(injury.is_stable, "by hand: four seconds of E did not help")
	var start: float = arena.time_s
	while arena.time_s - start < 120.0 and man.mode != Suspect.Mode.IN_VEHICLE:
		await get_tree().physics_frame
	_check(man.arrestable.is_arrested(), "by hand: not arrested in the hospital")
	_check(arena.get_director().score_log.any(func(entry: Array) -> bool: return entry[0] == &"life_saved"), "by hand: the saved life was not counted")
	_close(arena, "first aid by hand", arena.time_s - start)


func _wait(seconds: float) -> void:
	var left: float = seconds
	while left > 0.0:
		await get_tree().physics_frame
		left -= get_physics_process_delta_time()
