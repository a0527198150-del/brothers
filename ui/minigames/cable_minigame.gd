class_name CableMinigame
extends Minigame
## The power panel (partC 0.4): coloured cables hang on the right, sockets of the same colours (each with its own sign,
## so colours alone are never needed) on the left. Pick a cable, then its socket. A wrong socket sparks and the cable
## falls back. Mouse: click cable, click socket. Keys: left / right choose, E takes / plugs. settings: cables (3-6), seed.

const COLORS: Array[Color] = [Color(0.86, 0.22, 0.18), Color(0.95, 0.76, 0.18), Color(0.24, 0.5, 0.92), Color(0.3, 0.75, 0.38),
	Color(0.92, 0.94, 0.96), Color(0.9, 0.5, 0.15)]
const ROW_M: float = 62.0
const PLUG_R: float = 20.0
const CABLE_WIDTH: float = 11.0
const SPARK_S: float = 0.45

var cables: int = 4
## Colour order of the sockets (top to bottom) and which cable (row) is plugged in each: -1 = none.
var sockets: Array[int] = []
var plugged: Array[int] = []
## Cable in the hand (-1 = none) and the row the keys point at.
var held: int = -1
var cursor: int = 0

var _order: Array[int] = []
var _spark_s: float = 0.0
var _spark_at: Vector2 = Vector2.ZERO
var _mouse: Vector2 = Vector2.ZERO


func _build(settings: Dictionary) -> void:
	title_key = "MINIGAME_CABLE_TITLE"
	help_key = "MINIGAME_CABLE_HELP"
	cables = clampi(int(settings.get("cables", cables)), 2, COLORS.size())
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = int(settings.get("seed", 7))
	for i: int in cables:
		_order.append(i)
		sockets.append(i)
		plugged.append(-1)
	_shuffle(_order, rng)
	_shuffle(sockets, rng)
	board.draw.connect(_draw_board)


static func _shuffle(list: Array[int], rng: RandomNumberGenerator) -> void:
	for i: int in range(list.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var kept: int = list[i]
		list[i] = list[j]
		list[j] = kept


func _cable_at(row: int) -> Vector2:
	return Vector2(board.size.x - 120.0, 30.0 + float(row) * ROW_M)


func _socket_at(row: int) -> Vector2:
	return Vector2(120.0, 30.0 + float(row) * ROW_M)


func _tick(delta: float) -> void:
	_spark_s = maxf(0.0, _spark_s - delta)


func _game_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse = board.get_local_mouse_position()
	elif event is InputEventMouseButton and event.is_pressed() and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_mouse = board.get_local_mouse_position()
		for row: int in cables:
			if held < 0 and _mouse.distance_to(_cable_at(row)) < PLUG_R * 1.8:
				choose(row)
				return
			if held >= 0 and _mouse.distance_to(_socket_at(row)) < PLUG_R * 1.8:
				choose(row)
				return
	elif event.is_action_pressed(&"move_forward"):
		move(-1)
	elif event.is_action_pressed(&"move_back"):
		move(1)


func move(direction: int) -> void:
	cursor = posmod(cursor + direction, cables)


func press() -> void:
	choose(cursor)


## With an empty hand: takes the cable of this row. With a cable: plugs it into the socket of this row.
func choose(index: int) -> void:
	if is_won or index < 0 or index >= cables:
		return
	cursor = index
	if held < 0:
		if not plugged.has(_order[index]):
			held = index
		return
	if plugged[index] >= 0:
		return
	if sockets[index] != _order[held]:
		_spark_s = SPARK_S
		_spark_at = _socket_at(index)
		held = -1
		set_status("MINIGAME_CABLE_WRONG", false)
		return
	plugged[index] = _order[held]
	held = -1
	set_status("MINIGAME_CABLE_RIGHT")
	if not plugged.has(-1):
		win()


func solve_step() -> bool:
	if is_won:
		return false
	if held < 0:
		for row: int in cables:
			if not plugged.has(_order[row]):
				choose(row)
				return true
		return false
	choose(sockets.find(_order[held]))
	return true


func _draw_board() -> void:
	board.draw_rect(Rect2(20.0, -14.0, 200.0, float(cables) * ROW_M + 18.0), Color(0.2, 0.22, 0.24))
	board.draw_rect(Rect2(20.0, -14.0, 200.0, float(cables) * ROW_M + 18.0), Color(0.4, 0.43, 0.46), false, 3.0)
	for row: int in cables:
		var at: Vector2 = _socket_at(row)
		var color: Color = COLORS[sockets[row]]
		board.draw_circle(at, PLUG_R + 6.0, Color(0.08, 0.09, 0.1))
		board.draw_arc(at, PLUG_R + 6.0, 0.0, TAU, 24, color, 4.0)
		_draw_sign(at + Vector2(-58.0, 0.0), sockets[row], color)
		var lamp: Color = GOOD_COLOR if plugged[row] >= 0 else Color(0.3, 0.1, 0.09)
		board.draw_circle(at + Vector2(58.0, 0.0), 8.0, lamp)
		if held >= 0 and cursor == row:
			board.draw_arc(at, PLUG_R + 12.0, 0.0, TAU, 24, TEXT_COLOR, 2.0)
	for row: int in cables:
		var color_id: int = _order[row]
		var color: Color = COLORS[color_id]
		var from: Vector2 = Vector2(board.size.x + 24.0, _cable_at(row).y - 14.0)
		var to: Vector2 = _cable_at(row)
		var socket_row: int = plugged.find(color_id)
		if socket_row >= 0:
			to = _socket_at(socket_row)
		elif held == row:
			to = _mouse if _mouse != Vector2.ZERO else _socket_at(cursor) + Vector2(90.0, 0.0)
		_draw_cable(from, to, color)
		board.draw_circle(to, PLUG_R, color)
		board.draw_circle(to, PLUG_R * 0.55, color.darkened(0.45))
		if socket_row < 0 and held != row:
			_draw_sign(to, color_id, Color.WHITE)
			if held < 0 and cursor == row:
				board.draw_arc(to, PLUG_R + 7.0, 0.0, TAU, 24, TEXT_COLOR, 2.0)
	if _spark_s > 0.0:
		for i: int in 9:
			var angle: float = TAU * float(i) / 9.0 + _spark_s * 20.0
			var way: Vector2 = Vector2(cos(angle), sin(angle))
			board.draw_line(_spark_at + way * 14.0, _spark_at + way * (30.0 + 16.0 * sin(_spark_s * 40.0 + i)), Color(1.0, 0.9, 0.5), 3.0)


## A sign per colour: triangle, square, circle, cross, diamond, bars.
func _draw_sign(at: Vector2, color_id: int, color: Color) -> void:
	match color_id:
		0:
			board.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -9), at + Vector2(9, 8), at + Vector2(-9, 8)]), color)
		1:
			board.draw_rect(Rect2(at - Vector2(8, 8), Vector2(16, 16)), color)
		2:
			board.draw_circle(at, 9.0, color)
		3:
			board.draw_line(at + Vector2(-9, 0), at + Vector2(9, 0), color, 5.0)
			board.draw_line(at + Vector2(0, -9), at + Vector2(0, 9), color, 5.0)
		4:
			board.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -10), at + Vector2(10, 0), at + Vector2(0, 10), at + Vector2(-10, 0)]), color)
		_:
			for i: int in 3:
				board.draw_line(at + Vector2(-8 + i * 8, -9), at + Vector2(-8 + i * 8, 9), color, 4.0)


func _draw_cable(from: Vector2, to: Vector2, color: Color) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	var sag: float = 26.0 + from.distance_to(to) * 0.1
	for i: int in 19:
		var t: float = float(i) / 18.0
		points.append(from.lerp(to, t) + Vector2(0.0, sin(t * PI) * sag))
	board.draw_polyline(points, color.darkened(0.55), CABLE_WIDTH + 4.0, true)
	board.draw_polyline(points, color, CABLE_WIDTH, true)
