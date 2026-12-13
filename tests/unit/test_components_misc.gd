extends TestCase
## HealthComponent (wounded, regen, revive), ThreatComponent (partE §3.2 score), Interactable hold times,
## PerceptionComponent cone, RadioIdentity.

const FRAME_S: float = 1.0 / 60.0


func test_health_wounded_not_dead() -> void:
	var health: HealthComponent = HealthComponent.new()
	health.health = health.max_health
	var wounded_count: Array[int] = [0]
	health.wounded.connect(func() -> void: wounded_count[0] += 1)
	assert_near(health.take_damage(30.0), 30.0, 0.001, "damage taken")
	assert_near(health.health, 70.0, 0.001, "70 left")
	health.take_damage(500.0)
	assert_near(health.health, 0.0, 0.001, "never below 0")
	assert_true(health.is_wounded, "wounded at 0")
	assert_eq(wounded_count[0], 1, "wounded emitted once")
	assert_near(health.take_damage(10.0), 0.0, 0.001, "no more damage while wounded")
	health.tick(30.0)
	assert_near(health.health, 0.0, 0.001, "no regen while wounded")
	health.revive(40.0)
	assert_false(health.is_wounded, "revived")
	assert_near(health.health, 40.0, 0.001, "revive health")
	health.free()


func test_health_regen_after_delay() -> void:
	var health: HealthComponent = HealthComponent.new()
	health.health = health.max_health
	health.take_damage(50.0)
	health.tick(5.0)
	assert_near(health.health, 50.0, 0.001, "no regen in the first 6 s")
	health.tick(1.0)
	health.tick(1.0)
	assert_near(health.health, 55.0, 0.001, "5 per second after 6 s")
	health.free()


func test_threat_score_and_response() -> void:
	var threat: ThreatComponent = ThreatComponent.new()
	assert_eq(threat.compute_surrender_score(), 50, "base 50")
	assert_eq(threat.compute_surrender_score(true, 1), 80, "+20 aimed, +10 per officer")
	assert_eq(threat.compute_surrender_score(false, 0, true, true, true), 80, "+25 dog, +15 cornered, -10 alley")
	assert_eq(threat.choose_response(80, true), ThreatComponent.Response.SURRENDER, "70+ surrenders")
	assert_eq(threat.choose_response(55, true), ThreatComponent.Response.FLEE, "40-69 flees")
	assert_eq(threat.choose_response(55, false), ThreatComponent.Response.SURRENDER, "cornered surrenders")
	threat.has_weapon = true
	assert_eq(threat.compute_surrender_score(), 30, "-20 armed")
	assert_eq(threat.choose_response(30, true), ThreatComponent.Response.FIGHT, "armed below 40 fights")
	threat.has_weapon = false
	assert_eq(threat.choose_response(30, true), ThreatComponent.Response.FLEE, "unarmed below 40 flees")
	threat.free()


func test_interactable_hold_times() -> void:
	assert_near(Interactable.default_hold_seconds(Interactable.KIND_SEARCH), 2.0, 0.0001, "search 2 s")
	assert_near(Interactable.default_hold_seconds(Interactable.KIND_FIRST_AID), 4.0, 0.0001, "first aid 4 s")
	assert_near(Interactable.default_hold_seconds(Interactable.KIND_INSTALL_CAMERA), 10.0, 0.0001, "camera 10 s")
	assert_near(Interactable.default_hold_seconds(Interactable.KIND_REPAIR), 20.0, 0.0001, "repair 20 s")
	assert_near(Interactable.default_hold_seconds(Interactable.KIND_TALK), 0.0, 0.0001, "talk is a tap")


func test_interactable_tap_and_hold() -> void:
	var tap: Interactable = Interactable.new()
	tap.kind = Interactable.KIND_TALK
	var done: Array[int] = [0]
	tap.interaction_completed.connect(func(_actor: Node) -> void: done[0] += 1)
	assert_true(tap.begin(null), "tap completes at once")
	assert_eq(done[0], 1, "completed emitted")
	var hold: Interactable = Interactable.new()
	hold.kind = Interactable.KIND_SEARCH
	var finished: Array[int] = [0]
	hold.interaction_completed.connect(func(_actor: Node) -> void: finished[0] += 1)
	assert_false(hold.begin(null), "hold does not finish at once")
	var frames: int = 0
	while hold.is_holding() and frames < 400:
		frames += 1
		hold.advance(FRAME_S)
	assert_eq(frames, 120, "2 s at 60 fps")
	assert_eq(finished[0], 1, "hold completed once")
	hold.enabled = false
	assert_false(hold.begin(null), "disabled does nothing")
	tap.free()
	hold.free()


func test_perception_cone() -> void:
	var eye: Vector3 = Vector3(0.0, 1.6, 0.0)
	assert_true(PerceptionComponent.is_in_cone(eye, Vector3.FORWARD, Vector3(0.0, 0.0, -10.0), 120.0, 25.0),
			"straight ahead")
	assert_false(PerceptionComponent.is_in_cone(eye, Vector3.FORWARD, Vector3(0.0, 0.0, 10.0), 120.0, 25.0),
			"behind")
	assert_false(PerceptionComponent.is_in_cone(eye, Vector3.FORWARD, Vector3(0.0, 0.0, -30.0), 120.0, 25.0),
			"too far")


func test_radio_identity() -> void:
	var identity: RadioIdentity = RadioIdentity.new()
	var changed: Array[String] = []
	identity.callsign_changed.connect(func(key: String) -> void: changed.append(key))
	identity.set_callsign("PLAYER_CALLSIGN")
	identity.set_callsign("PLAYER_CALLSIGN")
	assert_eq(changed.size(), 1, "emitted once")
	identity.free()
