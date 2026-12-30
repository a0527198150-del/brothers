class_name CaseBoardView
extends Control
## The cork board of one case (partE §5.4): pinned cards and photos, the head of the family on top (a silhouette
## until he is known), red threads. Drag a card onto another one, or choose two with the keys, and answer
## "what is the connection?". Used in the station and in the tablet.

signal pair_chosen(card_a: StringName, card_b: StringName)

const DESIGN: Vector2 = Vector2(990.0, 560.0)
const CARD_SIZE: Vector2 = Vector2(172.0, 94.0)
const PHOTO_SIZE: Vector2 = Vector2(112.0, 128.0)
const BOSS_SIZE: Vector2 = Vector2(150.0, 150.0)
const CORK: Color = Color(0.52, 0.37, 0.22)
const WOOD: Color = Color(0.27, 0.17, 0.09)
const THREAD: Color = Color(0.78, 0.07, 0.1)
const PAPER: Color = Color(0.95, 0.93, 0.87)
const INK: Color = Color(0.12, 0.12, 0.16)
const TAG_STEPS: Array[float] = [0.5, 0.42, 0.58, 0.34, 0.66, 0.26, 0.74]
const PIN_COLORS: Array[Color] = [Color(0.8, 0.12, 0.14), Color(0.14, 0.4, 0.8), Color(0.9, 0.7, 0.15), Color(0.2, 0.6, 0.3)]

var case_id: StringName = &"snake"
var cards: Dictionary = {}
var selected: StringName = &""
var hovered: StringName = &""
var hint_card: StringName = &""

var _dragging: StringName = &""
var _drag_to: Vector2 = Vector2.ZERO
var _specks: PackedVector2Array = PackedVector2Array()
var _tick: float = 0.0
var _new_link: int = -1
## The threads run over the cards, from pin to pin.
var _threads: Control = null


func _init() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(620.0, 380.0)
	clip_contents = true
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11
	for _n: int in 420:
		_specks.append(Vector2(rng.randf(), rng.randf()))
	resized.connect(_layout)
	_threads = Control.new()
	_threads.set_anchors_preset(Control.PRESET_FULL_RECT)
	_threads.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_threads.draw.connect(_draw_threads)
	add_child(_threads)


## Shows the board of [param new_case].
func show_case(new_case: StringName) -> void:
	case_id = new_case
	selected = &""
	hint_card = &""
	for card: Variant in cards.values():
		(card as Control).queue_free()
	cards.clear()
	if _threads != null:
		remove_child(_threads)
	for row: Dictionary in CaseFiles.board.get_cards(case_id):
		var id: StringName = StringName(str(row["id"]))
		var card: BoardCard = BoardCard.new()
		card.setup(case_id, row)
		card.pressed.connect(_on_card_pressed.bind(id))
		card.gui_input.connect(_on_card_input.bind(id))
		card.focus_entered.connect(_redraw)
		add_child(card)
		cards[id] = card
	add_child(_threads)
	_layout()


## Threads were pulled or the case changed.
func update_threads(new_index: int = -1) -> void:
	_new_link = new_index
	_tick = 0.0
	_redraw()


func _redraw() -> void:
	queue_redraw()
	_threads.queue_redraw()


func first_card() -> Control:
	return cards.values()[0] as Control if not cards.is_empty() else null


func _scale() -> Vector2:
	return Vector2(size.x / DESIGN.x, size.y / DESIGN.y)


func _layout() -> void:
	var factor: Vector2 = _scale()
	var zoom: float = clampf(minf(factor.x, factor.y) * 1.04, 0.62, 1.25)
	for id: StringName in cards:
		var card: BoardCard = cards[id]
		card.scale = Vector2(zoom, zoom)
		var shown: Vector2 = card.size * zoom
		var at: Vector2 = Vector2(card.center.x * factor.x - shown.x * 0.5, card.center.y * factor.y)
		card.position = at.clamp(Vector2(12.0, 10.0), (size - shown - Vector2(12.0, 14.0)).max(Vector2(12.0, 10.0)))
	_redraw()


func _on_card_pressed(id: StringName) -> void:
	if _dragging != &"":
		return
	choose(id)


## First press takes the thread, the second one pulls it to another card.
func choose(id: StringName) -> void:
	if selected == &"":
		selected = id
	elif selected == id:
		selected = &""
	else:
		var from: StringName = selected
		selected = &""
		pair_chosen.emit(from, id)
	_mark()


func _mark() -> void:
	for id: StringName in cards:
		var card: BoardCard = cards[id]
		card.marked = id == selected
		card.hinted = id == hint_card
		card.queue_redraw()
	_redraw()


func set_hint(id: StringName) -> void:
	hint_card = id
	_mark()


func _on_card_input(event: InputEvent, id: StringName) -> void:
	var card: Control = cards[id]
	if event is InputEventMouseMotion and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		var at: Vector2 = card.position + (event as InputEventMouseMotion).position * card.scale
		if _dragging == &"" and Rect2(card.position, card.size * card.scale).grow(6.0).has_point(at):
			return
		_dragging = id
		_drag_to = at
		_redraw()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not event.is_pressed() and _dragging != &"":
		var drop: Vector2 = card.position + (event as InputEventMouseButton).position * card.scale
		var from: StringName = _dragging
		_clear_drag.call_deferred()
		for other: StringName in cards:
			if other != from and Rect2((cards[other] as Control).position, (cards[other] as Control).size * (cards[other] as Control).scale).has_point(drop):
				selected = &""
				pair_chosen.emit(from, other)
				return


func _clear_drag() -> void:
	_dragging = &""
	_mark()


func _process(delta: float) -> void:
	if _new_link >= 0:
		_tick += TabletContext.real_delta(delta)
		_threads.queue_redraw()
		if _tick > 1.0:
			_new_link = -1


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), WOOD)
	var cork: Rect2 = Rect2(Vector2.ZERO, size).grow(-7.0)
	draw_rect(cork, CORK)
	for index: int in _specks.size():
		var at: Vector2 = cork.position + _specks[index] * cork.size
		draw_circle(at, 1.0 + float(index % 3) * 0.7, CORK.darkened(0.22) if index % 2 == 0 else CORK.lightened(0.14))


func _draw_threads() -> void:
	for link: Dictionary in CaseFiles.board.get_links(case_id):
		if not bool(link["solved"]):
			continue
		var fresh: bool = int(link["index"]) == _new_link
		_thread(_pin(StringName(str(link["a"]))), _pin(StringName(str(link["b"]))), minf(_tick * 3.0, 1.0) if fresh else 1.0)
		if not fresh or _tick > 0.4:
			_relation_tag(link)
	if _dragging != &"":
		_thread(_pin(_dragging), _drag_to, 1.0)
	elif selected != &"" and get_viewport().gui_get_focus_owner() is BoardCard and is_ancestor_of(get_viewport().gui_get_focus_owner()):
		_thread(_pin(selected), (get_viewport().gui_get_focus_owner() as BoardCard).get_pin_position(), 1.0)


func _pin(id: StringName) -> Vector2:
	return (cards[id] as BoardCard).get_pin_position() if cards.has(id) else Vector2.ZERO


func _thread(from: Vector2, to: Vector2, part: float) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	var sag: float = from.distance_to(to) * 0.05
	for index: int in 17:
		var t: float = float(index) / 16.0 * part
		points.append(from.lerp(to, t) + Vector2(0.0, sin(t * PI) * sag))
	var shadow: PackedVector2Array = PackedVector2Array()
	for point: Vector2 in points:
		shadow.append(point + Vector2(2.0, 4.0))
	_threads.draw_polyline(shadow, Color(0.0, 0.0, 0.0, 0.28), 3.0, true)
	_threads.draw_polyline(points, THREAD, 2.6, true)


## Small paper tag with the relation in the middle of a thread.
func _relation_tag(link: Dictionary) -> void:
	var text: String = StationData.text("RELATION_" + str(link["answer"]).to_upper())
	if CaseBoardPanel.ends_with_letter(text):
		text += "\u05be…"
	var font: Font = UIManager.get_font(&"ui_bold")
	var font_size: int = 13
	var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x + 12.0
	var a: Vector2 = _pin(StringName(str(link["a"])))
	var b: Vector2 = _pin(StringName(str(link["b"])))
	var rect: Rect2 = _free_tag_rect(a, b, Vector2(width, 19.0))
	_threads.draw_rect(rect, Color(1.0, 0.97, 0.75))
	_threads.draw_string(font, rect.position + Vector2(6.0, 14.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, INK, TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_RTL)


## Where the tag of the thread a-b covers the least of the cards.
func _free_tag_rect(a: Vector2, b: Vector2, tag: Vector2) -> Rect2:
	var best: Rect2 = Rect2()
	var best_cover: float = INF
	for step: float in TAG_STEPS:
		var at: Vector2 = a.lerp(b, step) + Vector2(0.0, sin(step * PI) * a.distance_to(b) * 0.05)
		for side: float in [0.0, tag.x * 0.5 + 6.0, -tag.x * 0.5 - 6.0]:
			var rect: Rect2 = Rect2(at + Vector2(side, 0.0) - tag * 0.5, tag)
			var cover: float = absf(step - 0.5) * 20.0 + absf(side) * 0.3
			for card: Variant in cards.values():
				var shown: Rect2 = Rect2((card as Control).position, (card as Control).size * (card as Control).scale)
				cover += shown.intersection(rect).get_area()
			if cover < best_cover:
				best_cover = cover
				best = rect
	return best


## A pinned card: paper with a title, or a photo of a man.
class BoardCard:
	extends BaseButton

	var row: Dictionary = {}
	var center: Vector2 = Vector2.ZERO
	var marked: bool = false
	var hinted: bool = false
	var known_boss: bool = false
	var _tilt: float = 0.0

	func setup(owner_case: StringName, card_row: Dictionary) -> void:
		row = card_row
		# Fixed before anything is added: a card outside the tree would mirror its children (the game is RTL).
		layout_direction = Control.LAYOUT_DIRECTION_LTR
		size = get_design_size()
		focus_mode = Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		center = Vector2(StationData.f(row["x"]), StationData.f(row["y"]))
		_tilt = deg_to_rad(float(absi(hash(str(row["id"]))) % 70) / 10.0 - 3.5)
		rotation = _tilt
		known_boss = str(row["kind"]) == "boss" and (owner_case != &"shadow" or StationData.is_boss_arrested(&"shadow") or MissionManager.is_completed(&"m_5_7"))
		if str(row["kind"]) in ["person", "boss"] and (str(row["kind"]) != "boss" or known_boss):
			var photo: PortraitView = PortraitView.create(PortraitView.SCENE_PHOTO, Vector2i(96, 76) if str(row["kind"]) == "person" else Vector2i(134, 98))
			photo.position = Vector2(8.0, 14.0)
			add_child(photo)
			photo.show_look(PeopleLooks.named(owner_case if str(row["kind"]) == "boss" else StringName(str(row["id"]))))
		var is_photo: bool = str(row["kind"]) in ["person", "boss"]
		var text_top: float = 92.0 if str(row["kind"]) == "person" else 114.0 if is_photo else 14.0
		_add_label(StationData.text(str(row["title_key"])), text_top, 14 if is_photo else 16, &"ui_bold")
		if not is_photo:
			_add_label(StationData.text(str(row["sub_key"])), text_top + 36.0, 14, &"ui")
		tooltip_text = "%s\n%s" % [StationData.text(str(row["title_key"])), StationData.text(str(row["sub_key"]))]

	func _add_label(text: String, top: float, font_size: int, kind: StringName) -> void:
		var label: Label = TabletKit.add_text(self, text, font_size, CaseBoardView.INK, kind)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.max_lines_visible = 2
		label.clip_text = true
		label.custom_minimum_size = Vector2(get_design_size().x - 12.0, 36.0)
		label.position = Vector2(6.0, top)
		label.size = label.custom_minimum_size
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_constant_override(&"line_spacing", -4)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	func get_design_size() -> Vector2:
		match str(row["kind"]):
			"boss":
				return CaseBoardView.BOSS_SIZE
			"person":
				return CaseBoardView.PHOTO_SIZE
		return CaseBoardView.CARD_SIZE

	func get_pin_position() -> Vector2:
		return position + Vector2(size.x * 0.5, 7.0) * scale

	func _notification(what: int) -> void:
		if what in [NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT, NOTIFICATION_MOUSE_ENTER, NOTIFICATION_MOUSE_EXIT]:
			queue_redraw()

	func _draw() -> void:
		var kind: String = str(row["kind"])
		var paper: Color = CaseBoardView.PAPER
		if kind == "question":
			paper = Color(1.0, 0.93, 0.55)
		elif kind == "place":
			paper = Color(0.86, 0.91, 0.94)
		draw_rect(Rect2(Vector2(3.0, 5.0), size), Color(0.0, 0.0, 0.0, 0.32))
		draw_rect(Rect2(Vector2.ZERO, size), paper)
		if kind == "boss" and not known_boss:
			draw_rect(Rect2(8.0, 14.0, 134.0, 98.0), Color(0.16, 0.18, 0.22))
			draw_circle(Vector2(75.0, 52.0), 21.0, Color(0.03, 0.03, 0.04))
			draw_colored_polygon(PackedVector2Array([Vector2(34, 112), Vector2(42, 84), Vector2(62, 74), Vector2(88, 74), Vector2(108, 84), Vector2(116, 112)]), Color(0.03, 0.03, 0.04))
			draw_string(UIManager.get_font(&"title_black"), Vector2(64.0, 66.0), "?", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 38, CaseBoardView.THREAD)
		if kind == "document":
			for line: int in 3:
				draw_line(Vector2(12.0, 50.0 + float(line) * 14.0), Vector2(size.x - 12.0, 50.0 + float(line) * 14.0), Color(0.5, 0.55, 0.65, 0.35), 1.0)
		if marked or has_focus():
			draw_rect(Rect2(Vector2.ZERO, size).grow(2.0), TabletKit.GOLD if marked else TabletKit.SIREN_BLUE.lightened(0.3), false, 4.0 if marked else 3.0)
		elif hinted:
			draw_rect(Rect2(Vector2.ZERO, size).grow(3.0), TabletKit.GOOD, false, 4.0)
		var pin: Vector2 = Vector2(size.x * 0.5, 7.0)
		var pin_color: Color = CaseBoardView.PIN_COLORS[absi(hash(str(row["id"]))) % CaseBoardView.PIN_COLORS.size()]
		draw_circle(pin + Vector2(1.5, 3.0), 6.0, Color(0.0, 0.0, 0.0, 0.35))
		draw_circle(pin, 6.0, pin_color)
		draw_circle(pin + Vector2(-1.8, -1.8), 2.0, pin_color.lightened(0.6))
