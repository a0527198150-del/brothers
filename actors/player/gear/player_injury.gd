class_name PlayerInjury
extends Node
## Damage to the player (partE §2.4, partF §9): difficulty, vest, shield, where it came from, near misses, and the
## wait for a partner at health 0 (grey picture, dull sound, 60 / 30 / 15 s, crawling). Nobody dies: when the time
## runs out or nobody is near, [signal hospital_needed] sends him to Dr. Levi (HospitalFlow). Nothing graphic on the screen.

signal hit_taken(amount: float, direction: Vector3)
signal down_started(seconds: float)
signal down_ended(helped: bool)
signal hospital_needed
signal near_miss(direction: Vector3)

const SHOT_BODY_REDUCES: bool = true
const LOW_HEALTH: float = 35.0
const MUFFLE_HZ: float = 900.0
const MUFFLE_NAME: StringName = &"WoundedMuffle"
const LONE_WAIT_S: float = 6.0

var player: PlayerController = null
var loadout: PlayerLoadout = null
## 0..100: shots passing close (weapon sway +50 %, dark edges).
var suppression: float = 0.0
## Seconds a partner still has; 0 = not down.
var down_left_s: float = 0.0
var down_total_s: float = 0.0
var help_called: bool = false
## Times a partner helped him up in this mission (at most CombatTuning.rescues_per_mission).
var rescues_used: int = 0
var last_direction: Vector3 = Vector3.ZERO
## 1 = just hit, fades (HUD arrow).
var hit_flash: float = 0.0
## White flash of a stun grenade 0..1.
var blind_flash: float = 0.0

var _tuning: CombatTuning = null
var _heart_s: float = 0.0


func setup(for_player: PlayerController, player_loadout: PlayerLoadout) -> void:
	player = for_player
	loadout = player_loadout
	_tuning = CombatTuning.get_default()
	player.health.wounded.connect(_on_wounded)
	player.health.revived.connect(_on_revived)
	if is_instance_valid(RadioSystem):
		RadioSystem.command_issued.connect(_on_command)
	if is_instance_valid(MissionManager):
		MissionManager.mission_started.connect(func(_id: StringName) -> void: rescues_used = 0)


func _exit_tree() -> void:
	_set_muffled(false)
	if is_instance_valid(RadioSystem) and RadioSystem.command_issued.is_connected(_on_command):
		RadioSystem.command_issued.disconnect(_on_command)


## A shot or a blow reached him. [param amount] = damage before vest and difficulty, [param from] = where the
## attacker stands, [param bullet] = the vest helps. Returns the damage that got through.
func take(amount: float, from: Vector3, bullet: bool = true, facing: Vector3 = Vector3.ZERO) -> float:
	if player.health.is_wounded or amount <= 0.0:
		return 0.0
	var direction: Vector3 = from - player.global_position
	direction.y = 0.0
	direction = direction.normalized() if direction.length() > 0.01 else Vector3.FORWARD
	if player.gear != null and player.gear.shield_up and CombatMath.shield_blocks(facing if facing != Vector3.ZERO else player.get_facing(), direction):
		CombatAudio.play_at(player, &"shield_hit", player.global_position + Vector3.UP)
		add_suppression(12.0)
		return 0.0
	var damage: float = amount * DifficultyRules.player_damage()
	if bullet and loadout != null:
		var split: Vector2 = CombatMath.vest_split(damage, loadout.get_vest_reduction(), loadout.vest_condition)
		damage = split.x
		loadout.vest_condition = maxf(0.0, loadout.vest_condition - split.y)
	last_direction = direction
	hit_flash = 1.0
	var taken: float = player.health.take_damage(damage)
	hit_taken.emit(taken, direction)
	CombatBus.get_bus().player_hit.emit(taken, direction)
	CombatAudio.play_ui(player, &"impact_soft", -2.0)
	return taken


## A round that passed close by.
func add_near_miss(from: Vector3) -> void:
	add_suppression(_tuning.player_suppression_per_shot)
	near_miss.emit((from - player.global_position).normalized())
	CombatAudio.play_at(player, &"whiz", player.global_position + Vector3.UP * 1.6, -3.0)


func add_suppression(amount: float) -> void:
	suppression = clampf(suppression + amount, 0.0, 100.0)


func on_flash(strength: float) -> void:
	blind_flash = clampf(strength, 0.0, 1.0)
	CombatAudio.play_ui(player, &"ear_ring")


func is_down() -> bool:
	return down_left_s > 0.0


func tick(delta: float) -> void:
	hit_flash = maxf(0.0, hit_flash - delta * 0.9)
	blind_flash = maxf(0.0, blind_flash - delta * 0.35)
	suppression = maxf(0.0, suppression - _tuning.player_suppression_decay_per_s * delta)
	if player.health.is_wounded:
		_tick_down(delta)
		return
	if player.health.health < LOW_HEALTH:
		_heart_s -= delta
		if _heart_s <= 0.0:
			_heart_s = 1.1
			CombatAudio.play_ui(player, &"heartbeat", -10.0)


func _tick_down(delta: float) -> void:
	if down_left_s <= 0.0:
		return
	down_left_s -= delta
	_heart_s -= delta
	if _heart_s <= 0.0:
		_heart_s = 1.0
		CombatAudio.play_ui(player, &"heartbeat", -4.0)
	if down_left_s <= 0.0:
		down_left_s = 0.0
		down_ended.emit(false)
		hospital_needed.emit()


## The nearest partner who can come (or null).
func find_helper() -> Node3D:
	var best: Node3D = null
	var best_distance: float = _tuning.partner_comes_within_m
	var helpers: Array[Node] = player.get_tree().get_nodes_in_group(&"partners")
	# Rafi of the first missions (SlicePartner) counts while he walks with the officer.
	for node: Node in player.get_tree().get_nodes_in_group(LineOfFire.STATION_GROUP):
		if bool(node.get("following")):
			helpers.append(node)
	for node: Node in helpers:
		var partner: Node3D = node as Node3D
		if partner == null or not partner.visible:
			continue
		if float(partner.get("hit_left_s") if partner.get("hit_left_s") != null else 0.0) > 0.0:
			continue
		var distance: float = partner.global_position.distance_to(player.global_position)
		if distance < best_distance:
			best_distance = distance
			best = partner
	return best


func _on_wounded() -> void:
	help_called = false
	var helper: Node3D = find_helper()
	var allowed: bool = rescues_used < _tuning.rescues_per_mission or not MissionManager.has_active_mission()
	down_total_s = DifficultyRules.rescue_time_s() if helper != null and allowed else LONE_WAIT_S
	down_left_s = down_total_s
	_set_muffled(true)
	CombatAudio.play_ui(player, &"body_drop")
	down_started.emit(down_total_s)
	CombatBus.get_bus().player_down.emit(down_total_s)
	if helper != null and is_instance_valid(RadioSystem):
		var speaker: Variant = helper.get("partner_id") if helper.get("partner_id") != null else helper.get("person_id")
		RadioSystem.say(speaker as StringName if speaker is StringName else &"rafi", "COMBAT_RADIO_COMING_TO_YOU", RadioSystem.PRIORITY_URGENT)


func _on_revived(new_health: float) -> void:
	if down_left_s > 0.0:
		rescues_used += 1
	down_left_s = 0.0
	_set_muffled(false)
	down_ended.emit(true)
	CombatBus.get_bus().player_helped_up.emit(find_helper(), new_health)


func _on_command(_recipient: StringName, command_id: StringName, _mark: int) -> void:
	if command_id == &"officer_down" and is_down() and not help_called:
		# The partner runs faster (Partner reads the same command) and the wait gets a little longer.
		help_called = true
		down_left_s += 5.0
		down_total_s += 5.0


## Everything sounds far away while he is down (a low-pass on the effects and ambience buses).
func _set_muffled(on: bool) -> void:
	for bus_name: StringName in [Constants.BUS_SFX, Constants.BUS_AMBIENCE, Constants.BUS_VEHICLES, Constants.BUS_SIRENS, Constants.BUS_VOICE]:
		var bus: int = AudioServer.get_bus_index(bus_name)
		if bus < 0:
			continue
		var found: int = -1
		for i: int in AudioServer.get_bus_effect_count(bus):
			if AudioServer.get_bus_effect(bus, i).resource_name == String(MUFFLE_NAME):
				found = i
		if on and found < 0:
			var low_pass: AudioEffectLowPassFilter = AudioEffectLowPassFilter.new()
			low_pass.resource_name = String(MUFFLE_NAME)
			low_pass.cutoff_hz = MUFFLE_HZ
			AudioServer.add_bus_effect(bus, low_pass)
		elif not on and found >= 0:
			AudioServer.remove_bus_effect(bus, found)
