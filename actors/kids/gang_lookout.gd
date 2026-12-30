class_name GangLookout
extends Node3D
## A gang lookout boy (10-13) on a street corner (partA): he watches the street, and when a police car
## comes near (a node in the group "police_vehicle" or [member watch_targets], within
## LifeTuning.lookout_alert_range_m) he whistles (actors/kids/whistle.wav) and runs away from it, then
## disappears; he comes back to his post after lookout_return_s when no police is near. He is a child:
## ArrestableComponent with is_child = true (never tackled, never cuffed), group "kids", and nobody may
## shoot while he is in the line of fire (the weapon code checks the group). Only on the street while
## kids are outside (TimeWeather, never after 19:30). Origin = his post, on the ground; he faces -Z.

signal whistled(world_position: Vector3)
signal fled
signal returned_to_post

enum State { WATCH, ALERT, RUN, AWAY }

const WHISTLE_PATH: String = "res://actors/kids/whistle.wav"
const ALERT_S: float = 0.5
const LOOK_AROUND_S: float = 3.0

@export var tuning: LifeTuning
@export var look_seed: int = 11
## Ready-made boys to pick from (StreetLooks.boys()); empty = a new random one.
var look_pool: Array[HumanLook] = []
## Where he runs (local direction); zero = straight away from the police car.
@export var flee_direction: Vector3 = Vector3.ZERO
## Game hour for the kids rule; < 0 = TimeWeather.hour.
@export var hour_override: float = -1.0

var state: int = State.WATCH
var model: HumanModel = null
var arrest: ArrestableComponent = null
var watch_targets: Array[Node3D] = []

var _whistle: AudioStreamPlayer3D = null
var _timer: float = 0.0
var _check_timer: float = 0.0
var _run_dir: Vector3 = Vector3.FORWARD
var _run_left_m: float = 0.0
var _look_timer: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _t() -> LifeTuning:
	if tuning == null:
		tuning = LifeTuning.get_default()
	return tuning


func _ready() -> void:
	add_to_group(&"kids")
	_rng.seed = look_seed
	model = HumanModel.new()
	model.name = "Boy"
	model.look = look_pool[_rng.randi() % look_pool.size()] if not look_pool.is_empty() else HumanLook.random_boy(_rng)
	model.add_to_group(&"kids")
	add_child(model)
	arrest = ArrestableComponent.new()
	arrest.name = "Arrestable"
	arrest.is_child = true
	arrest.body = model
	model.add_child(arrest)
	_whistle = AudioStreamPlayer3D.new()
	_whistle.name = "Whistle"
	_whistle.stream = load(WHISTLE_PATH) as AudioStream
	_whistle.bus = &"SFX"
	_whistle.unit_size = 12.0
	model.add_child(_whistle)
	_update_presence()


func _process(delta: float) -> void:
	update_lookout(delta)


## True while kids may be outside (07:00-19:30, CLAUDE.md §7.2).
func kids_allowed() -> bool:
	var h: float = hour_override if hour_override >= 0.0 else TimeWeather.hour
	return h >= Constants.KIDS_FIRST_HOUR and h < Constants.KIDS_CURFEW_HOUR


## True while he stands at his post or runs (visible on the street).
func is_on_street() -> bool:
	return model != null and model.visible


## Advances him by [param delta] seconds (tests call it directly).
func update_lookout(delta: float) -> void:
	var t: LifeTuning = _t()
	match state:
		State.WATCH:
			_update_presence()
			if not model.visible:
				return
			_look_timer -= delta
			if _look_timer <= 0.0:
				_look_timer = LOOK_AROUND_S + _rng.randf() * 2.0
				model.rotation.y = _rng.randf_range(-1.2, 1.2)
			_check_timer -= delta
			if _check_timer <= 0.0:
				_check_timer = t.lookout_check_s
				if CombatState.is_combat_near(global_position):
					_run_from(CombatState.combat_center)
					return
				var police: Node3D = _nearest_police()
				if police != null:
					_alert(police)
		State.ALERT:
			_timer -= delta
			if _timer <= 0.0:
				state = State.RUN
				model.set_pose(HumanModel.Pose.LOCOMOTION)
		State.RUN:
			var step_len: float = t.lookout_run_speed_mps * delta
			model.position += _run_dir * step_len
			model.move_speed = t.lookout_run_speed_mps
			_run_left_m -= step_len
			if _run_left_m <= 0.0:
				state = State.AWAY
				model.visible = false
				model.move_speed = 0.0
				_timer = t.lookout_return_s
				fled.emit()
		State.AWAY:
			_timer -= delta
			if _timer <= 0.0 and kids_allowed() and _nearest_police() == null and not CombatState.is_combat_near(global_position):
				state = State.WATCH
				model.position = Vector3.ZERO
				model.visible = true
				returned_to_post.emit()


func _update_presence() -> void:
	var allowed: bool = kids_allowed()
	if model.visible != allowed:
		model.visible = allowed
		model.position = Vector3.ZERO


func _alert(police: Node3D) -> void:
	_run_from(police.global_position)


func _run_from(danger: Vector3) -> void:
	state = State.ALERT
	_timer = ALERT_S
	var away: Vector3 = global_position - danger
	away.y = 0.0
	if flee_direction != Vector3.ZERO:
		away = global_transform.basis * flee_direction
	_run_dir = to_local(global_position + away.normalized()) if away.length_squared() > 0.001 else Vector3.FORWARD
	_run_dir.y = 0.0
	_run_dir = _run_dir.normalized()
	_run_left_m = _t().lookout_run_distance_m
	model.rotation.y = atan2(-_run_dir.x, -_run_dir.z)
	model.set_pose(HumanModel.Pose.SHOUT)
	if _whistle != null and _whistle.is_inside_tree():
		_whistle.play()
	whistled.emit(model.global_position)


func _nearest_police() -> Node3D:
	var r: float = _t().lookout_alert_range_m
	var best: Node3D = null
	var best_d: float = r
	var candidates: Array[Node3D] = watch_targets.duplicate()
	if is_inside_tree():
		for n: Node in get_tree().get_nodes_in_group(&"police_vehicle"):
			if n is Node3D and not candidates.has(n):
				candidates.append(n as Node3D)
	for c: Node3D in candidates:
		if not is_instance_valid(c) or not c.is_inside_tree():
			continue
		var d: float = c.global_position.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = c
	return best
