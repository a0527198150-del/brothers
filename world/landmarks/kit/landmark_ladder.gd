class_name LandmarkLadder
extends Node3D
## A ladder that people climb with E: at the bottom "climb up", at the top "climb down". Origin = foot of the ladder
## on the floor; it leans on what is at -Z (the climber stands at +Z and faces -Z); at the top he steps off toward
## -Z (or [member top_exit]). Anybody can use it: the officer (his start_ladder_climb()), others are
## carried by a tween. The reach checker and AI treat [method get_bottom] / [method get_top] as a link.

signal climbed(actor: Node, up: bool)

const GROUP: StringName = &"landmark_ladders"
const PROMPT_UP: String = "LM_LADDER_UP"
const PROMPT_DOWN: String = "LM_LADDER_DOWN"
const STEP_SOUND: String = "res://audio/sfx/ladder_step.wav"
const STEP_SOUND_S: float = 0.42
const SPEED_MPS: float = 1.6
const STAND_OFF_M: float = 0.45
const RANGE_M: float = 1.3

var height: float = 3.0
## Local point where he stands after climbing up (default: 0.7 m past the edge).
var top_exit: Vector3 = Vector3.INF
## Prompt keys, e.g. for a fire escape or a manhole.
var prompt_up: String = PROMPT_UP
var prompt_down: String = PROMPT_DOWN
var enabled: bool = true:
	set(value):
		enabled = value
		if _low != null:
			_low.enabled = value
			_high.enabled = value

var _low: Interactable
var _high: Interactable


func build() -> void:
	if top_exit == Vector3.INF:
		top_exit = Vector3(0.0, height, -0.7)
	_low = _point("Bottom", Vector3(0.0, 0.8, 0.1), prompt_up)
	_high = _point("Top", top_exit + Vector3(0.0, 0.8, 0.0), prompt_down)
	_low.interaction_completed.connect(func(actor: Node) -> void: climb(actor, true))
	_high.interaction_completed.connect(func(actor: Node) -> void: climb(actor, false))
	_low.enabled = enabled
	_high.enabled = enabled


func _ready() -> void:
	add_to_group(GROUP)


func _point(node_name: String, at: Vector3, key: String) -> Interactable:
	var item: Interactable = Interactable.new()
	item.name = node_name
	item.kind = Interactable.KIND_USE
	item.prompt_key = key
	item.range_m = RANGE_M
	item.height_reach_m = 1.3
	item.position = at
	item.target = self
	add_child(item)
	return item


## World point on the floor in front of the ladder.
func get_bottom() -> Vector3:
	return global_transform * Vector3(0.0, 0.0, STAND_OFF_M)


## World point where he stands at the top.
func get_top() -> Vector3:
	return global_transform * top_exit


## Takes [param actor] up or down. Returns false when he is busy.
func climb(actor: Node, up: bool) -> bool:
	var who: Node3D = actor as Node3D
	if who == null or not enabled:
		return false
	var rung_low: Vector3 = global_transform * Vector3(0.0, 0.05, STAND_OFF_M)
	var rung_high: Vector3 = global_transform * Vector3(0.0, height + 0.05, STAND_OFF_M)
	var exit: Vector3 = get_top() + Vector3.UP * 0.05
	var climb_s: float = height / SPEED_MPS
	var step_s: float = 0.45
	var yaw: float = global_rotation.y
	_step_sounds(climb_s, up)
	if KitServices.is_player(who):
		who.call(&"set_facing_yaw", yaw)
		var started: bool = who.call(&"start_ladder_climb", rung_high, exit, climb_s + step_s, climb_s / (climb_s + step_s)) if up \
				else who.call(&"start_ladder_climb", rung_high, rung_low, climb_s + step_s, step_s / (climb_s + step_s))
		if started:
			climbed.emit(actor, up)
		return started
	who.set_physics_process(false)
	var tween: Tween = who.create_tween()
	tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	tween.tween_property(who, ^"global_position", rung_low if up else rung_high, step_s)
	tween.tween_property(who, ^"global_position", rung_high if up else rung_low, climb_s)
	if up:
		tween.tween_property(who, ^"global_position", exit, step_s)
	tween.tween_callback(who.set_physics_process.bind(true))
	climbed.emit(actor, up)
	return true


## A tap on the rungs about twice a second while somebody climbs.
func _step_sounds(climb_s: float, up: bool) -> void:
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var n: int = maxi(2, int(climb_s / STEP_SOUND_S))
	var tween: Tween = create_tween()
	for k: int in n:
		var f: float = float(k) / float(n)
		var at: Vector3 = global_transform * Vector3(0.0, height * (f if up else 1.0 - f), STAND_OFF_M)
		tween.tween_callback(KitServices.play_at.bind(self, STEP_SOUND, at, 18.0, -6.0))
		tween.tween_interval(STEP_SOUND_S)
