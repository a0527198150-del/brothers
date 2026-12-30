class_name SkillGauge
extends Control
## A short timing task: a needle runs over a scale and the player stops it in the green part. Used by the mugshot
## (sharpness) and the fingerprints (how long the finger rolls).

signal stopped(quality: float)

const HEIGHT: float = 46.0

## The green part, 0..1.
var good_from: float = 0.6
var good_to: float = 0.75
## Needle travel per second.
var speed: float = 0.7
## True = the needle runs there and back; false = it runs once, only while held.
var ping_pong: bool = true
var value: float = 0.0
var running: bool = false
var held: bool = false
var _direction: float = 1.0


func _init() -> void:
	custom_minimum_size = Vector2(320.0, HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Starts over.
func start() -> void:
	value = 0.0
	_direction = 1.0
	running = true
	held = false
	queue_redraw()


## One step in real seconds.
func advance(delta: float) -> void:
	if not running or (not ping_pong and not held):
		return
	value += speed * delta * _direction
	if ping_pong and (value >= 1.0 or value <= 0.0):
		value = clampf(value, 0.0, 1.0)
		_direction = -_direction
	elif not ping_pong and value >= 1.0:
		value = 1.0
		stop()
		return
	queue_redraw()


## Stops the needle. Returns the quality: 1 in the green part, less the farther away it is.
func stop() -> float:
	if not running:
		return 0.0
	running = false
	var distance: float = maxf(maxf(good_from - value, value - good_to), 0.0)
	var quality: float = clampf(1.0 - distance / 0.35, 0.0, 1.0)
	queue_redraw()
	stopped.emit(quality)
	return quality


func _draw() -> void:
	var bar: Rect2 = Rect2(0.0, size.y * 0.3, size.x, size.y * 0.4)
	draw_rect(bar, Color(0.1, 0.12, 0.17))
	var near: float = 0.12
	draw_rect(Rect2((good_from - near) * size.x, bar.position.y, (good_to - good_from + near * 2.0) * size.x, bar.size.y), TabletKit.WARN.darkened(0.35))
	draw_rect(Rect2(good_from * size.x, bar.position.y, (good_to - good_from) * size.x, bar.size.y), TabletKit.GOOD)
	draw_rect(bar, Color(0.4, 0.45, 0.55), false, 1.5)
	var x: float = clampf(value, 0.0, 1.0) * size.x
	draw_line(Vector2(x, 2.0), Vector2(x, size.y - 2.0), TabletKit.OFF_WHITE, 4.0)
	draw_circle(Vector2(x, 6.0), 6.0, TabletKit.GOLD)
