class_name RunawayWagon
extends Node3D
## A freight car that broke loose and rolls downhill (side mission of the industrial area). It rolls by gravity
## along the track; one can catch it on its ladder or run alongside, and hold E at the hand-brake wheel to stop it.
## The level crossing ahead must be closed by hand first (LevelCrossing.hold).

signal rolling
signal braking(ratio: float)
signal wagon_stopped(at_s: float)
## It reached [param crossing] while the road was still open (nobody is hurt; the mission loses its bonus).
signal crossed_open_road(crossing: LevelCrossing)
signal reached_end

var track: RailTrack = null
var car: RailCar = null
var wheel: Interactable = null
var speed: float = 0.0
var direction: float = 1.0
var brake: float = 0.0
var released: bool = false
var is_stopped: bool = false
## Slope helps it along at least this much (the plan's track is flat in places), m/s².
var pull: float = 0.055
var crossings: Array[LevelCrossing] = []
var audio: SpecialAudio = null
var _s: float = 0.0


## Puts a loose car on [param on] at [param s]; it stands until [method let_go].
static func create(on: RailTrack, s: float, dir: float = 1.0, kind: StringName = RailCarBuilder.BOX) -> RunawayWagon:
	var w: RunawayWagon = RunawayWagon.new()
	w.name = "RunawayWagon"
	w.track = on
	w._s = s
	w.direction = dir
	w.car = RailCar.create(kind, 0, 0)
	w.car.track = on
	w.car.facing = dir
	return w


func _ready() -> void:
	process_physics_priority = -60
	add_child(car)
	wheel = Interactable.new()
	wheel.name = "HandBrake"
	wheel.kind = Interactable.KIND_USE
	wheel.prompt_key = "RAIL_PROMPT_HANDBRAKE"
	wheel.hold_seconds = RailNumbers.HAND_BRAKE_HOLD_S
	wheel.range_m = 2.3
	# The wheel stands at the front end; reachable from the roof edge above it and from the step at the corner.
	wheel.position = Vector3(-0.7, car.get_roof_height(), car.get_length() * 0.5 - 0.7)
	wheel.interaction_progressed.connect(_on_wheel_turned)
	wheel.interaction_completed.connect(func(_a: Node) -> void: set_brake(1.0))
	car.add_child(wheel)
	audio = SpecialAudio.new()
	car.add_child(audio)
	audio.add_sound(&"roll", "freight_roll", Constants.BUS_VEHICLES, 14.0, 240.0, 0.0)
	audio.add_sound(&"squeal", "rail_squeal", Constants.BUS_VEHICLES, 14.0, 240.0, -3.0)
	audio.add_sound(&"wheel", "handbrake_wheel", Constants.BUS_SFX, 6.0, 60.0, 0.0)
	audio.add_sound(&"clank", "coupling_clank", Constants.BUS_VEHICLES, 14.0, 260.0, 0.0)
	car.place(_s, 0.0)


func let_go() -> void:
	released = true
	audio.play(&"clank")
	rolling.emit()


## Turns the wheel: 0 = off, 1 = full.
func set_brake(ratio: float) -> void:
	brake = clampf(maxf(brake, ratio), 0.0, 1.0)
	braking.emit(brake)


func _on_wheel_turned(ratio: float) -> void:
	if int(ratio * 6.0) != int(brake * 6.0):
		audio.play(&"wheel")
	set_brake(ratio * 0.9)


func get_s() -> float:
	return _s


## Seconds until it reaches [param s] at the present speed (INF when it stands or has passed).
func get_eta_s(s: float) -> float:
	var d: float = (s - _s) * direction
	return d / speed if speed > 0.05 and d > 0.0 else INF


func _physics_process(delta: float) -> void:
	if not released or is_stopped:
		car.place(_s, 0.0)
		return
	var slope: float = -track.tangent(_s).y * direction
	var a: float = RailNumbers.RUNAWAY_GRAVITY * (slope - RailNumbers.RUNAWAY_FRICTION) + pull - RailNumbers.RUNAWAY_BRAKE_MPS2 * brake
	speed = clampf(speed + a * delta, 0.0, RailNumbers.RUNAWAY_MAX_MPS)
	var before: float = _s
	_s += direction * speed * delta
	for c: LevelCrossing in crossings:
		if (c.s - before) * direction > 0.0 and (c.s - _s) * direction <= 0.0 and not c.is_closed():
			crossed_open_road.emit(c)
	car.place(_s, speed * direction)
	audio.set_loop(&"roll", clampf(speed / 5.0, 0.0, 1.0), 0.7 + speed * 0.05)
	audio.set_loop(&"squeal", brake * clampf(speed / 2.0, 0.0, 1.0))
	if brake > 0.3 and speed <= 0.02:
		is_stopped = true
		speed = 0.0
		audio.play(&"clank", 0.8)
		wagon_stopped.emit(_s)
	elif _s <= 8.0 or _s >= track.length - 8.0:
		is_stopped = true
		speed = 0.0
		reached_end.emit()
