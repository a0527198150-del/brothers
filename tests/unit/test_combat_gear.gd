extends TestCase
## The officer's gear in a small yard with the real PlayerController and the real keys: firing, blocked trigger,
## reloading, taser, spray, baton, rubber rounds, grenades, shield, silent takedown, photos, traces, torch, marks.

const DT: float = 1.0 / 60.0

var _world: Node3D
var _player: PlayerController
var _bus_log: Array[Array] = []
var _links: Array[Array] = []


func before_each() -> void:
	RankSystem.reset_state()
	EconomySystem.reset_state()
	MissionManager.reset_progress()
	GameState.flags.erase(PlayerLoadout.FLAG)
	GameState.difficulty = DifficultyRules.NORMAL
	CombatState.reset()
	CombatGroup.reset_all()
	EvidenceLog.clear()
	_bus_log.clear()
	_world = Node3D.new()
	add_child(_world)
	AIPlayground.make_ground(_world, 120.0)
	_player = AIPlayground.make_player(_world, Vector3.ZERO, false)
	_player.input_enabled = true
	_player.loadout.auto_save = false
	_player.rng.seed = 5
	_player.gear.rng.seed = 7
	var bus: CombatBus = CombatBus.get_bus()
	_listen(bus.shot_fired, func(_s: Node3D, danger: bool, _a: Vector3, _b: Vector3, lethal: bool) -> void: _bus_log.append([&"shot", danger, lethal]))
	_listen(bus.trigger_blocked, func(reason: StringName) -> void: _bus_log.append([&"blocked", reason]))
	_listen(bus.shot_prevented, func(_s: Node3D) -> void: _bus_log.append([&"prevented"]))
	_listen(bus.photo_taken, func(ids: Array[StringName], quality: int) -> void: _bus_log.append([&"photo", ids, quality]))


func after_each() -> void:
	for action: StringName in [&"aim", &"fire", &"reload", &"takedown_cuff", &"move_forward", &"sprint", &"crouch"]:
		Input.action_release(action)
	for link: Array in _links:
		(link[0] as Signal).disconnect(link[1] as Callable)
	_links.clear()
	remove_child(_world)
	_world.queue_free()
	_world = null
	_player = null
	CombatState.reset()
	EvidenceLog.clear()
	GameState.flags.erase(PlayerLoadout.FLAG)


func _listen(from: Signal, to: Callable) -> void:
	from.connect(to)
	_links.append([from, to])


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().physics_frame


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)
	await _frames(1)


func _gear_time(seconds: float) -> void:
	for i: int in ceili(seconds / DT):
		_player.gear.tick(DT)


func _hold_item(id: StringName) -> void:
	_player.loadout.grant_temporary(id)
	_player.loadout.equip(id)


func _man(at: Vector3, config: Dictionary = {}) -> Suspect:
	var full: Dictionary = {"archetype": &"gang_member", "position": at, "look_seed": 4, "report_to_mission": false, "may_flee": false}
	full.merge(config, true)
	var suspect: Suspect = ActorFactory.spawn_suspect(full, _world)
	suspect.set_manual_step(true)
	return suspect


func _look_at(point: Vector3) -> void:
	for i: int in 5:
		var to_point: Vector3 = point - _player.camera.global_position
		_player.set_view(atan2(-to_point.x, -to_point.z), atan2(to_point.y, Vector2(to_point.x, to_point.z).length()))
		await _frames(1)


func _count(kind: StringName) -> int:
	return _bus_log.filter(func(entry: Array) -> bool: return entry[0] == kind).size()


# --- shooting --------------------------------------------------------------------------------------------------------

func test_aim_and_fire_with_the_real_keys() -> void:
	_hold_item(GearCatalog.PISTOL)
	var man: Suspect = _man(Vector3(0.0, 0.0, -9.0), {"armed": true, "may_shoot": true})
	man.combat.begin(_player)
	man.combat.drawn = true
	Input.action_press(&"aim")
	await _look_at(man.global_position + Vector3.UP * 1.1)
	assert_true(_player.gear.aiming, "right button aims")
	assert_eq(_player.gear.aim_target, man, "he is under the crosshair")
	assert_eq(_player.gear.block_reason, &"")
	var before: int = _player.loadout.get_loaded(GearCatalog.PISTOL)
	await _tap(&"fire")
	assert_eq(_player.loadout.get_loaded(GearCatalog.PISTOL), before - 1, "one round")
	assert_eq(_count(&"shot"), 1)
	assert_true(man.health.health < man.health.max_health, "it hit him")
	assert_eq(_bus_log[0], [&"shot", true, true], "justified: he is armed")


func test_shot_without_danger_is_told() -> void:
	_hold_item(GearCatalog.PISTOL)
	await _frames(2)
	assert_true(_player.gear.fire_round())
	assert_eq(_bus_log[0], [&"shot", false, true])


func test_child_blocks_every_trigger() -> void:
	var kid: KidBrain = ActorFactory.spawn_gang_kid(_world, Vector3(0.1, 0.0, -6.0), -1, Vector3(30.0, 0.0, -6.0))
	kid.set_manual_step(true)
	var man: Suspect = _man(Vector3(0.0, 0.0, -10.0), {"armed": true, "may_shoot": true})
	await _look_at(man.global_position + Vector3.UP * 1.2)
	for id: StringName in [GearCatalog.PISTOL, GearCatalog.SHOTGUN, GearCatalog.RUBBER_RIFLE, GearCatalog.RIFLE, GearCatalog.TASER]:
		_hold_item(id)
		var before: int = _player.loadout.get_loaded(id)
		_gear_time(1.2)
		_player.gear.press_fire()
		assert_eq(_player.loadout.get_loaded(id), before, "%s does not fire with a boy in the line" % id)
	assert_eq(_count(&"shot"), 0)
	assert_true(_count(&"blocked") >= 4)
	assert_eq(_bus_log[0][1], LineOfFire.KID)
	kid.global_position.x = 12.0
	await _frames(2)
	_hold_item(GearCatalog.PISTOL)
	_gear_time(1.2)
	assert_true(_player.gear.fire_round(), "free again when he is gone")


func test_partner_civilian_and_zone_block_the_trigger() -> void:
	_hold_item(GearCatalog.PISTOL)
	await _look_at(Vector3(0.0, 1.3, -20.0))
	var rafi: Partner = ActorFactory.spawn_partner(PartnerProfile.RAFI, _world, Vector3(0.1, 0.0, -5.0))
	rafi.set_manual_step(true)
	await _frames(1)
	assert_false(_player.gear.fire_round())
	assert_eq(_bus_log[0][1], LineOfFire.OFFICER)
	rafi.global_position = Vector3(20.0, 0.0, 0.0)
	var passer: Node3D = Node3D.new()
	passer.add_to_group(LineOfFire.CIVILIANS_GROUP)
	_world.add_child(passer)
	passer.global_position = Vector3(0.0, 0.0, -8.0)
	assert_false(_player.gear.fire_round())
	assert_eq(_bus_log[1][1], LineOfFire.CIVILIAN)
	passer.queue_free()
	NoShootZone.make(_world, Vector3(0.0, 0.0, -14.0), Vector3(10.0, 6.0, 10.0))
	await _frames(1)
	assert_false(_player.gear.fire_round())
	assert_eq(_bus_log[2][1], LineOfFire.ZONE)
	assert_eq(_count(&"shot"), 0)


func test_man_who_gave_up_cannot_be_shot() -> void:
	_hold_item(GearCatalog.PISTOL)
	var man: Suspect = _man(Vector3(0.0, 0.0, -7.0))
	man.arrestable.force_state(ArrestableComponent.State.SURRENDERED)
	await _look_at(man.global_position + Vector3.UP * 1.1)
	assert_false(_player.gear.fire_round())
	assert_eq(_bus_log[0][1], LineOfFire.SURRENDERED)
	assert_eq(man.health.health, man.health.max_health)


func test_reload_calm_and_in_a_hurry() -> void:
	_hold_item(GearCatalog.PISTOL)
	var item: GearItemData = GearCatalog.get_item(GearCatalog.PISTOL)
	_player.loadout.consume_round(GearCatalog.PISTOL, 5)
	await _tap(&"reload")
	assert_eq(_player.gear.state, PlayerGear.State.RELOADING)
	assert_false(_player.gear.press_fire(), "hands are busy")
	_gear_time(item.reload_tactical_s + 0.2)
	assert_eq(_player.gear.state, PlayerGear.State.READY)
	assert_eq(_player.loadout.get_loaded(GearCatalog.PISTOL), item.magazine_size)
	assert_eq(_player.loadout.get_spares(GearCatalog.PISTOL).min(), item.magazine_size - 5, "the half-full one is back in the pouch")
	assert_true(item.reload_fast_s < item.reload_tactical_s, "a double tap is quicker")


func test_empty_pistol_clicks_and_reloads_by_itself() -> void:
	_hold_item(GearCatalog.PISTOL)
	_player.loadout.consume_round(GearCatalog.PISTOL, 15)
	assert_false(_player.gear.press_fire())
	assert_eq(_player.gear.state, PlayerGear.State.RELOADING)
	assert_eq(_count(&"shot"), 0)


func test_shotgun_loads_shells_one_by_one_and_can_stop() -> void:
	_hold_item(GearCatalog.SHOTGUN)
	var item: GearItemData = GearCatalog.get_item(GearCatalog.SHOTGUN)
	_player.loadout.consume_round(GearCatalog.SHOTGUN, 4)
	assert_true(_player.gear.start_reload())
	_gear_time(item.reload_round_s * 2.0 + 0.1)
	var now: int = _player.loadout.get_loaded(GearCatalog.SHOTGUN)
	assert_true(now >= 3 and now < 6, "some shells are in: %d" % now)
	await _look_at(Vector3(0.0, 1.3, -20.0))
	assert_true(_player.gear.press_fire(), "firing stops the loading")


func test_holding_breath_steadies_and_runs_out() -> void:
	_hold_item(GearCatalog.PISTOL)
	Input.action_press(&"aim")
	await _frames(12)
	var normal: float = _player.gear.get_sway_deg()
	Input.action_press(&"sprint")
	await _frames(12)
	assert_true(_player.gear.holding_breath)
	assert_true(_player.gear.get_sway_deg() < normal * 0.6, "steady")
	_gear_time(4.2)
	assert_false(_player.gear.holding_breath, "after four seconds he has to breathe")
	assert_true(_player.gear.get_sway_deg() > normal, "and shakes more than before")
	await _frames(3)
	assert_false(_player.gear.holding_breath, "holding the key does not help")


func test_aim_help_only_for_the_pad() -> void:
	_hold_item(GearCatalog.PISTOL)
	var man: Suspect = _man(Vector3(0.6, 0.0, -10.0), {"armed": true, "may_shoot": true})
	Input.action_press(&"aim")
	await _look_at(man.global_position + Vector3(0.45, 1.05, 0.0))
	var device: String = GameState.last_input_device
	GameState.last_input_device = Constants.INPUT_DEVICE_KEYBOARD
	assert_eq(_player.gear.get_assist_turn(DT), Vector2.ZERO, "never with the mouse")
	GameState.last_input_device = Constants.INPUT_DEVICE_PAD
	assert_true(_player.gear.get_assist_turn(DT).x > 0.0, "turns to the left, toward him")
	GameState.last_input_device = device


# --- without a wound ------------------------------------------------------------------------------------------------

func test_taser_puts_a_man_down_without_a_wound() -> void:
	_hold_item(GearCatalog.TASER)
	var man: Suspect = _man(Vector3(0.0, 0.0, -5.0), {"armed": true, "may_shoot": true})
	await _look_at(man.global_position + Vector3.UP * 1.1)
	man.combat.begin(_player)
	man.combat.drawn = true
	assert_true(man.is_armed_threat())
	assert_true(_player.gear.press_fire())
	assert_eq(man.health.health, man.health.max_health, "no wound")
	assert_eq(man.arrestable.state, ArrestableComponent.State.DOWN)
	assert_false(man.is_armed_threat())
	assert_false(man.combat.holds_weapon, "it fell out of his hand")
	assert_eq(_player.loadout.get_loaded(GearCatalog.TASER), 0)


func test_taser_is_too_short_for_ten_metres() -> void:
	_hold_item(GearCatalog.TASER)
	var man: Suspect = _man(Vector3(0.0, 0.0, -10.0))
	await _look_at(man.global_position + Vector3.UP * 1.1)
	_player.gear.press_fire()
	assert_true(man.arrestable.state != ArrestableComponent.State.DOWN)


func test_pepper_spray_blinds_up_close() -> void:
	_hold_item(GearCatalog.SPRAY)
	var man: Suspect = _man(Vector3(0.0, 0.0, -2.2), {"armed": true, "may_shoot": true})
	await _look_at(man.global_position + Vector3.UP * 1.5)
	var before: int = _player.loadout.get_uses(GearCatalog.SPRAY)
	assert_true(_player.gear.press_fire())
	assert_eq(_player.loadout.get_uses(GearCatalog.SPRAY), before - 1)
	assert_true(man.combat.covers_eyes, "hands on the eyes")
	assert_eq(man.health.health, man.health.max_health)
	assert_false(man.combat.can_shoot())


func test_three_baton_hits_stop_him() -> void:
	_hold_item(GearCatalog.BATON)
	var man: Suspect = _man(Vector3(0.0, 0.0, -1.3))
	_player.set_facing_yaw(0.0)
	await _look_at(man.global_position + Vector3.UP * 1.2)
	for i: int in PlayerGear.BATON_HITS_TO_STOP:
		assert_true(man.arrestable.state != ArrestableComponent.State.DOWN, "still up before hit %d" % (i + 1))
		assert_true(_player.gear.press_fire(), "swing %d" % (i + 1))
		_gear_time(0.8)
	assert_eq(man.arrestable.state, ArrestableComponent.State.DOWN)
	assert_eq(man.health.health, man.health.max_health)


func test_rubber_round_does_not_wound() -> void:
	_hold_item(GearCatalog.RUBBER_RIFLE)
	var man: Suspect = _man(Vector3(0.0, 0.0, -10.0), {"armed": true, "may_shoot": true})
	await _look_at(man.global_position + Vector3.UP * 1.1)
	assert_true(_player.gear.press_fire())
	assert_eq(man.health.health, man.health.max_health)
	assert_eq(man.arrestable.state, ArrestableComponent.State.DOWN)
	assert_false(bool(_bus_log[0][2]), "not a lethal shot")


func test_grenade_flies_in_an_arc_and_works() -> void:
	_hold_item(GearCatalog.STUN)
	var man: Suspect = _man(Vector3(0.0, 0.0, -14.0), {"armed": true, "may_shoot": true})
	await _look_at(man.global_position + Vector3(0.6, 0.0, 0.5))
	var before: int = _player.loadout.get_uses(GearCatalog.STUN)
	assert_true(_player.gear.press_fire(), "holding the button shows the arc")
	_gear_time(0.4)
	assert_eq(_player.gear.state, PlayerGear.State.THROW_AIM)
	assert_true(_player.gear.throw_arc.size() > 5)
	_player.gear.release_fire()
	_gear_time(0.5)
	assert_eq(_player.loadout.get_uses(GearCatalog.STUN), before - 1)
	await get_tree().create_timer(1.6).timeout
	for i: int in 90:
		if man.combat.is_stunned():
			break
		await _frames(1)
	assert_true(man.combat.is_stunned() or man.arrestable.state == ArrestableComponent.State.SURRENDERED, "he is dazed")
	assert_eq(man.health.health, man.health.max_health, "nobody is hurt")


func test_shield_stops_rounds_from_the_front() -> void:
	_player.loadout.grant_temporary(GearCatalog.SHIELD)
	_player.loadout.equip(GearCatalog.SHIELD)
	assert_true(_player.gear.set_shield(true))
	_player.set_facing_yaw(0.0)
	await _frames(2)
	_player.take_shot(20.0, _man(Vector3(0.0, 0.0, -10.0)))
	assert_eq(_player.health.health, _player.health.max_health, "stopped")
	_player.take_shot(20.0, _man(Vector3(0.0, 0.0, 10.0)))
	assert_true(_player.health.health < _player.health.max_health, "from behind it does not help")


func test_silent_takedown_from_behind() -> void:
	var guard: Suspect = _man(Vector3(0.0, 0.0, -1.1), {"guard": true, "armed": true, "may_shoot": true, "yaw": 0.0})
	Input.action_press(&"crouch")
	await _frames(3)
	Input.action_release(&"crouch")
	_player.set_facing_yaw(0.0)
	await _frames(3)
	assert_true(guard.is_unaware())
	Input.action_press(&"takedown_cuff")
	for i: int in 200:
		await _frames(1)
		if guard.arrestable.is_arrested() or guard.arrestable.state == ArrestableComponent.State.DOWN:
			break
	Input.action_release(&"takedown_cuff")
	assert_true(guard.arrestable.is_arrested() or guard.arrestable.state == ArrestableComponent.State.DOWN, "held F: down without a sound")
	assert_eq(guard.health.health, guard.health.max_health)
	assert_eq(_count(&"shot"), 0)


# --- damage ----------------------------------------------------------------------------------------------------------

func test_vest_takes_part_of_a_hit_and_wears_out() -> void:
	_player.loadout.grant_temporary(GearCatalog.VEST_2)
	var before: float = _player.loadout.vest_condition
	_player.take_shot(20.0, _man(Vector3(0.0, 0.0, -10.0)))
	var lost: float = _player.health.max_health - _player.health.health
	assert_true(lost > 5.0 and lost < 20.0, "less than the full 20: %.1f" % lost)
	assert_true(_player.loadout.vest_condition < before)


func test_down_calls_for_help_and_waits_for_the_difficulty_time() -> void:
	for level: int in 3:
		GameState.difficulty = level
		_player.take_shot(500.0, null)
		assert_true(_player.gear.injury.is_down())
		assert_near(_player.gear.injury.down_total_s, DifficultyRules.rescue_time_s() if _player.gear.injury.find_helper() != null else PlayerInjury.LONE_WAIT_S, 0.6)
		_player.revive()
		assert_near(_player.health.health, DifficultyRules.rescue_health(), 1.0, "health after help on level %d" % level)
		_player.health.heal(100.0)


func test_armed_man_who_gives_up_without_a_shot() -> void:
	var man: Suspect = _man(Vector3(0.0, 0.0, -8.0), {"armed": true, "may_shoot": true})
	man.combat.begin(_player)
	man.combat.drawn = true
	man.combat.give_up()
	assert_eq(_count(&"prevented"), 1, "a shooting was prevented")
	assert_false(man.combat.holds_weapon, "his weapon is on the ground")
	var other: Suspect = _man(Vector3(3.0, 0.0, -8.0), {"armed": true, "may_shoot": true})
	CombatState.note_shot(Vector3.ZERO)
	other.combat.begin(_player)
	other.combat.give_up()
	assert_eq(_count(&"prevented"), 1, "not after a shot was fired")


func test_alone_and_down_ends_in_the_hospital() -> void:
	var asked: Array[bool] = []
	_player.gear.injury.hospital_needed.connect(func() -> void: asked.append(true))
	_player.take_shot(500.0, null)
	for i: int in ceili((PlayerInjury.LONE_WAIT_S + 0.5) / 0.1):
		_player.gear.injury.tick(0.1)
	assert_eq(asked.size(), 1)


# --- tools ------------------------------------------------------------------------------------------------------------

func test_camera_photo_of_a_suspect_and_a_target() -> void:
	var man: Suspect = _man(Vector3(0.0, 0.0, -5.0), {"id": &"man_in_photo"})
	PhotoTarget.place(_world, &"photo_crate", Vector3(0.9, 0.6, -4.5), 0.8)
	await _tap(&"evidence_camera")
	assert_eq(_player.gear.view_mode, PlayerGear.View.CAMERA, "Z opens the viewfinder")
	await _look_at(man.global_position + Vector3.UP * 0.95)
	await _frames(20)
	await _tap(&"fire")
	assert_eq(_count(&"photo"), 1)
	var ids: Array[StringName] = _bus_log[0][1] as Array[StringName]
	assert_true(ids.has(&"man_in_photo"), "he is in the picture: %s" % str(ids))
	assert_true(ids.has(&"photo_crate"))
	assert_true(int(_bus_log[0][2]) >= 60, "a good one: %s" % str(_bus_log[0][2]))
	assert_eq(EvidenceLog.count_kind(&"photo"), 1)
	assert_eq(_count(&"shot"), 0, "the button takes pictures, it does not fire")
	await _tap(&"evidence_camera")
	assert_eq(_player.gear.view_mode, PlayerGear.View.NONE)


func test_binoculars_wait_for_rank_and_zoom() -> void:
	await _tap(&"binoculars")
	assert_eq(_player.gear.view_mode, PlayerGear.View.NONE, "not yet: rank 6")
	_player.loadout.grant_temporary(GearCatalog.OLD_BINOCULARS)
	await _tap(&"binoculars")
	assert_eq(_player.gear.view_mode, PlayerGear.View.BINOCULARS, "Rafi's old ones in 0.2")
	await _frames(20)
	assert_true(_player.camera.fov < 30.0, "zoomed: %.0f" % _player.camera.fov)
	await _tap(&"binoculars")
	await _frames(30)
	assert_true(_player.camera.fov > 55.0)


func test_forensic_mode_shows_and_collects() -> void:
	_player.loadout.grant_temporary(GearCatalog.FORENSIC_BASIC)
	var hidden: EvidenceTrace = EvidenceTrace.place(_world, &"uv", EvidenceTrace.FINGERPRINT, Vector3(0.4, 1.0, -0.9), Vector3.BACK, true)
	var print_trace: EvidenceTrace = EvidenceTrace.place(_world, &"safe_print", EvidenceTrace.FINGERPRINT, Vector3(0.0, 1.0, -1.0), Vector3.BACK)
	assert_false(print_trace.enabled, "cannot be collected without looking")
	await _tap(&"forensic")
	assert_true(_player.gear.forensic_on, "X")
	assert_true(print_trace.enabled)
	assert_false(hidden.enabled, "only the UV lamp of the advanced kit shows it")
	assert_eq(print_trace.hold_seconds, 3.0)
	var uses: int = _player.loadout.get_uses(GearCatalog.FORENSIC_BASIC)
	print_trace.interaction_completed.emit(_player)
	assert_true(EvidenceLog.has(&"safe_print"))
	assert_eq(_player.loadout.get_uses(GearCatalog.FORENSIC_BASIC), uses - 1)
	_player.loadout.grant_temporary(GearCatalog.FORENSIC_ADVANCED)
	_player.gear.set_forensic(true)
	assert_true(hidden.enabled)


func test_traces_lie_on_the_floor() -> void:
	await _frames(2)
	var trace: EvidenceTrace = EvidenceTrace.place(_world, &"step", EvidenceTrace.FOOTPRINT, Vector3(1.0, 0.4, -1.0))
	assert_near(trace.global_position.y, 0.0, 0.03)


func test_torch_and_marks() -> void:
	RankSystem.rank = 2
	_player.loadout.refresh()
	await _tap(&"flashlight")
	assert_true(_player.gear.torch_on, "L")
	await _tap(&"flashlight")
	assert_false(_player.gear.torch_on)
	var man: Suspect = _man(Vector3(0.0, 0.0, -9.0), {"id": &"marked_man"})
	await _look_at(man.global_position + Vector3.UP * 1.1)
	var marks: Array[Array] = []
	_player.gear.marked.connect(func(kind: StringName, id: StringName) -> void: marks.append([kind, id]))
	await _tap(&"mark")
	await _frames(3)
	assert_eq(marks.size(), 1, "T marks what is under the crosshair")
	if not marks.is_empty():
		assert_eq(marks[0][1], &"marked_man")


func test_spike_strip_needs_the_hold() -> void:
	_player.loadout.grant_temporary(GearCatalog.SPIKES)
	_player.loadout.equip(GearCatalog.SPIKES)
	await _frames(2)
	assert_true(_player.gear.press_fire())
	assert_eq(_player.gear.state, PlayerGear.State.PLACING)
	_gear_time(0.5)
	_player.gear.release_fire()
	assert_eq(get_tree().get_nodes_in_group(SpikeStrip.GROUP).size(), 0, "let go too early")
	assert_true(_player.gear.press_fire())
	_gear_time(2.3)
	assert_eq(get_tree().get_nodes_in_group(SpikeStrip.GROUP).size(), 1)
	assert_eq(_player.loadout.get_uses(GearCatalog.SPIKES), 1)


func test_first_aid_on_himself() -> void:
	_player.take_shot(50.0, null)
	_player.loadout.equip(GearCatalog.FIRST_AID)
	var before: float = _player.health.health
	assert_true(_player.gear.press_fire())
	assert_eq(_player.gear.state, PlayerGear.State.HEALING)
	_gear_time(5.0)
	assert_true(_player.health.health > before + 10.0, "%.0f -> %.0f" % [before, _player.health.health])


func test_ram_opens_a_door_in_two_hits() -> void:
	_player.loadout.grant_temporary(GearCatalog.RAM)
	_player.loadout.equip(GearCatalog.RAM)
	var post: Node3D = Node3D.new()
	_world.add_child(post)
	post.global_position = Vector3(0.0, 0.0, -1.3)
	var door: LockableDoor = LockableDoor.attach(post)
	var inside: Suspect = _man(Vector3(0.0, 0.0, -4.0), {"armed": true, "may_shoot": true})
	var how: Array[StringName] = []
	door.opened.connect(func(way: StringName) -> void: how.append(way))
	_player.set_facing_yaw(0.0)
	await _frames(2)
	assert_true(_player.gear.press_fire())
	_gear_time(1.6)
	assert_true(door.locked, "one hit is not enough")
	assert_true(_player.gear.press_fire())
	_gear_time(1.6)
	assert_eq(how, [LockableDoor.HOW_RAM] as Array[StringName])
	assert_true(inside.combat.is_stunned() or inside.combat.stagger_s > 0.0, "the men inside are surprised")


func test_shotgun_at_the_hinges_is_work_not_a_mistake() -> void:
	_hold_item(GearCatalog.SHOTGUN)
	var wall: StaticBody3D = AIPlayground.make_box(_world, Vector3(0.0, 0.0, -2.2), Vector3(1.2, 2.2, 0.1)) as StaticBody3D
	var door: LockableDoor = LockableDoor.attach(wall, Vector3(0.0, -1.1, 0.0), 4, wall)
	await _look_at(Vector3(0.0, 1.2, -2.2))
	assert_true(_player.gear.fire_round())
	assert_false(door.locked)
	assert_true(bool(_bus_log[0][1]), "counts as justified")
