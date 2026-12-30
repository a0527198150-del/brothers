class_name PlayerGear
extends Node
## The officer's hands: aiming, shooting, reloading, non-lethal tools, grenades, ram, spikes, first aid, torch,
## binoculars, evidence camera, forensic mode, marking with T (partE §1, §7; partF §5). Child "Gear" of
## PlayerController, which calls read_input() and tick() and takes the camera values from here. Everything a key
## does is also a method (press_fire(), start_reload(), take_photo() ...), so missions, bots and tests use the same
## path. The trigger is blocked with a sign when anybody who is not a threat stands in the line (LineOfFire).

signal aiming_changed(aiming: bool)
signal fired(item_id: StringName, from: Vector3, to: Vector3, hit: Node3D)
signal trigger_blocked(reason: StringName)
signal reload_started(item_id: StringName, seconds: float)
signal reload_finished(item_id: StringName)
signal view_changed(mode: int)
signal photo_done(subjects: Array[StringName], quality: int)
signal forensic_changed(on: bool)
signal wheel_requested(open: bool)
signal marked(kind: StringName, target_id: StringName)
signal note(text_key: String)
signal throw_changed(aiming_throw: bool)

enum State { READY, RELOADING, SWINGING, THROW_AIM, THROWING, PLACING, RAMMING, HEALING }
enum View { NONE, BINOCULARS, CAMERA }

const ACTION_AIM: StringName = &"aim"
const ACTION_FIRE: StringName = &"fire"
const DOUBLE_TAP_S: float = 0.35
const HOLSTER_HOLD_S: float = 0.55
const MARK_CLEAR_HOLD_S: float = 0.6
const WHEEL_HOLD_S: float = 0.22
const AIM_IN_RATE: float = 9.0
const BLOCK_CHECK_S: float = 0.1
const BLOCK_SIGN_S: float = 1.2
const TASER_CONE_DEG: float = 3.0
const SPRAY_CONE_DEG: float = 38.0
const BATON_CONE_DEG: float = 80.0
const BATON_HITS_TO_STOP: int = 3
const PLACE_REACH_M: float = 2.6
const MARK_RANGE_M: float = 160.0
const MARK_RANGE_BINOCULARS_M: float = 420.0
const PLATE_RANGE_M: float = 150.0
const FORENSIC_REFRESH_S: float = 0.3
const TORCH_BLIND_M: float = 4.0
const TORCH_BLIND_EVERY_S: float = 8.0
const DROPPED_MAGAZINE_LIFE_S: float = 60.0
const PENETRATION_DAMAGE: float = 0.6
const SHAKE_DECAY: float = 5.0

var player: PlayerController = null
var loadout: PlayerLoadout = null
var injury: PlayerInjury = null
var rig: GearRig = null
var state: State = State.READY
var view_mode: View = View.NONE
var aiming: bool = false
var forensic_on: bool = false
var torch_on: bool = false
var shield_up: bool = false
## 0..1 how far the weapon is up.
var aim_ratio: float = 0.0
var holding_breath: bool = false
var breath_left_s: float = 4.0
var zoom: float = 1.0
## Yaw / pitch (radians) the weapon adds to the camera: sway and recoil.
var view_offset: Vector2 = Vector2.ZERO
var shake: float = 0.0
## Why the trigger would be blocked now (LineOfFire reasons), and the person under the crosshair.
var block_reason: StringName = &""
var aim_target: Node3D = null
var aim_point: Vector3 = Vector3.ZERO
var aim_distance: float = 0.0
## Shown by the HUD after a pull on a blocked trigger.
var block_sign_s: float = 0.0
var state_left_s: float = 0.0
var state_total_s: float = 0.0
## Points of the throw arc while aiming a throw.
var throw_arc: PackedVector3Array = PackedVector3Array()
var throw_block: StringName = &""
var wheel_open: bool = false
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Counters for tests and the record.
var shots_fired: int = 0

var _tuning: CombatTuning = null
var _cooldown_s: float = 0.0
var _burst_left: int = 0
var _burst_timer: float = 0.0
var _quick_shots: int = 0
var _since_shot_s: float = 10.0
var _since_run_s: float = 10.0
var _breath_debt_s: float = 0.0
var _sway_time: float = 0.0
var _recoil: float = 0.0
var _recoil_side: float = 0.0
var _recoil_rate: float = 5.0
var _scan_left_s: float = 0.0
var _reload_fast: bool = false
var _reload_held_s: float = 0.0
var _since_reload_press_s: float = 10.0
var _mark_held_s: float = -1.0
var _wheel_held_s: float = -1.0
var _pad_next_held_s: float = -1.0
var _melee_done: bool = false
var _torch: SpotLight3D = null
var _torch_check_s: float = 0.0
var _torch_blinded: Dictionary = {}
var _forensic_s: float = 0.0
var _last_view: Vector2 = Vector2.ZERO
var _view_speed: float = 0.0
var _photo_count: int = 0
var _shot_a_lock: bool = false
var _fire_held: bool = false


## Called by PlayerController once its body, health and camera exist.
func setup(for_player: PlayerController) -> void:
	player = for_player
	_tuning = CombatTuning.get_default()
	rng.randomize()
	loadout = PlayerLoadout.new()
	loadout.name = "Loadout"
	injury = PlayerInjury.new()
	injury.name = "Injury"
	rig = GearRig.new()
	rig.name = "Rig"
	add_child(rig)
	rig.setup(player.model)


## Second step: the loadout looks at its parent, so it is added under the player.
func attach_children() -> void:
	player.add_child(loadout)
	add_child(injury)
	injury.setup(player, loadout)
	loadout.current_changed.connect(_on_current_changed)
	loadout.changed.connect(_refresh_rig)
	loadout.note.connect(func(key: String) -> void: note.emit(key))
	loadout.undercover_changed.connect(func(_on: bool) -> void: _refresh_rig())
	loadout.weapons_allowed_changed.connect(func(_on: bool) -> void: _refresh_rig())
	player.wounded.connect(_refresh_rig)
	player.revived.connect(_refresh_rig)
	# The pools of effects and sounds are there before the first shot.
	CombatFx.get_fx(player)
	CombatAudio.get_pool(player)
	_refresh_rig()


# --- input ---------------------------------------------------------------------------------------------------

## Reads the keys (PlayerController calls it while its input is on).
func read_input(delta: float) -> void:
	var can_act: bool = can_use_hands()
	_since_reload_press_s += delta
	if view_mode == View.NONE:
		set_aiming(can_act and _pressed(ACTION_AIM) and not wheel_open)
	if _just_pressed(ACTION_FIRE) and not wheel_open:
		_fire_held = true
		if view_mode == View.CAMERA:
			take_photo()
		elif view_mode == View.NONE and can_act:
			press_fire()
	elif _fire_held and _pressed(ACTION_FIRE):
		hold_fire(delta)
	elif _fire_held:
		_fire_held = false
		release_fire()
	holding_breath = aiming and _pressed(&"sprint") and _breath_debt_s <= 0.0 and breath_left_s > 0.0
	_read_reload(delta)
	for i: int in 4:
		if _just_pressed(StringName("weapon_%d" % (i + 1))):
			select_quick(i + 1)
	_read_wheel(delta)
	_read_mark(delta)
	if _just_pressed(&"flashlight"):
		toggle_torch()
	if _just_pressed(&"evidence_camera"):
		if _is_pad():
			_cycle_pad_tools()
		else:
			toggle_camera()
	if _just_pressed(&"binoculars"):
		toggle_binoculars()
	if _just_pressed(&"forensic"):
		toggle_forensic()


## Mouse wheel (weapon switch, zoom) comes as events.
func handle_event(event: InputEvent) -> bool:
	if not event is InputEventMouseButton or wheel_open:
		return false
	var step: int = 0
	if InputMap.has_action(&"weapon_next") and event.is_action_pressed(&"weapon_next"):
		step = 1
	elif InputMap.has_action(&"weapon_prev") and event.is_action_pressed(&"weapon_prev"):
		step = -1
	if step == 0:
		return false
	if view_mode != View.NONE:
		change_zoom(-step)
	elif can_use_hands():
		loadout.cycle(step)
	return true


func _read_reload(delta: float) -> void:
	if _just_pressed(&"reload"):
		if _is_pad() and player.find_interactable() != null:
			return
		_reload_held_s = 0.0
		if state == State.RELOADING and _since_reload_press_s <= DOUBLE_TAP_S:
			make_reload_fast()
		else:
			start_reload()
		_since_reload_press_s = 0.0
	elif _pressed(&"reload") and _reload_held_s >= 0.0:
		_reload_held_s += delta
		if _reload_held_s >= HOLSTER_HOLD_S:
			_reload_held_s = -1.0
			cancel_action()
			loadout.equip(GearCatalog.HANDS)


func _read_wheel(delta: float) -> void:
	# Middle button: hold. Pad: d-pad right, tap = next weapon, hold = wheel.
	if _just_pressed(&"gear_wheel"):
		_wheel_held_s = 0.0
	elif _wheel_held_s >= 0.0 and _pressed(&"gear_wheel"):
		_wheel_held_s += delta / maxf(Engine.time_scale, 0.05)
		if _wheel_held_s >= WHEEL_HOLD_S and not wheel_open:
			wheel_requested.emit(true)
	elif _wheel_held_s >= 0.0:
		var was_tap: bool = _wheel_held_s < WHEEL_HOLD_S
		_wheel_held_s = -1.0
		if wheel_open:
			wheel_requested.emit(false)
		elif was_tap and _is_pad() and can_use_hands():
			loadout.cycle(1)


func _read_mark(delta: float) -> void:
	if _just_pressed(&"mark"):
		_mark_held_s = 0.0
	elif _mark_held_s >= 0.0 and _pressed(&"mark"):
		_mark_held_s += delta
		if _mark_held_s >= MARK_CLEAR_HOLD_S:
			_mark_held_s = -1.0
			RadioSystem.clear_all_marks()
	elif _mark_held_s >= 0.0:
		_mark_held_s = -1.0
		place_mark()


func _cycle_pad_tools() -> void:
	if view_mode == View.CAMERA:
		if loadout.get_binoculars() != &"":
			toggle_binoculars()
		else:
			set_view(View.NONE)
			toggle_forensic()
	elif view_mode == View.BINOCULARS:
		set_view(View.NONE)
		toggle_forensic()
	elif forensic_on:
		toggle_forensic()
	else:
		toggle_camera()


## True when his hands are free for gear (not wounded, cuffing, climbing, in a dialogue ...).
func can_use_hands() -> bool:
	return player.mode == PlayerController.Mode.NORMAL and not player.health.is_wounded


# --- per frame -------------------------------------------------------------------------------------------------

## Timers, sway, recoil, scan of what is under the crosshair. Called every physics frame.
func tick(delta: float) -> void:
	injury.tick(delta)
	_cooldown_s = maxf(0.0, _cooldown_s - delta)
	block_sign_s = maxf(0.0, block_sign_s - delta)
	_since_shot_s += delta
	_since_run_s = 0.0 if player.sprinting else _since_run_s + delta
	if _since_shot_s > _tuning.spread_reset_s:
		_quick_shots = 0
	if player.health.is_wounded or (player.mode != PlayerController.Mode.NORMAL and player.mode != PlayerController.Mode.INTERACTING):
		if aiming:
			set_aiming(false)
		if state != State.READY:
			cancel_action()
		if view_mode != View.NONE:
			set_view(View.NONE)
	aim_ratio = move_toward(aim_ratio, 1.0 if aiming else 0.0, AIM_IN_RATE * delta * 0.6)
	_tick_breath(delta)
	_tick_view(delta)
	_tick_state(delta)
	_tick_burst(delta)
	_tick_torch(delta)
	_tick_forensic(delta)
	_scan_left_s -= delta
	if _scan_left_s <= 0.0:
		_scan_left_s = BLOCK_CHECK_S
		scan_aim()
	_update_pose()


func _tick_breath(delta: float) -> void:
	if holding_breath:
		var before: float = breath_left_s
		breath_left_s = maxf(0.0, breath_left_s - delta)
		if before >= _tuning.hold_breath_s - 0.001:
			CombatAudio.play_ui(player, &"breath_in", -8.0)
		if breath_left_s <= 0.0:
			holding_breath = false
			_breath_debt_s = _tuning.breath_debt_s
			CombatAudio.play_ui(player, &"breath_out", -6.0)
		return
	_breath_debt_s = maxf(0.0, _breath_debt_s - delta)
	breath_left_s = minf(_tuning.hold_breath_s, breath_left_s + delta * 1.4)


## Sway and recoil as an offset of the view.
func _tick_view(delta: float) -> void:
	_recoil = move_toward(_recoil, 0.0, _recoil_rate * delta)
	_recoil_side = move_toward(_recoil_side, 0.0, _recoil_rate * 0.4 * delta)
	shake = maxf(0.0, shake - SHAKE_DECAY * shake * delta - 0.05 * delta)
	var offset: Vector2 = Vector2(_recoil_side, _recoil)
	if aiming or view_mode != View.NONE:
		_sway_time += delta
		var radius: float = get_sway_deg()
		if view_mode != View.NONE:
			radius = _tuning.sway_stand_deg * (0.4 if player.crouching else 0.8) / sqrt(maxf(zoom, 1.0))
		var t: float = _sway_time * TAU * _tuning.sway_speed_hz
		offset += Vector2(cos(t) * 0.9 + sin(t * 2.3) * 0.25, sin(t * 1.3) + cos(t * 2.9) * 0.2) * radius * aim_ratio_or_view()
	view_offset = Vector2(deg_to_rad(offset.x), deg_to_rad(offset.y))
	var view_now: Vector2 = player.get_view_angles()
	_view_speed = lerpf(_view_speed, view_now.distance_to(_last_view) / maxf(delta, 0.001), 0.25)
	_last_view = view_now


## Breath left while he holds it, 0..1 (HUD).
func get_breath_ratio() -> float:
	return clampf(breath_left_s / maxf(_tuning.hold_breath_s, 0.01), 0.0, 1.0)


func aim_ratio_or_view() -> float:
	return 1.0 if view_mode != View.NONE else aim_ratio


## Radius of the weapon's circle now (degrees).
func get_sway_deg() -> float:
	var item: GearItemData = loadout.get_current_item()
	var mult: float = item.sway_mult if item != null else 1.0
	if loadout.current == GearCatalog.PISTOL and loadout.is_unlocked(GearCatalog.RED_DOT):
		mult *= GearCatalog.get_item(GearCatalog.RED_DOT).sway_mult
	var breath: float = 1.0
	if holding_breath:
		breath = _tuning.hold_breath_factor
	elif _breath_debt_s > 0.0:
		breath = _tuning.breath_debt_factor
	var moving: bool = Vector2(player.velocity.x, player.velocity.z).length() > 0.4
	return CombatMath.sway_deg(_tuning, player.crouching or player.in_cover, moving, _since_run_s, injury.suppression / 60.0, breath, mult)


## Spread of the next shot (degrees); the HUD opens the crosshair with it.
func get_spread_deg(blind: bool = false) -> float:
	var item: GearItemData = loadout.get_current_item()
	if item == null:
		return 1.0
	var spread: float = item.spread_deg
	if loadout.current == GearCatalog.PISTOL and loadout.is_unlocked(GearCatalog.RED_DOT):
		spread = GearCatalog.get_item(GearCatalog.RED_DOT).spread_deg
	var moving: bool = Vector2(player.velocity.x, player.velocity.z).length() > 0.4
	return CombatMath.spread_deg(_tuning, spread, _quick_shots, moving, aiming, blind)


func _tick_state(delta: float) -> void:
	if state == State.READY or state == State.THROW_AIM:
		if state == State.THROW_AIM:
			_update_throw_arc()
		return
	state_left_s -= delta
	match state:
		State.SWINGING:
			if not _melee_done and state_left_s <= state_total_s * 0.5:
				_melee_done = true
				_baton_strike()
		State.RAMMING:
			if not _melee_done and state_left_s <= state_total_s * 0.45:
				_melee_done = true
				_ram_strike()
		State.PLACING, State.HEALING:
			player.hold_progressed.emit(1.0 - clampf(state_left_s / maxf(state_total_s, 0.01), 0.0, 1.0))
			if Vector2(player.velocity.x, player.velocity.z).length() > 0.6:
				cancel_action()
				return
	if state_left_s > 0.0:
		return
	match state:
		State.RELOADING:
			_finish_reload_step()
		State.PLACING:
			_finish_placing()
		State.HEALING:
			_finish_healing()
		_:
			state = State.READY


# --- aiming -------------------------------------------------------------------------------------------------------

func set_aiming(on: bool) -> void:
	if on and (not can_use_hands() or state == State.HEALING or state == State.PLACING):
		on = false
	if on == aiming:
		return
	aiming = on
	if on:
		player.on_aim_started()
	else:
		holding_breath = false
		block_reason = &""
		player.on_aim_ended()
	aiming_changed.emit(on)


## Camera field of view for the present state.
func get_wanted_fov(normal_fov: float) -> float:
	if view_mode != View.NONE:
		return clampf(rad_to_deg(2.0 * atan(tan(deg_to_rad(normal_fov) * 0.5) / maxf(zoom, 1.0))), 4.0, normal_fov)
	if not aiming:
		return normal_fov
	var item: GearItemData = loadout.get_current_item()
	return item.aim_fov_deg if item != null else normal_fov


## 1 = normal turning speed, less when zoomed in or (pad) over a target.
func get_look_factor() -> float:
	var factor: float = 1.0
	if view_mode != View.NONE:
		factor = 1.0 / maxf(zoom, 1.0)
	elif aiming:
		factor = 0.7
		if _is_pad() and aim_target != null and is_threat(aim_target):
			factor *= lerpf(1.0, 0.45, DifficultyRules.aim_assist())
	return factor


## Aim help of the pad: turns the view a little toward the body (never the head) of a suspect near the crosshair.
func get_assist_turn(delta: float) -> Vector2:
	var strength: float = DifficultyRules.aim_assist()
	if strength <= 0.0 or not aiming or not _is_pad() or player.camera == null:
		return Vector2.ZERO
	var best: Vector2 = Vector2.ZERO
	var best_angle: float = lerpf(2.5, 7.0, strength)
	var eye: Vector3 = player.camera.global_position
	var angles: Vector2 = player.get_view_angles()
	for node: Node in player.get_tree().get_nodes_in_group(&"suspects"):
		var suspect: Node3D = node as Node3D
		if suspect == null or not is_threat(suspect) or eye.distance_to(suspect.global_position) > 45.0:
			continue
		var to_body: Vector3 = suspect.global_position + Vector3.UP * 1.05 - eye
		var yaw: float = atan2(-to_body.x, -to_body.z)
		var pitch: float = atan2(to_body.y, Vector2(to_body.x, to_body.z).length())
		var turn: Vector2 = Vector2(rad_to_deg(angle_difference(angles.x, yaw)), rad_to_deg(pitch - angles.y))
		if turn.length() < best_angle:
			best_angle = turn.length()
			best = turn
	if best == Vector2.ZERO:
		return Vector2.ZERO
	var rate: float = clampf(strength * 4.5 * delta, 0.0, 1.0)
	return Vector2(deg_to_rad(best.x * rate), deg_to_rad(best.y * rate))


## A suspect who still counts as a threat or a runner (not someone who gave up).
static func is_threat(node: Node3D) -> bool:
	if node == null or not node.is_in_group(&"suspects"):
		return false
	return not has_given_up(node)


## Hands up, kneeling, cuffed, on the ground or already out of action.
static func has_given_up(node: Node3D) -> bool:
	var comp: ArrestableComponent = node.get("arrestable") as ArrestableComponent
	if comp == null:
		return false
	if comp.is_child:
		return true
	return comp.state in [ArrestableComponent.State.SURRENDERED, ArrestableComponent.State.KNEELING,
			ArrestableComponent.State.CUFFED, ArrestableComponent.State.DOWN]


## Looks what is under the crosshair and whether the trigger would be blocked.
func scan_aim() -> void:
	if player.camera == null or not player.is_inside_tree():
		return
	if not aiming and view_mode == View.NONE:
		aim_target = null
		block_reason = &""
		return
	var hit: Dictionary = _camera_trace(300.0)
	aim_point = hit["point"] as Vector3
	aim_distance = float(hit["distance"])
	aim_target = hit["person"] as Node3D
	var item: GearItemData = loadout.get_current_item()
	if view_mode != View.NONE or item == null or not (item.kind in [GearItemData.KIND_FIREARM, GearItemData.KIND_TASER]):
		block_reason = &""
		return
	block_reason = get_block_reason(get_shot_origin(), aim_point, aim_target, hit.get("collider") as Object)


## Everything that must keep the finger off the trigger; &"" = clear.
func get_block_reason(from: Vector3, to: Vector3, target: Node3D, collider: Object = null) -> StringName:
	if not loadout.weapons_allowed:
		return &"allowed"
	if target != null and target.is_in_group(&"suspects") and has_given_up(target):
		return LineOfFire.SURRENDERED
	if target != null and target.is_in_group(KidSafety.KIDS_GROUP):
		return LineOfFire.KID
	if target != null and (target.is_in_group(&"police_officers") or target.is_in_group(&"station_people")):
		return LineOfFire.OFFICER
	if collider is AnimatableBody3D and (collider as Node).get_parent() != null \
			and not (collider as Node).get_parent().is_in_group(&"suspect_vehicles"):
		return LineOfFire.CIVILIAN
	if collider is DrivableVehicle and (collider as DrivableVehicle).carries_civilians():
		return LineOfFire.CIVILIAN
	return LineOfFire.get_blocker(from, to, player, target)


## Where rounds start: at the gun, on the side of the shoulder the camera is on.
func get_shot_origin() -> Vector3:
	var height: float = 1.42
	if player.crouching and not player.is_peeking():
		height = 0.95
	var facing: Vector3 = player.get_aim_direction_flat()
	var right: Vector3 = facing.cross(Vector3.UP).normalized() * (0.22 if player.right_shoulder else -0.22)
	return player.global_position + Vector3.UP * height + right + facing * 0.25


func _camera_trace(max_range: float) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var from: Vector3 = player.camera.global_position
	var forward: Vector3 = player.get_aim_direction()
	# Start beside the officer, so a wall between the camera and him is not "hit".
	var skip: float = maxf(0.0, (player.global_position + Vector3.UP * 1.4 - from).dot(forward))
	var hit: Dictionary = Ballistics.trace(space, from + forward * skip, forward, max_range, [player.get_rid()], rng, 0.0)
	hit["distance"] = player.global_position.distance_to(hit["point"] as Vector3)
	return hit


# --- trigger -----------------------------------------------------------------------------------------------------

## LMB / RT pressed. Returns true when something happened.
func press_fire() -> bool:
	if state == State.RELOADING:
		var tube: GearItemData = loadout.get_current_item()
		if tube != null and tube.uses_tube() and loadout.get_loaded(tube.item_id) > 0:
			cancel_action()
		else:
			return false
	if state != State.READY or _cooldown_s > 0.0 or not can_use_hands():
		return false
	var item: GearItemData = loadout.get_current_item()
	if item == null:
		return false
	match item.kind:
		GearItemData.KIND_FIREARM:
			if loadout.get_mode(item.item_id) == GearItemData.MODE_BURST:
				_burst_left = item.burst_rounds
				_burst_timer = 0.0
				return _tick_burst(0.0)
			return fire_round()
		GearItemData.KIND_TASER:
			return fire_taser()
		GearItemData.KIND_SPRAY:
			return use_spray()
		GearItemData.KIND_MELEE:
			return swing_baton()
		GearItemData.KIND_GRENADE:
			return begin_throw()
		GearItemData.KIND_HANDS:
			return begin_throw() if aiming else false
		GearItemData.KIND_MEDICAL:
			return start_healing()
		GearItemData.KIND_TOOL:
			if item.item_id == GearCatalog.RAM:
				return swing_ram()
			if item.item_id == GearCatalog.SPIKES:
				return start_placing()
	return false


func hold_fire(_delta: float) -> void:
	pass


## LMB / RT released: a throw goes, placing and healing stop.
func release_fire() -> void:
	if state == State.THROW_AIM:
		throw_now()
	elif state == State.PLACING or state == State.HEALING:
		cancel_action()


func _tick_burst(delta: float) -> bool:
	if _burst_left <= 0:
		return false
	_burst_timer -= delta
	if _burst_timer > 0.0:
		return true
	_burst_timer = loadout.get_current_item().fire_interval_s
	_burst_left -= 1
	if not fire_round():
		_burst_left = 0
		return false
	return true


## Fires one round of the current firearm along the crosshair. False = blocked, empty or not a firearm.
func fire_round() -> bool:
	var item: GearItemData = loadout.get_current_item()
	if item == null or item.kind != GearItemData.KIND_FIREARM:
		return false
	var blind: bool = player.in_cover and not aiming
	scan_aim_for_shot()
	if block_reason != &"":
		_say_blocked(block_reason)
		return false
	if loadout.get_loaded(item.item_id) <= 0:
		CombatAudio.play_ui(player, &"dry_click")
		_cooldown_s = 0.25
		if loadout.get_reserve(item.item_id) > 0:
			start_reload()
		else:
			note.emit("COMBAT_NOTE_NO_AMMO")
		return false
	var rubber: bool = item.non_lethal or loadout.get_mode(item.item_id) == GearItemData.MODE_RUBBER
	var in_danger: bool = CombatState.is_in_danger(player.global_position, player.get_tree())
	loadout.consume_round(item.item_id)
	var origin: Vector3 = get_shot_origin()
	var direction: Vector3 = (aim_point - origin).normalized()
	_shot_a_lock = false
	var end: Vector3 = _shoot(item, origin, direction, get_spread_deg(blind), rubber)
	# Opening a door by its hinges is work, not firing for nothing.
	in_danger = in_danger or _shot_a_lock
	_after_shot(item, origin, end, rubber, in_danger)
	return true


## The crosshair scan at the moment of the shot (also without aiming: from the hip or blind over the cover).
func scan_aim_for_shot() -> void:
	var hit: Dictionary = _camera_trace(200.0)
	aim_point = hit["point"] as Vector3
	aim_distance = float(hit["distance"])
	aim_target = hit["person"] as Node3D
	block_reason = get_block_reason(get_shot_origin(), aim_point, aim_target, hit.get("collider") as Object)


# Traces every pellet, applies the hits and returns where the (first) round ended.
func _shoot(item: GearItemData, origin: Vector3, direction: Vector3, spread: float, rubber: bool) -> Vector3:
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	var pellets: int = 1 if rubber else item.pellets
	var end: Vector3 = origin + direction * item.max_range_m
	var hits: Dictionary = {}
	var fx: CombatFx = CombatFx.get_fx(player)
	for i: int in pellets:
		var dir: Vector3 = CombatMath.spread_direction(direction, spread, rng)
		var trace: Dictionary = Ballistics.trace(space, origin, dir, item.max_range_m, [player.get_rid()], rng, _tuning.damage_body)
		if i == 0:
			end = trace["point"] as Vector3
		if bool(trace["missed"]):
			continue
		var person: Node3D = trace["person"] as Node3D
		if fx != null:
			fx.impact(trace["point"] as Vector3, trace["normal"] as Vector3, trace["material"] as StringName)
		if person == null:
			_check_hinges(item, trace)
			continue
		# A stray pellet never counts on anybody who is not a threat.
		if not is_threat(person):
			continue
		var entry: Dictionary = hits.get(person, {"count": 0, "trace": trace}) as Dictionary
		entry["count"] = int(entry["count"]) + 1
		hits[person] = entry
	for person: Variant in hits.keys():
		var entry: Dictionary = hits[person] as Dictionary
		_hit_person(item, person as Node3D, entry["trace"] as Dictionary, float(entry["count"]) / float(pellets), rubber)
	_suppress_near(item, origin, end, hits)
	return end


func _hit_person(item: GearItemData, person: Node3D, trace: Dictionary, share: float, rubber: bool) -> void:
	if not person.has_method("take_weapon_hit"):
		if person.has_method("take_hit"):
			person.call("take_hit", _tuning.damage_arm, player)
		return
	var point: Vector3 = trace["point"] as Vector3
	var info: HitInfo = HitInfo.new()
	info.item_id = item.item_id
	info.source = player
	info.point = point
	info.direction = (point - get_shot_origin()).normalized()
	info.non_lethal = rubber
	info.stun_s = item.stun_s if rubber else 0.0
	info.zone = HitInfo.zone_for(person, point, info.direction)
	var factor: float = CombatMath.falloff(item, float(trace["distance"]))
	if item.pellets > 1 and not rubber:
		factor *= clampf(share / 0.4, 0.3, 1.0)
	if int(trace["passed"]) > 0:
		factor *= PENETRATION_DAMAGE
	info.damage_factor = factor
	person.call("take_weapon_hit", info)


func _suppress_near(item: GearItemData, origin: Vector3, end: Vector3, hits: Dictionary) -> void:
	for node: Node in player.get_tree().get_nodes_in_group(&"suspects"):
		var suspect: Node3D = node as Node3D
		if suspect == null or hits.has(suspect) or not suspect.has_method("add_suppression"):
			continue
		var chest: Vector3 = suspect.global_position + Vector3.UP * 1.1
		if Geometry3D.get_closest_point_to_segment(chest, origin, end).distance_to(chest) <= _tuning.near_miss_m:
			suspect.call("add_suppression", item.suppression)


func _check_hinges(item: GearItemData, trace: Dictionary) -> void:
	if item.item_id != GearCatalog.SHOTGUN or float(trace["distance"]) > 4.0:
		return
	var door: LockableDoor = LockableDoor.find_near(player.get_tree(), trace["point"] as Vector3, 1.7)
	if door != null:
		_shot_a_lock = true
		door.apply_shot(player)


func _after_shot(item: GearItemData, origin: Vector3, end: Vector3, rubber: bool, in_danger: bool) -> void:
	shots_fired += 1
	_quick_shots += 1
	_since_shot_s = 0.0
	_cooldown_s = item.fire_interval_s
	_recoil += item.recoil_deg
	_recoil_side += rng.randf_range(-0.35, 0.35) * item.recoil_deg
	_recoil_rate = maxf(item.recoil_deg, 0.5) / maxf(item.recoil_recover_s, 0.05)
	add_shake(clampf(item.recoil_deg * 0.12, 0.05, 0.6))
	var muzzle: Vector3 = rig.get_muzzle() if DisplayServer.get_name() != "headless" else origin
	var fx: CombatFx = CombatFx.get_fx(player)
	if fx != null:
		fx.muzzle_flash(muzzle, end - muzzle, 1.0 if item.recoil_deg < 3.0 else 1.7)
		if not rubber:
			fx.tracer(muzzle, end)
		fx.eject_case(muzzle - (end - muzzle).normalized() * 0.2, player.get_aim_direction_flat().cross(Vector3.UP), item.uses_tube())
	CombatAudio.play_at(player, item.sound_fire, muzzle)
	if item.uses_tube() and item.item_id == GearCatalog.SHOTGUN:
		player.get_tree().create_timer(0.3, false).timeout.connect(func() -> void: CombatAudio.play_ui(player, &"pump", -4.0))
	CombatBus.get_bus().noise_made.emit(origin, item.noise_m, player)
	CombatState.note_shot(player.global_position)
	CombatBus.get_bus().shot_fired.emit(player, in_danger, origin, end, not rubber)
	fired.emit(item.item_id, origin, end, aim_target)


func fire_taser() -> bool:
	var item: GearItemData = loadout.get_current_item()
	scan_aim_for_shot()
	if block_reason != &"":
		_say_blocked(block_reason)
		return false
	if loadout.get_loaded(item.item_id) <= 0:
		CombatAudio.play_ui(player, &"dry_click")
		_cooldown_s = 0.25
		start_reload()
		return false
	loadout.consume_round(item.item_id)
	_cooldown_s = item.fire_interval_s
	var origin: Vector3 = get_shot_origin()
	var target: Node3D = _find_in_cone(origin, aim_point - origin, item.range_m, TASER_CONE_DEG)
	var end: Vector3 = target.global_position + Vector3.UP * 1.1 if target != null else origin + (aim_point - origin).normalized() * item.range_m
	var fx: CombatFx = CombatFx.get_fx(player)
	if fx != null:
		fx.taser_wires(rig.get_muzzle() if DisplayServer.get_name() != "headless" else origin, end)
	CombatAudio.play_at(player, item.sound_fire, origin)
	if target != null and target.has_method("incapacitate"):
		target.call("incapacitate", item.stun_s, item.item_id, player)
	fired.emit(item.item_id, origin, end, target)
	return true


func use_spray() -> bool:
	var item: GearItemData = loadout.get_current_item()
	if not loadout.consume_use(item.item_id):
		CombatAudio.play_ui(player, &"dry_click")
		note.emit("COMBAT_NOTE_EMPTY")
		return false
	_cooldown_s = item.fire_interval_s
	var origin: Vector3 = get_shot_origin()
	var facing: Vector3 = player.get_aim_direction_flat()
	CombatAudio.play_at(player, item.sound_fire, origin)
	var fx: CombatFx = CombatFx.get_fx(player)
	if fx != null:
		for i: int in 4:
			fx.puff(origin + facing * (0.5 + 0.55 * float(i)), facing, Color(0.93, 0.93, 0.9, 0.35), 0.22 + 0.16 * float(i))
	var caught: Node3D = null
	for node: Node in player.get_tree().get_nodes_in_group(&"suspects"):
		var suspect: Node3D = node as Node3D
		if suspect == null or has_given_up(suspect) or not _in_cone(origin, facing, suspect, item.range_m, SPRAY_CONE_DEG):
			continue
		if suspect.has_method("incapacitate"):
			suspect.call("incapacitate", item.stun_s, item.item_id, player)
			caught = suspect
	fired.emit(item.item_id, origin, origin + facing * item.range_m, caught)
	return true


func swing_baton() -> bool:
	var item: GearItemData = loadout.get_current_item()
	_start_state(State.SWINGING, item.fire_interval_s)
	_melee_done = false
	_cooldown_s = item.fire_interval_s
	CombatAudio.play_at(player, item.sound_fire, player.global_position + Vector3.UP * 1.3)
	return true


func _baton_strike() -> void:
	var item: GearItemData = GearCatalog.get_item(GearCatalog.BATON)
	var target: Node3D = _find_in_cone(player.global_position + Vector3.UP, player.get_facing(), item.range_m, BATON_CONE_DEG)
	if target != null and target.has_method("take_baton_hit"):
		CombatAudio.play_at(player, &"baton_hit", target.global_position + Vector3.UP)
		add_shake(0.12)
		target.call("take_baton_hit", player, BATON_HITS_TO_STOP, item.stun_s)
	fired.emit(GearCatalog.BATON, player.global_position, player.global_position + player.get_facing() * item.range_m, target)


func swing_ram() -> bool:
	var item: GearItemData = GearCatalog.get_item(GearCatalog.RAM)
	_start_state(State.RAMMING, item.fire_interval_s)
	_melee_done = false
	_cooldown_s = item.fire_interval_s
	return true


func _ram_strike() -> void:
	var at: Vector3 = player.global_position + player.get_facing() * 1.0
	var door: LockableDoor = LockableDoor.find_near(player.get_tree(), at, GearCatalog.get_item(GearCatalog.RAM).range_m)
	add_shake(0.35)
	if door == null:
		note.emit("COMBAT_NOTE_NO_DOOR")
		return
	door.apply_ram_hit(player)
	fired.emit(GearCatalog.RAM, player.global_position, door.global_position, null)


# --- throwing ------------------------------------------------------------------------------------------------------

## Holds a grenade (or a can, with empty hands): the arc shows where it lands; release_fire() throws.
func begin_throw() -> bool:
	var item: GearItemData = loadout.get_current_item()
	if item.kind == GearItemData.KIND_GRENADE and loadout.get_uses(item.item_id) <= 0:
		note.emit("COMBAT_NOTE_EMPTY")
		return false
	state = State.THROW_AIM
	_update_throw_arc()
	throw_changed.emit(true)
	return true


func _update_throw_arc() -> void:
	var item: GearItemData = loadout.get_current_item()
	if item == null:
		return
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	throw_arc = ThrownItem.predict(space, _throw_origin(), get_throw_velocity())
	var landing: Vector3 = throw_arc[throw_arc.size() - 1]
	throw_block = GrenadeRules.why_not(item.item_id, landing, item.radius_m) if item.kind == GearItemData.KIND_GRENADE else &""


func get_throw_velocity() -> Vector3:
	var item: GearItemData = loadout.get_current_item()
	var hit: Dictionary = _camera_trace(item.range_m)
	var target: Vector3 = hit["point"] as Vector3
	var from: Vector3 = _throw_origin()
	if bool(hit["missed"]):
		target = from + player.get_aim_direction_flat() * item.range_m * 0.7
		target.y = player.global_position.y
	return CombatMath.throw_velocity(from, target)


func throw_now() -> bool:
	if state != State.THROW_AIM:
		return false
	throw_changed.emit(false)
	var item: GearItemData = loadout.get_current_item()
	_update_throw_arc()
	throw_arc = PackedVector3Array()
	if throw_block != &"":
		state = State.READY
		_say_blocked(throw_block)
		return false
	if item.kind == GearItemData.KIND_GRENADE:
		loadout.consume_use(item.item_id)
		loadout.spend_owned(item.item_id)
	ThrownItem.launch(_effects_parent(), item, _throw_origin(), get_throw_velocity(), player)
	CombatAudio.play_ui(player, &"throw")
	_start_state(State.THROWING, 0.45)
	_cooldown_s = item.fire_interval_s
	fired.emit(item.item_id, _throw_origin(), player.global_position, null)
	if item.kind == GearItemData.KIND_GRENADE and loadout.get_uses(item.item_id) <= 0:
		loadout.equip(loadout.previous if loadout.has_item(loadout.previous) and loadout.previous != item.item_id else GearCatalog.HANDS)
	return true


func _throw_origin() -> Vector3:
	return player.global_position + Vector3.UP * (1.5 if not player.crouching else 1.05) + player.get_aim_direction_flat() * 0.35


# --- spikes and first aid -----------------------------------------------------------------------------------------

func start_placing() -> bool:
	if loadout.get_uses(GearCatalog.SPIKES) <= 0:
		note.emit("COMBAT_NOTE_EMPTY")
		return false
	if _placing_spot() == Vector3.INF:
		note.emit("COMBAT_NOTE_NO_ROOM")
		return false
	_start_state(State.PLACING, GearCatalog.get_item(GearCatalog.SPIKES).hold_s)
	return true


func _placing_spot() -> Vector3:
	var at: Vector3 = player.global_position + player.get_facing() * PLACE_REACH_M
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.0, at + Vector3.DOWN * 1.0, Constants.PHYSICS_LAYER_WORLD)
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or (hit["normal"] as Vector3).y < 0.85:
		return Vector3.INF
	return hit["position"] as Vector3


func _finish_placing() -> void:
	state = State.READY
	player.hold_progressed.emit(PlayerController.HIDE_RING)
	var spot: Vector3 = _placing_spot()
	if spot == Vector3.INF or not loadout.consume_use(GearCatalog.SPIKES):
		return
	var strip: SpikeStrip = SpikeStrip.place(_effects_parent(), spot, player.get_facing(), player)
	var vehicles: VehicleWorld = VehicleWorld.find(player.get_tree())
	if vehicles != null and vehicles.spikes != null:
		vehicles.spikes.adopt(strip)
	if loadout.get_uses(GearCatalog.SPIKES) <= 0:
		loadout.equip(GearCatalog.HANDS)


## The first-aid kit on himself (+50 after two seconds). E does the same while he holds the kit.
func start_healing() -> bool:
	if player.health.get_ratio() >= 0.999:
		note.emit("COMBAT_NOTE_HEALTHY")
		return false
	if loadout.get_uses(GearCatalog.FIRST_AID) <= 0:
		note.emit("COMBAT_NOTE_EMPTY")
		return false
	_start_state(State.HEALING, GearCatalog.get_item(GearCatalog.FIRST_AID).hold_s)
	CombatAudio.play_ui(player, &"bandage")
	return true


func _finish_healing() -> void:
	state = State.READY
	player.hold_progressed.emit(PlayerController.HIDE_RING)
	if loadout.consume_use(GearCatalog.FIRST_AID):
		player.health.heal(_tuning.medkit_heal)


# --- reload ---------------------------------------------------------------------------------------------------------

## R: tactical reload (the half-empty magazine goes back on the belt), an empty weapon takes longer, a tube is
## filled round by round. Returns true when a reload began.
func start_reload() -> bool:
	var item: GearItemData = loadout.get_current_item()
	if item == null or item.magazine_size <= 0 or state != State.READY:
		return false
	if loadout.get_loaded(item.item_id) >= loadout.get_magazine_size(item.item_id):
		return false
	if loadout.get_reserve(item.item_id) <= 0:
		note.emit("COMBAT_NOTE_NO_AMMO")
		return false
	_reload_fast = false
	_burst_left = 0
	var seconds: float = item.reload_round_s
	if not item.uses_tube():
		seconds = item.reload_empty_s if loadout.get_loaded(item.item_id) == 0 else item.reload_tactical_s
	_start_state(State.RELOADING, seconds)
	CombatAudio.play_ui(player, item.sound_reload)
	reload_started.emit(item.item_id, seconds)
	return true


## Second press of R: the magazine falls to the ground, much quicker.
func make_reload_fast() -> void:
	var item: GearItemData = loadout.get_current_item()
	if state != State.RELOADING or item == null or item.uses_tube() or _reload_fast or loadout.get_loaded(item.item_id) == 0:
		return
	_reload_fast = true
	var done: float = state_total_s - state_left_s
	state_total_s = item.reload_fast_s
	state_left_s = maxf(0.05, item.reload_fast_s - done)


func _finish_reload_step() -> void:
	var item: GearItemData = loadout.get_current_item()
	state = State.READY
	if item == null:
		return
	if item.uses_tube():
		loadout.load_round(item.item_id)
		if loadout.get_loaded(item.item_id) < loadout.get_magazine_size(item.item_id) and loadout.get_reserve(item.item_id) > 0:
			_start_state(State.RELOADING, item.reload_round_s)
			CombatAudio.play_ui(player, item.sound_reload)
			return
	else:
		var dropped: int = loadout.swap_magazine(item.item_id, _reload_fast)
		if dropped > 0:
			_drop_magazine(item.item_id, dropped)
	reload_finished.emit(item.item_id)


func _drop_magazine(id: StringName, rounds: int) -> void:
	var pickup: Interactable = Interactable.new()
	pickup.name = "DroppedMagazine"
	pickup.kind = Interactable.KIND_USE
	pickup.prompt_key = "COMBAT_PROMPT_TAKE_MAGAZINE"
	pickup.range_m = 1.4
	var mesh: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.028, 0.025, 0.12)
	box.material = GearModelBuilder.get_material()
	mesh.mesh = box
	pickup.add_child(mesh)
	_effects_parent().add_child(pickup)
	pickup.global_position = player.global_position + player.get_facing() * 0.3 + Vector3.UP * 0.03
	CombatAudio.play_at(player, &"weapon_drop", pickup.global_position, -8.0)
	pickup.interaction_completed.connect(func(_actor: Node) -> void:
		if loadout.add_magazine(id, rounds):
			CombatAudio.play_ui(player, &"click")
			pickup.queue_free())
	player.get_tree().create_timer(DROPPED_MAGAZINE_LIFE_S, false).timeout.connect(func() -> void:
		if is_instance_valid(pickup):
			pickup.queue_free())


## Stops a reload, a throw, placing or healing.
func cancel_action() -> void:
	if state == State.THROW_AIM:
		throw_changed.emit(false)
		throw_arc = PackedVector3Array()
	if state == State.PLACING or state == State.HEALING:
		player.hold_progressed.emit(PlayerController.HIDE_RING)
	state = State.READY
	state_left_s = 0.0
	_burst_left = 0


# --- choosing gear ---------------------------------------------------------------------------------------------------

## 1 hands, 2 baton, 3 taser, 4 pistol.
func select_quick(slot: int) -> bool:
	for id: StringName in GearCatalog.IDS:
		if GearCatalog.get_item(id).quick_slot == slot:
			if slot > 1 and not loadout.has_item(id):
				note.emit("COMBAT_NOTE_DONT_HAVE")
				return false
			return select_item(id)
	return false


## Chooses from the gear wheel. The shield goes on the arm (again = off); a weapon that is already in the hand
## changes its mode (single / burst, shells / rubber).
func select_item(id: StringName) -> bool:
	if id == GearCatalog.SHIELD:
		return set_shield(not shield_up)
	if id == loadout.current:
		return loadout.toggle_mode(id) != &""
	cancel_action()
	if not loadout.equip(id):
		return false
	var item: GearItemData = GearCatalog.get_item(id)
	if shield_up and item.slot == GearItemData.SLOT_HAND:
		set_shield(false)
	return true


func set_shield(up: bool) -> bool:
	if up and not loadout.has_item(GearCatalog.SHIELD):
		return false
	shield_up = up
	if up and loadout.get_current_item().slot == GearItemData.SLOT_HAND:
		loadout.equip(GearCatalog.PISTOL if loadout.has_item(GearCatalog.PISTOL) else GearCatalog.HANDS)
	_refresh_rig()
	return true


## Movement factor of gear, shield and aiming.
func get_speed_factor() -> float:
	var factor: float = loadout.get_speed_factor()
	if shield_up:
		factor *= GearCatalog.get_item(GearCatalog.SHIELD).speed_mult
	if aiming:
		factor *= 0.6
	return factor


func _on_current_changed(_id: StringName) -> void:
	cancel_action()
	_refresh_rig()
	CombatAudio.play_ui(player, &"click", -6.0)


func _refresh_rig() -> void:
	if rig == null or loadout == null:
		return
	var item: GearItemData = loadout.get_current_item()
	var model_id: StringName = item.model_id if item != null else &""
	if loadout.current == GearCatalog.PISTOL:
		var light: bool = loadout.is_unlocked(GearCatalog.WEAPON_LIGHT)
		var dot: bool = loadout.is_unlocked(GearCatalog.RED_DOT)
		model_id = &"pistol_full" if light and dot else (&"pistol_light" if light else (&"pistol_dot" if dot else &"pistol"))
	if view_mode == View.BINOCULARS:
		model_id = &"binoculars"
	elif view_mode == View.CAMERA:
		model_id = &"camera"
	# On the ground both hands are on the bandage.
	var down: bool = player.mode == PlayerController.Mode.WOUNDED
	rig.set_hand(&"" if down else model_id)
	rig.set_shield(shield_up and not down)
	rig.set_holster(not loadout.undercover and loadout.belt.has(GearCatalog.PISTOL) and loadout.current != GearCatalog.PISTOL)
	var back: StringName = &""
	if not loadout.undercover:
		for id: StringName in loadout.hand:
			var long_gun: GearItemData = GearCatalog.get_item(id)
			if long_gun.kind == GearItemData.KIND_FIREARM and id != loadout.current:
				back = long_gun.model_id
	rig.set_back(back)


func _update_pose() -> void:
	var model: HumanModel = player.model
	model.aim_pitch_deg = rad_to_deg(player.get_view_angles().y + view_offset.y)
	var kind: int = HumanOverlay.Kind.NONE
	if player.mode == PlayerController.Mode.NORMAL:
		kind = _overlay_kind()
	model.overlay = kind
	if state_total_s > 0.0 and state != State.READY:
		model.overlay_t = 1.0 - clampf(state_left_s / state_total_s, 0.0, 1.0)
	else:
		model.overlay_t = 0.0


func _overlay_kind() -> int:
	if view_mode == View.BINOCULARS:
		return HumanOverlay.Kind.BINOCULARS
	if view_mode == View.CAMERA:
		return HumanOverlay.Kind.CAMERA
	var item: GearItemData = loadout.get_current_item()
	match state:
		State.RELOADING:
			return HumanOverlay.Kind.RELOAD_LONG if item.slot == GearItemData.SLOT_HAND else HumanOverlay.Kind.RELOAD_PISTOL
		State.SWINGING:
			return HumanOverlay.Kind.BATON_SWING
		State.THROW_AIM:
			return HumanOverlay.Kind.THROW_READY
		State.THROWING:
			return HumanOverlay.Kind.THROW
		State.RAMMING:
			return HumanOverlay.Kind.RAM_SWING
		State.PLACING, State.HEALING:
			return HumanOverlay.Kind.WRITE
	var running: bool = player.sprinting
	var just_shot: bool = _since_shot_s < 0.5
	match item.kind:
		GearItemData.KIND_FIREARM, GearItemData.KIND_TASER:
			var long_gun: bool = item.slot == GearItemData.SLOT_HAND
			if player.in_cover and not aiming:
				return HumanOverlay.Kind.BLIND_OVER if just_shot else (HumanOverlay.Kind.READY_LONG if long_gun else HumanOverlay.Kind.COVERED)
			if aiming or just_shot:
				if shield_up:
					return HumanOverlay.Kind.SHIELD_AIM
				return HumanOverlay.Kind.AIM_LONG if long_gun else HumanOverlay.Kind.AIM_PISTOL
			if shield_up:
				return HumanOverlay.Kind.SHIELD
			if running and not long_gun:
				return HumanOverlay.Kind.NONE
			return HumanOverlay.Kind.READY_LONG if long_gun else HumanOverlay.Kind.READY_PISTOL
		GearItemData.KIND_SPRAY:
			if shield_up:
				return HumanOverlay.Kind.SHIELD_AIM if aiming else HumanOverlay.Kind.SHIELD
			return HumanOverlay.Kind.SPRAY if aiming or _cooldown_s > 0.3 else HumanOverlay.Kind.NONE
		GearItemData.KIND_MELEE:
			return HumanOverlay.Kind.BATON_READY if aiming or not running else HumanOverlay.Kind.NONE
		GearItemData.KIND_TOOL:
			if item.item_id == GearCatalog.RAM:
				return HumanOverlay.Kind.RAM
	if shield_up:
		return HumanOverlay.Kind.SHIELD
	if torch_on:
		return HumanOverlay.Kind.TORCH
	return HumanOverlay.Kind.NONE


# --- torch -------------------------------------------------------------------------------------------------------------

## L: the torch (from rank 2), or the light under the pistol's barrel.
func toggle_torch() -> bool:
	if not torch_on and not loadout.has_item(GearCatalog.FLASHLIGHT):
		note.emit("COMBAT_NOTE_DONT_HAVE")
		return false
	set_torch(not torch_on)
	return true


func set_torch(on: bool) -> void:
	torch_on = on
	CombatAudio.play_ui(player, &"click")
	if on and _torch == null:
		var data: GearItemData = GearCatalog.get_item(GearCatalog.FLASHLIGHT)
		_torch = SpotLight3D.new()
		_torch.name = "Torch"
		_torch.top_level = true
		_torch.spot_range = data.range_m
		_torch.spot_angle = 19.0
		_torch.spot_angle_attenuation = 0.7
		_torch.spot_attenuation = 0.8
		_torch.light_energy = 5.0
		_torch.light_color = Color(1.0, 0.96, 0.88)
		_torch.shadow_enabled = false
		_torch.add_to_group(&"player_light")
		player.add_child(_torch)
	if _torch != null:
		_torch.visible = on
	_tick_torch(0.0)


func _tick_torch(delta: float) -> void:
	if not torch_on or _torch == null:
		return
	var facing: Vector3 = player.get_aim_direction() if (aiming or view_mode != View.NONE) else player.get_torch_direction()
	var hand: Vector3 = player.global_position + Vector3.UP * (1.35 if not player.crouching else 0.95) + facing * 0.35
	_torch.global_transform = Transform3D(Basis.looking_at(facing, Vector3.UP), hand)
	_torch_check_s -= delta
	if _torch_check_s > 0.0:
		return
	_torch_check_s = 0.2
	if is_instance_valid(TimeWeather) and TimeWeather.night_factor < 0.3 and not bool(player.get_meta(&"in_dark_room", false)):
		return
	for node: Node in player.get_tree().get_nodes_in_group(&"suspects"):
		var suspect: Node3D = node as Node3D
		if suspect == null or not suspect.has_method("blind") or not _in_cone(hand, facing, suspect, TORCH_BLIND_M, 26.0):
			continue
		var key: int = suspect.get_instance_id()
		if CombatState.now() - float(_torch_blinded.get(key, -100.0)) > TORCH_BLIND_EVERY_S:
			_torch_blinded[key] = CombatState.now()
			suspect.call("blind", GearCatalog.get_item(GearCatalog.FLASHLIGHT).stun_s)


# --- binoculars, evidence camera, marks ------------------------------------------------------------------------------

func toggle_binoculars() -> bool:
	if view_mode == View.BINOCULARS:
		set_view(View.NONE)
		return true
	if loadout.get_binoculars() == &"":
		note.emit("COMBAT_NOTE_BINOCULARS_RANK")
		return false
	if not can_use_hands():
		return false
	set_view(View.BINOCULARS)
	return true


func toggle_camera() -> bool:
	if view_mode == View.CAMERA:
		set_view(View.NONE)
		return true
	if not can_use_hands() or not loadout.has_item(GearCatalog.CAMERA):
		return false
	set_view(View.CAMERA)
	return true


func set_view(new_view: View) -> void:
	if new_view == view_mode:
		return
	if aiming:
		set_aiming(false)
	cancel_action()
	view_mode = new_view
	var item: GearItemData = _view_item()
	zoom = item.zoom_min if item != null else 1.0
	player.on_view_changed(new_view != View.NONE)
	_refresh_rig()
	view_changed.emit(new_view)


## Zoom of the binoculars (x3-x12, Rafi's old ones x4) and the camera (up to x3).
func change_zoom(steps: int) -> void:
	var item: GearItemData = _view_item()
	if item == null:
		return
	zoom = clampf(zoom * pow(1.25, float(steps)), item.zoom_min, item.zoom_max)


func _view_item() -> GearItemData:
	match view_mode:
		View.BINOCULARS:
			return GearCatalog.get_item(loadout.get_binoculars())
		View.CAMERA:
			return GearCatalog.get_item(GearCatalog.CAMERA)
	return null


## T: marks what is in the middle of the picture (ground, building, vehicle, person). Returns the slot or -1.
func place_mark() -> int:
	if player.camera == null:
		return -1
	var reach: float = MARK_RANGE_BINOCULARS_M if view_mode == View.BINOCULARS else MARK_RANGE_M
	var kind: StringName = &"ground"
	var target_id: StringName = &""
	var hit: Dictionary = _camera_trace(reach)
	var at: Vector3 = hit["point"] as Vector3
	var person: Node3D = _find_person_for_mark(reach, at)
	if person != null:
		kind = &"person"
		at = person.global_position
		target_id = _id_of(person)
	elif bool(hit["missed"]):
		return -1
	else:
		var collider: Node = hit["collider"] as Node
		if collider is CollisionObject3D and (collider as CollisionObject3D).collision_layer & Constants.PHYSICS_LAYER_VEHICLES != 0:
			var vehicle: Node = collider if collider is VehicleBody3D or collider.get_parent() == null else (collider.get_parent() if collider is AnimatableBody3D else collider)
			kind = &"vehicle"
			target_id = _id_of(vehicle)
			at = (vehicle as Node3D).global_position if vehicle is Node3D else at
		elif (hit["normal"] as Vector3).y < 0.6:
			kind = &"building"
	var slot: int = RadioSystem.place_mark(at, target_id, kind)
	CombatAudio.play_ui(player, &"click")
	marked.emit(kind, target_id)
	return slot


## People have thin bodies far away: the one closest to the middle of the picture counts.
func _find_person_for_mark(reach: float, wall_point: Vector3) -> Node3D:
	var eye: Vector3 = player.camera.global_position
	var forward: Vector3 = player.get_aim_direction()
	var limit_deg: float = 2.2 / sqrt(maxf(zoom if view_mode != View.NONE else 1.0, 1.0))
	var wall_distance: float = eye.distance_to(wall_point)
	var best: Node3D = null
	for group: StringName in [&"suspects", &"markable"]:
		for node: Node in player.get_tree().get_nodes_in_group(group):
			var person: Node3D = node as Node3D
			if person == null or not person.is_visible_in_tree():
				continue
			var to_person: Vector3 = person.global_position + Vector3.UP * 1.1 - eye
			var distance: float = to_person.length()
			if distance > reach or distance > wall_distance + 1.5:
				continue
			var angle: float = rad_to_deg(forward.angle_to(to_person))
			if angle < limit_deg + rad_to_deg(atan(0.45 / maxf(distance, 0.5))):
				limit_deg = angle
				best = person
	return best


static func _id_of(node: Node) -> StringName:
	if node == null:
		return &""
	var suspect_id: Variant = node.get("suspect_id")
	if suspect_id is StringName and suspect_id != &"":
		return suspect_id as StringName
	if node.has_meta(&"target_id"):
		return StringName(str(node.get_meta(&"target_id")))
	return StringName(node.name)


## Number plate under the crosshair of the police binoculars (up to 150 m), or "".
func read_plate() -> String:
	if view_mode != View.BINOCULARS or loadout.get_binoculars() != GearCatalog.BINOCULARS:
		return ""
	var hit: Dictionary = _camera_trace(PLATE_RANGE_M)
	var node: Node = hit.get("collider") as Node
	while node != null:
		for property: String in ["plate", "plate_text"]:
			var value: Variant = node.get(property)
			if value is String and not (value as String).is_empty():
				return value as String
		if node.has_meta(&"plate"):
			return str(node.get_meta(&"plate"))
		node = node.get_parent()
	return ""


## LMB in the viewfinder. Returns the quality of the best subject (0 = nothing worth keeping).
func take_photo() -> int:
	if view_mode != View.CAMERA or _cooldown_s > 0.0:
		return -1
	_cooldown_s = GearCatalog.get_item(GearCatalog.CAMERA).fire_interval_s
	CombatAudio.play_ui(player, &"shutter")
	var shot: Dictionary = PhotoJudge.judge(player, player.camera, zoom, get_photo_blur())
	var subjects: Array[StringName] = shot["subjects"] as Array[StringName]
	var quality: int = int(shot["quality"])
	_photo_count += 1
	if not subjects.is_empty():
		var id: StringName = StringName("photo_%s_%d_%d" % [subjects[0], TimeWeather.day, TimeWeather.get_minute_of_day() * 100 + _photo_count % 100])
		var entry: Dictionary = EvidenceLog.add_item(id, &"photo", "EVIDENCE_PHOTO", player.global_position,
				{"quality": quality, "subjects": _plain_ids(subjects), "no_lab": true})
		PhotoJudge.save_thumbnail(player, player.camera, entry)
	CombatBus.get_bus().photo_taken.emit(subjects, quality)
	for subject: StringName in shot["good"] as Array[StringName]:
		MissionManager.report_event(&"photo", subject)
	photo_done.emit(subjects, quality)
	return quality


## 0 steady .. 1 shaken: turning and walking blur the picture, crouching helps.
func get_photo_blur() -> float:
	var walking: float = clampf(Vector2(player.velocity.x, player.velocity.z).length() / 2.6, 0.0, 1.0)
	var turning: float = clampf(rad_to_deg(_view_speed) * zoom / 120.0, 0.0, 1.0)
	return clampf(maxf(walking * 0.8, turning) * (0.6 if player.crouching else 1.0), 0.0, 1.0)


# --- forensic mode ------------------------------------------------------------------------------------------------------

## X: looks for traces. The kit comes after mission 0.4.
func toggle_forensic() -> bool:
	if not forensic_on and loadout.get_forensic_kit() == &"":
		note.emit("COMBAT_NOTE_NO_KIT")
		return false
	set_forensic(not forensic_on)
	return true


func set_forensic(on: bool) -> void:
	forensic_on = on
	_forensic_s = 0.0
	_tick_forensic(0.0)
	CombatAudio.play_ui(player, &"ping" if on else &"click")
	forensic_changed.emit(on)


func _tick_forensic(delta: float) -> void:
	_forensic_s -= delta
	if _forensic_s > 0.0:
		return
	_forensic_s = FORENSIC_REFRESH_S if forensic_on else INF
	var uv: bool = loadout.get_forensic_kit() == GearCatalog.FORENSIC_ADVANCED
	var reach: float = GearCatalog.get_item(GearCatalog.FORENSIC_ADVANCED if uv else GearCatalog.FORENSIC_BASIC).radius_m
	for node: Node in player.get_tree().get_nodes_in_group(EvidenceTrace.TRACES_GROUP):
		var trace: EvidenceTrace = node as EvidenceTrace
		if trace != null:
			trace.set_scanning(forensic_on and trace.global_position.distance_to(player.global_position) <= maxf(reach, DifficultyRules.evidence_hint_m()),
					DifficultyRules.evidence_hint_m(), uv)


# --- helpers ------------------------------------------------------------------------------------------------------------

func add_shake(amount: float) -> void:
	shake = clampf(shake + amount, 0.0, 1.5)


func _start_state(new_state: State, seconds: float) -> void:
	state = new_state
	state_total_s = maxf(seconds, 0.01)
	state_left_s = state_total_s


func _say_blocked(reason: StringName) -> void:
	block_reason = reason
	block_sign_s = BLOCK_SIGN_S
	_cooldown_s = 0.2
	_burst_left = 0
	trigger_blocked.emit(reason)
	CombatBus.get_bus().trigger_blocked.emit(reason)


func _find_in_cone(origin: Vector3, direction: Vector3, reach: float, cone_deg: float) -> Node3D:
	var best: Node3D = null
	var best_distance: float = INF
	for node: Node in player.get_tree().get_nodes_in_group(&"suspects"):
		var suspect: Node3D = node as Node3D
		if suspect == null or has_given_up(suspect) or not _in_cone(origin, direction, suspect, reach, cone_deg):
			continue
		var distance: float = suspect.global_position.distance_to(origin)
		if distance < best_distance:
			best_distance = distance
			best = suspect
	return best


## True when [param person] stands within [param reach] inside the cone, with a free line to his chest.
func _in_cone(origin: Vector3, direction: Vector3, person: Node3D, reach: float, cone_deg: float) -> bool:
	if not person.is_visible_in_tree():
		return false
	var to_body: Vector3 = person.global_position + Vector3.UP * 1.0 - origin
	var flat: Vector3 = Vector3(to_body.x, 0.0, to_body.z)
	if flat.length() > reach + 0.3:
		return false
	var aim: Vector3 = Vector3(direction.x, 0.0, direction.z)
	var body_deg: float = rad_to_deg(atan(0.35 / maxf(flat.length(), 0.3)))
	if flat.length() > 0.2 and rad_to_deg(aim.angle_to(flat)) > cone_deg * 0.5 + body_deg:
		return false
	return Ballistics.has_line(player.get_world_3d().direct_space_state, origin, person.global_position + Vector3.UP * 1.0)


func _effects_parent() -> Node:
	return player.get_parent() if player.get_parent() != null else player


static func _plain_ids(ids: Array[StringName]) -> Array:
	var out: Array = []
	for id: StringName in ids:
		out.append(String(id))
	return out


func _is_pad() -> bool:
	return is_instance_valid(GameState) and GameState.last_input_device == Constants.INPUT_DEVICE_PAD


func _pressed(action: StringName) -> bool:
	return InputMap.has_action(action) and Input.is_action_pressed(action)


func _just_pressed(action: StringName) -> bool:
	return InputMap.has_action(action) and Input.is_action_just_pressed(action)
