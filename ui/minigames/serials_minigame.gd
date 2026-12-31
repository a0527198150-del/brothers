class_name SerialsMinigame
extends Minigame
## Stolen things on a shelf (partC 1.5): every thing has a number, and the list of complaints has numbers too. Pick a
## thing whose number stands on the list; some numbers only look alike. A wrong one makes the dealer look over. When
## enough were found one may stop (Esc = give the signal), all of them is the bonus. Every find is the mission event
## "item_matched" with the thing's id; "dealer_suspects" when he has had enough of the looking.
## settings: items (Array of {id, kind, serial, listed, name, owner}), enough.

const COLS: int = 5
const CARD: Vector2 = Vector2(88.0, 150.0)
const CARD_GAP: Vector2 = Vector2(6.0, 14.0)
const LIST_X: float = 496.0
const LIST_ROW: float = 50.0
const WRONG_SUSPICION: float = 0.3
const SUSPICION_PER_S: float = 0.006
const CALMS_DOWN_TO: float = 0.45
const SHAKE_S: float = 0.4
const CARD_COLOR: Color = Color(0.13, 0.12, 0.11)
const WOOD: Color = Color(0.34, 0.22, 0.13)
const METAL: Color = Color(0.72, 0.74, 0.78)
const GOLD: Color = Color(0.85, 0.68, 0.28)
const DARK: Color = Color(0.2, 0.21, 0.24)

var items: Array[Dictionary] = []
var enough: int = 3
## Ids that were found, in order.
var found: Array[StringName] = []
var suspicion: float = 0.0
var cursor: int = 0

var _wrong_s: float = 0.0
var _wrong: int = -1
var _rows: Array[Label] = []
var _list: Array[int] = []


func _build(settings: Dictionary) -> void:
	title_key = "MINIGAME_SERIALS_TITLE"
	help_key = "MINIGAME_SERIALS_HELP"
	enough = int(settings.get("enough", enough))
	for item: Variant in settings.get("items", []) as Array:
		items.append(item as Dictionary)
	for i: int in items.size():
		var number: Label = _text(tr("MINIGAME_SERIALS_NUMBER").format({"n": str(items[i]["serial"])}), 21, &"ui_bold", TITLE_COLOR)
		number.size = Vector2(CARD.x, 28.0)
		number.position = _card_at(i) + Vector2(0.0, CARD.y - 32.0)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if bool(items[i]["listed"]):
			_list.append(i)
	# The list has its own order: by number.
	_list.sort_custom(func(a: int, b: int) -> bool: return int(items[a]["serial"]) < int(items[b]["serial"]))
	for q: int in _list.size():
		var row: Label = _text("", 18, &"ui", TEXT_COLOR)
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.size = Vector2(board.size.x - LIST_X - 24.0, LIST_ROW - 6.0)
		row.position = Vector2(LIST_X + 12.0, 6.0 + LIST_ROW * float(q))
		row.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_rows.append(row)
	_write_list()
	board.draw.connect(_draw_board)


func _text(text: String, font_size: int, font: StringName, color: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_override(&"font", UIManager.get_font(font))
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.layout_direction = Control.LAYOUT_DIRECTION_LTR
	board.add_child(label)
	return label


func _write_list() -> void:
	for q: int in _list.size():
		var item: Dictionary = items[_list[q]]
		var is_found: bool = found.has(StringName(str(item["id"])))
		var key: String = "MINIGAME_SERIALS_ROW_FOUND" if is_found else "MINIGAME_SERIALS_ROW"
		_rows[q].text = tr(key).format({"thing": tr(str(item["name"])), "n": str(item["serial"]), "owner": tr(str(item["owner"]))})
		_rows[q].add_theme_color_override(&"font_color", GOOD_COLOR if is_found else TEXT_COLOR)


func _card_at(index: int) -> Vector2:
	return Vector2(float(index % COLS) * (CARD.x + CARD_GAP.x), 6.0 + float(index / COLS) * (CARD.y + CARD_GAP.y))


func _tick(delta: float) -> void:
	_wrong_s = maxf(0.0, _wrong_s - delta)
	_grow(SUSPICION_PER_S * delta)


func _grow(amount: float) -> void:
	suspicion += amount
	if suspicion < 1.0:
		return
	suspicion = CALMS_DOWN_TO
	set_status("MINIGAME_SERIALS_SUSPECTS", false)
	MissionManager.report_event(&"dealer_suspects", &"dealer")


func _game_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var over: int = _card_under(board.get_local_mouse_position())
		if over >= 0:
			cursor = over
	elif event is InputEventMouseButton and event.is_pressed() and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		choose(_card_under(board.get_local_mouse_position()))
	elif event.is_action_pressed(&"move_forward") or event.is_action_pressed(&"move_back"):
		cursor = (cursor + COLS) % items.size()


func _card_under(at: Vector2) -> int:
	for i: int in items.size():
		if Rect2(_card_at(i), CARD).has_point(at):
			return i
	return -1


## The things lie from left to right, like on the screen.
func move(direction: int) -> void:
	cursor = posmod(cursor + direction, items.size())


func press() -> void:
	choose(cursor)


## Says of a thing: this one is on the list.
func choose(index: int) -> void:
	if is_won or index < 0 or index >= items.size():
		return
	cursor = index
	var id: StringName = StringName(str(items[index]["id"]))
	if found.has(id):
		return
	if not bool(items[index]["listed"]):
		_wrong = index
		_wrong_s = SHAKE_S
		set_status("MINIGAME_SERIALS_WRONG", false)
		_grow(WRONG_SUSPICION)
		return
	found.append(id)
	_write_list()
	MissionManager.report_event(&"item_matched", id)
	if found.size() == _list.size():
		win()
	else:
		set_status("MINIGAME_SERIALS_ENOUGH" if found.size() >= enough else "MINIGAME_SERIALS_RIGHT")


## Esc: with enough finds that is the signal, before it he only steps back from the shelf.
func leave() -> void:
	if found.size() >= enough:
		win()
	else:
		super.leave()


func solve_step() -> bool:
	if is_won:
		return false
	for index: int in _list:
		if not found.has(StringName(str(items[index]["id"]))):
			choose(index)
			return true
	return false


func _draw_board() -> void:
	for i: int in items.size():
		var at: Vector2 = _card_at(i)
		var is_found: bool = found.has(StringName(str(items[i]["id"])))
		if i == _wrong and _wrong_s > 0.0:
			at.x += sin(_wrong_s * 60.0) * 4.0
		board.draw_rect(Rect2(at, CARD), CARD_COLOR)
		board.draw_rect(Rect2(at + Vector2(0.0, CARD.y - 40.0), Vector2(CARD.x, 6.0)), WOOD)
		_draw_thing(at + Vector2(CARD.x * 0.5, 62.0), StringName(str(items[i]["kind"])))
		var border: Color = GOOD_COLOR if is_found else (BAD_COLOR if i == _wrong and _wrong_s > 0.0 else (TITLE_COLOR if i == cursor else Color(0.3, 0.32, 0.36)))
		board.draw_rect(Rect2(at, CARD), border, false, 3.0 if i == cursor or is_found else 1.5)
	var paper: Rect2 = Rect2(LIST_X, 0.0, board.size.x - LIST_X, LIST_ROW * float(_list.size()) + 8.0)
	board.draw_rect(paper, Color(0.09, 0.12, 0.17))
	board.draw_rect(paper, BORDER_COLOR, false, 1.5)
	# How much he looks over: an eye and a bar.
	var bar: Rect2 = Rect2(60.0, board.size.y - 20.0, 400.0, 12.0)
	board.draw_rect(bar, Color(0.16, 0.17, 0.2))
	board.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(suspicion, 0.0, 1.0), bar.size.y)), GOOD_COLOR.lerp(BAD_COLOR, clampf(suspicion, 0.0, 1.0)))
	var eye: Vector2 = Vector2(26.0, board.size.y - 14.0)
	board.draw_arc(eye + Vector2(0.0, 7.0), 16.0, PI + 0.5, TAU - 0.5, 14, TEXT_COLOR, 2.5)
	board.draw_arc(eye - Vector2(0.0, 7.0), 16.0, 0.5, PI - 0.5, 14, TEXT_COLOR, 2.5)
	board.draw_circle(eye, 5.0, TEXT_COLOR)


## A small drawing of a thing around a point.
func _draw_thing(at: Vector2, kind: StringName) -> void:
	match kind:
		&"pocket_watch":
			board.draw_arc(at + Vector2(0.0, -24.0), 8.0, 0.0, TAU, 16, GOLD, 3.0)
			board.draw_circle(at + Vector2(0.0, 6.0), 24.0, GOLD)
			board.draw_circle(at + Vector2(0.0, 6.0), 19.0, Color(0.95, 0.94, 0.88))
			board.draw_line(at + Vector2(0.0, 6.0), at + Vector2(0.0, -7.0), DARK, 2.5)
			board.draw_line(at + Vector2(0.0, 6.0), at + Vector2(9.0, 10.0), DARK, 2.5)
		&"drill":
			board.draw_rect(Rect2(at + Vector2(-22.0, -18.0), Vector2(34.0, 18.0)), Color(0.86, 0.5, 0.12))
			board.draw_colored_polygon(PackedVector2Array([at + Vector2(-18.0, 0.0), at + Vector2(-4.0, 0.0), at + Vector2(-8.0, 28.0), at + Vector2(-24.0, 28.0)]), DARK)
			board.draw_rect(Rect2(at + Vector2(12.0, -13.0), Vector2(8.0, 8.0)), METAL)
			board.draw_line(at + Vector2(20.0, -9.0), at + Vector2(36.0, -9.0), METAL, 3.0)
		&"radio":
			board.draw_rect(Rect2(at + Vector2(-32.0, -14.0), Vector2(64.0, 38.0)), WOOD.lightened(0.15))
			board.draw_circle(at + Vector2(-16.0, 5.0), 13.0, DARK)
			board.draw_rect(Rect2(at + Vector2(4.0, -8.0), Vector2(22.0, 10.0)), Color(0.9, 0.85, 0.6))
			board.draw_circle(at + Vector2(10.0, 14.0), 4.0, METAL)
			board.draw_circle(at + Vector2(22.0, 14.0), 4.0, METAL)
			board.draw_line(at + Vector2(24.0, -14.0), at + Vector2(34.0, -36.0), METAL, 2.0)
		&"trumpet":
			board.draw_line(at + Vector2(-34.0, -4.0), at + Vector2(16.0, -4.0), GOLD, 5.0)
			board.draw_colored_polygon(PackedVector2Array([at + Vector2(14.0, -7.0), at + Vector2(36.0, -20.0), at + Vector2(36.0, 12.0), at + Vector2(14.0, -1.0)]), GOLD)
			board.draw_arc(at + Vector2(-6.0, 6.0), 11.0, 0.0, TAU, 20, GOLD, 4.0)
			for q: int in 3:
				board.draw_line(at + Vector2(-14.0 + 8.0 * float(q), -18.0), at + Vector2(-14.0 + 8.0 * float(q), 6.0), METAL, 4.0)
		&"field_glasses":
			for s: float in [-1.0, 1.0]:
				board.draw_colored_polygon(PackedVector2Array([at + Vector2(s * 6.0, -20.0), at + Vector2(s * 18.0, -20.0), at + Vector2(s * 28.0, 22.0), at + Vector2(s * 5.0, 22.0)]), DARK.lightened(0.15))
				board.draw_circle(at + Vector2(s * 16.5, 22.0), 11.0, Color(0.35, 0.5, 0.62))
			board.draw_rect(Rect2(at + Vector2(-6.0, -8.0), Vector2(12.0, 12.0)), METAL)
		&"laptop":
			board.draw_rect(Rect2(at + Vector2(-28.0, -24.0), Vector2(56.0, 36.0)), DARK)
			board.draw_rect(Rect2(at + Vector2(-24.0, -20.0), Vector2(48.0, 28.0)), Color(0.35, 0.5, 0.68))
			board.draw_colored_polygon(PackedVector2Array([at + Vector2(-28.0, 13.0), at + Vector2(28.0, 13.0), at + Vector2(37.0, 25.0), at + Vector2(-37.0, 25.0)]), METAL)
		_:
			board.draw_rect(Rect2(at + Vector2(-30.0, -12.0), Vector2(60.0, 36.0)), DARK.lightened(0.08))
			board.draw_rect(Rect2(at + Vector2(-12.0, -20.0), Vector2(24.0, 9.0)), DARK.lightened(0.08))
			board.draw_circle(at + Vector2(0.0, 6.0), 14.0, METAL)
			board.draw_circle(at + Vector2(0.0, 6.0), 9.0, Color(0.15, 0.2, 0.3))
			board.draw_circle(at + Vector2(20.0, -5.0), 3.0, Color(0.9, 0.3, 0.2))
