class_name StormEffects
extends Node
## Lightning and thunder while TimeWeather is in a storm: a flash of the whole sky (WorldEnvironmentRig.flash) every
## 6-18 seconds, over the sea twice as often as elsewhere, and the thunder later by the distance (343 m/s).

signal lightning_struck(world_position: Vector3, distance_m: float)

const PAUSE_S: Vector2 = Vector2(6.0, 18.0)
const SOUND_MPS: float = 343.0
const NEAR_M: float = 900.0
const RANGE_M: Vector2 = Vector2(250.0, 3200.0)
const SEA_SHARE: float = 0.65
const NEAR_PATH: String = "res://audio/sfx/thunder_near.wav"
const FAR_PATH: String = "res://audio/sfx/thunder_far.wav"
const MIN_STORM: float = 0.6

var rig: WorldEnvironmentRig = null
## Where the listener is (GameWorld sets the player).
var listener: Callable = Callable()

var _timer: float = 5.0
var _pending: Array[Vector2] = []    # (seconds left, distance)
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _near: AudioStreamPlayer
var _far: AudioStreamPlayer


func _ready() -> void:
	name = "Storm"
	_rng.randomize()
	_near = _player(NEAR_PATH)
	_far = _player(FAR_PATH)


func _player(path: String) -> AudioStreamPlayer:
	var p: AudioStreamPlayer = AudioStreamPlayer.new()
	p.stream = load(path) as AudioStream
	p.bus = &"Ambience"
	add_child(p)
	return p


func _process(delta: float) -> void:
	for i: int in range(_pending.size() - 1, -1, -1):
		_pending[i].x -= delta
		if _pending[i].x <= 0.0:
			_thunder(_pending[i].y)
			_pending.remove_at(i)
	if TimeWeather.storm_amount < MIN_STORM:
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = _rng.randf_range(PAUSE_S.x, PAUSE_S.y)
		strike()


## One flash of lightning now.
func strike() -> void:
	var at: Vector3 = listener.call() if listener.is_valid() else Vector3.ZERO
	var d: float = lerpf(RANGE_M.x, RANGE_M.y, pow(_rng.randf(), 1.3))
	var angle: float = _rng.randf_range(PI * 0.6, PI * 1.4) if _rng.randf() < SEA_SHARE else _rng.randf() * TAU
	var p: Vector3 = at + Vector3(cos(angle), 0.0, sin(angle)) * d
	if rig != null:
		rig.flash(clampf(1.25 - d / RANGE_M.y, 0.25, 1.0))
	_pending.append(Vector2(d / SOUND_MPS, d))
	lightning_struck.emit(p, d)


func _thunder(distance: float) -> void:
	var p: AudioStreamPlayer = _near if distance < NEAR_M else _far
	p.volume_db = lerpf(0.0, -14.0, clampf(distance / RANGE_M.y, 0.0, 1.0))
	p.pitch_scale = _rng.randf_range(0.9, 1.1)
	p.play()
