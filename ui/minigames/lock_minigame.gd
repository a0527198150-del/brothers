class_name LockMinigame
extends Minigame
## Picking a lock (partC 0.3): a needle sweeps over each pin; press E while it is in the green gap and the pin is set.
## A miss drops the last pin that was set. settings: pins (3-6), speed (sweeps per second), gap (share of the width).

const PIN_WIDTH: float = 84.0
const PIN_GAP: float = 30.0
const PIN_HEIGHT: float = 190.0
const CYLINDER_COLOR: Color = Color(0.72, 0.6, 0.32)
const PIN_COLOR: Color = Color(0.68, 0.72, 0.78)
const NEEDLE_COLOR: Color = Color(0.95, 0.97, 1.0)

var pins: int = 4
var speed: float = 0.62
var gap: float = 0.2
## Pin that is being set now.
var current: int = 0
## 0-1 position of the needle over the pin's bar.
var needle: float = 0.0

var _targets: Array[float] = []
var _phase: float = 0.0
var _flash_s: float = 0.0


func _build(settings: Dictionary) -> void:
	title_key = "MINIGAME_LOCK_TITLE"
	help_key = "MINIGAME_LOCK_HELP"
	pins = clampi(int(settings.get("pins", pins)), 2, 6)
	speed = float(settings.get("speed", speed))
	gap = clampf(float(settings.get("gap", gap)), 0.08, 0.5)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(settings.get("seed", Time.get_ticks_usec()))
	for i: int in pins:
		_targets.append(rng.randf_range(0.18, 0.82))
	board.draw.connect(_draw_board)


func _tick(delta: float) -> void:
	_phase += delta * speed * (1.0 + 0.12 * float(current))
	needle = 0.5 - 0.5 * cos(_phase * TAU * 0.5)
	_flash_s = maxf(0.0, _flash_s - delta)


## True while E would set the pin.
func is_in_gap() -> bool:
	return absf(needle - _targets[current]) <= gap * 0.5


func press() -> void:
	if is_won or _flash_s > 0.0:
		return
	if is_in_gap():
		current += 1
		if current >= pins:
			current = pins - 1
			win()
			current = pins
		else:
			set_status("MINIGAME_LOCK_PIN")
		return
	current = maxi(current - 1, 0)
	_flash_s = 0.35
	set_status("MINIGAME_LOCK_MISS", false)


func solve_step() -> bool:
	if is_won or not is_in_gap() or absf(needle - _targets[current]) > gap * 0.35:
		return false
	press()
	return true


func _draw_board() -> void:
	var width: float = float(pins) * PIN_WIDTH + float(pins - 1) * PIN_GAP
	var left: float = (board.size.x - width) * 0.5
	var top: float = 40.0
	board.draw_rect(Rect2(left - 40.0, top - 24.0, width + 80.0, PIN_HEIGHT + 70.0), CYLINDER_COLOR.darkened(0.62))
	board.draw_rect(Rect2(left - 40.0, top + PIN_HEIGHT + 12.0, width + 80.0, 34.0), CYLINDER_COLOR.darkened(0.25))
	for i: int in pins:
		var x: float = left + float(i) * (PIN_WIDTH + PIN_GAP)
		var is_set: bool = i < current
		var slot: Rect2 = Rect2(x, top, PIN_WIDTH, PIN_HEIGHT)
		board.draw_rect(slot, Color(0.03, 0.035, 0.05))
		var lift: float = 58.0 if is_set else (10.0 * sin(_phase * 9.0) if i == current else 0.0)
		board.draw_rect(Rect2(x + 26.0, top + 92.0 - lift, PIN_WIDTH - 52.0, PIN_HEIGHT - 92.0), PIN_COLOR if not is_set else GOOD_COLOR)
		for ring: int in 4:
			board.draw_line(Vector2(x + 28.0, top + 14.0 + float(ring) * 9.0 - lift * 0.2), Vector2(x + PIN_WIDTH - 28.0, top + 18.0 + float(ring) * 9.0 - lift * 0.2), PIN_COLOR.darkened(0.3), 3.0)
		if i == current and not is_won:
			var bar: Rect2 = Rect2(x - 6.0, top + PIN_HEIGHT + 70.0, PIN_WIDTH + 12.0, 26.0)
			board.draw_rect(bar, Color(0.16, 0.18, 0.22))
			var target_x: float = bar.position.x + bar.size.x * (_targets[i] - gap * 0.5)
			board.draw_rect(Rect2(target_x, bar.position.y, bar.size.x * gap, bar.size.y), BAD_COLOR if _flash_s > 0.0 else GOOD_COLOR)
			var needle_x: float = bar.position.x + bar.size.x * needle
			board.draw_line(Vector2(needle_x, bar.position.y - 12.0), Vector2(needle_x, bar.end.y + 6.0), NEEDLE_COLOR, 4.0)
	# The pick.
	var tip: Vector2 = Vector2(left + float(mini(current, pins - 1)) * (PIN_WIDTH + PIN_GAP) + PIN_WIDTH * 0.5, top + PIN_HEIGHT + 8.0)
	board.draw_line(Vector2(tip.x - 420.0, tip.y + 24.0), tip + Vector2(0.0, 10.0), Color(0.82, 0.85, 0.9), 6.0)
	board.draw_line(tip + Vector2(0.0, 12.0), tip, Color(0.82, 0.85, 0.9), 6.0)
