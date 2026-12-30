class_name GearWheel
extends CanvasLayer
## The gear wheel (partE keys, partF §5): hold the mouse wheel button (pad: hold d-pad right), point with the mouse
## or the right stick, let go = in the hand. Everything he carries round a ring, the quiet things first, with a real
## picture and what is left; choosing what he holds already changes its mode (single / burst, shells / rubber). The
## game slows to 30 % on easy and normal and runs on at full speed on hard (partF §8).

signal opened
signal closed(item_id: StringName)

const LAYER: int = 24
const INNER_RADIUS: float = 112.0
const OUTER_RADIUS: float = 232.0
const DEAD_ZONE: float = 34.0
const POINTER_LIMIT: float = 130.0
const MIN_SLOTS: int = 8
const GAP_RAD: float = 0.022
const RING: Color = Color(0.043, 0.075, 0.145, 0.95)
const RING_HELD: Color = Color(0.10, 0.20, 0.38, 0.92)
const HOVER: Color = Color(0.36, 0.60, 0.98, 0.94)
const EDGE: Color = Color(0.82, 0.85, 0.89, 0.4)
const NON_LETHAL: Color = Color(0.45, 0.86, 0.58)
const LETHAL: Color = Color(1.0, 0.74, 0.35)
const PAD_DEAD: float = 0.4

var player: PlayerController = null
var is_open: bool = false
var items: Array[GearItemData] = []
var hovered: int = -1
var canvas: Control = null

var _pointer: Vector2 = Vector2.ZERO
var _name_label: Label = null
var _kind_label: Label = null
var _count_label: Label = null
var _hint_label: Label = null
var _count_labels: Array[Label] = []
var _old_time_scale: float = 1.0


func _ready() -> void:
	layer = LAYER
	name = "GearWheel"
	canvas = Control.new()
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.layout_direction = Control.LAYOUT_DIRECTION_LTR
	canvas.draw.connect(_draw_wheel)
	add_child(canvas)
	_name_label = _label(24, &"title", Color.WHITE)
	_kind_label = _label(17, &"ui_bold", NON_LETHAL)
	_count_label = _label(20, &"ui_bold", Color(0.9, 0.93, 0.98))
	_count_label.text_direction = Control.TEXT_DIRECTION_LTR
	_hint_label = _label(17, &"ui", Color(0.78, 0.82, 0.88))
	canvas.visible = false


func setup(for_player: PlayerController) -> void:
	player = for_player
	player.gear.wheel_requested.connect(func(on: bool) -> void:
		if on:
			open()
		else:
			close(true))


## Shows the wheel and slows the game.
func open() -> void:
	if is_open or player == null or player.health.is_wounded or not player.input_enabled:
		return
	items = player.loadout.get_wheel_items()
	if items.is_empty():
		return
	is_open = true
	player.gear.wheel_open = true
	canvas.visible = true
	_pointer = Vector2.ZERO
	hovered = -1
	_old_time_scale = Engine.time_scale
	Engine.time_scale = minf(_old_time_scale, DifficultyRules.gear_wheel_speed())
	_make_count_labels()
	_refresh_center()
	CombatAudio.play_ui(player, &"click", -8.0)
	opened.emit()


## Closes it; [param take] = the pointed item goes into the hand.
func close(take: bool) -> void:
	if not is_open:
		return
	is_open = false
	player.gear.wheel_open = false
	canvas.visible = false
	Engine.time_scale = _old_time_scale
	var id: StringName = &""
	if take and hovered >= 0 and hovered < items.size():
		id = items[hovered].item_id
		player.gear.select_item(id)
	closed.emit(id)


func _exit_tree() -> void:
	if is_open:
		Engine.time_scale = _old_time_scale


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventMouseMotion:
		move_pointer((event as InputEventMouseMotion).relative)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT and event.is_pressed():
		close(false)
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not is_open:
		return
	if player.health.is_wounded or not player.input_enabled:
		close(false)
		return
	var stick: Vector2 = Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length() > PAD_DEAD:
		_pointer = stick.normalized() * POINTER_LIMIT * 0.8
		_update_hover()
	_place_labels()
	canvas.queue_redraw()


## Moves the pointer by [param by] pixels (mouse; tests).
func move_pointer(by: Vector2) -> void:
	_pointer = (_pointer + by).limit_length(POINTER_LIMIT)
	_update_hover()


## Points at an item by its id (tests, pictures).
func point_at(id: StringName) -> void:
	for i: int in items.size():
		if items[i].item_id == id:
			_pointer = Vector2.from_angle(_middle_angle(i)) * POINTER_LIMIT * 0.8
			_update_hover()


func _slot_count() -> int:
	return maxi(items.size(), MIN_SLOTS)


func _middle_angle(index: int) -> float:
	return -PI * 0.5 + TAU * float(index) / float(_slot_count())


func _update_hover() -> void:
	var before: int = hovered
	hovered = -1
	if _pointer.length() >= DEAD_ZONE:
		var step: float = TAU / float(_slot_count())
		var index: int = posmod(roundi((_pointer.angle() + PI * 0.5) / step), _slot_count())
		hovered = index if index < items.size() else -1
	if hovered != before:
		_refresh_center()
		if hovered >= 0:
			CombatAudio.play_ui(player, &"click", -16.0, 1.3)


func _refresh_center() -> void:
	var item: GearItemData = items[hovered] if hovered >= 0 else player.loadout.get_current_item()
	if item == null:
		return
	_name_label.text = tr(item.name_key)
	_count_label.text = count_text(item)
	_kind_label.text = ""
	if item.kind in [GearItemData.KIND_FIREARM, GearItemData.KIND_TASER, GearItemData.KIND_SPRAY, GearItemData.KIND_MELEE, GearItemData.KIND_GRENADE]:
		_kind_label.text = tr("COMBAT_WHEEL_LETHAL" if item.is_lethal_firearm() else "COMBAT_WHEEL_NON_LETHAL")
		_kind_label.modulate = LETHAL if item.is_lethal_firearm() else NON_LETHAL
	_hint_label.text = tr("COMBAT_WHEEL_MODE_HINT") if hovered >= 0 and item.modes.size() > 1 and item.item_id == player.loadout.current else tr("COMBAT_WHEEL_HINT")


## What is left of an item: "15 / 45", uses, or nothing.
func count_text(item: GearItemData) -> String:
	var loadout: PlayerLoadout = player.loadout
	if item.magazine_size > 0:
		return "%d / %d" % [loadout.get_loaded(item.item_id), loadout.get_reserve(item.item_id)]
	if item.uses_max > 0:
		return "×%d" % loadout.get_uses(item.item_id)
	return ""


func _draw_wheel() -> void:
	if not is_open:
		return
	var center: Vector2 = canvas.size * 0.5
	canvas.draw_rect(Rect2(Vector2.ZERO, canvas.size), Color(0.0, 0.015, 0.05, 0.5))
	var step: float = TAU / float(_slot_count())
	for i: int in _slot_count():
		var middle: float = _middle_angle(i)
		var color: Color = Color(RING, 0.45)
		if i < items.size():
			color = RING_HELD if items[i].item_id == player.loadout.current else RING
			if i == hovered:
				color = HOVER
		var out: float = OUTER_RADIUS + (9.0 if i == hovered else 0.0)
		_segment(center, INNER_RADIUS, out, middle - step * 0.5 + GAP_RAD, middle + step * 0.5 - GAP_RAD, color)
		if i >= items.size():
			continue
		var item: GearItemData = items[i]
		var at: Vector2 = center + Vector2.from_angle(middle) * (INNER_RADIUS + OUTER_RADIUS) * 0.5
		var size: float = minf(86.0, step * (INNER_RADIUS + OUTER_RADIUS) * 0.5 * 0.82)
		var empty: bool = (item.magazine_size > 0 and player.loadout.get_loaded(item.item_id) + player.loadout.get_reserve(item.item_id) <= 0) \
				or (item.uses_max > 0 and player.loadout.get_uses(item.item_id) <= 0)
		GearIcons.draw(canvas, item.model_id, at - Vector2(0.0, 6.0), size, Color(1.0, 1.0, 1.0, 0.4) if empty else Color.WHITE)
		# A thin coloured line on the inner edge: quiet tools green, firearms amber.
		if item.kind != GearItemData.KIND_HANDS and item.kind != GearItemData.KIND_MEDICAL:
			canvas.draw_arc(center, INNER_RADIUS + 3.0, middle - step * 0.36, middle + step * 0.36, 12, Color(LETHAL if item.is_lethal_firearm() else NON_LETHAL, 0.8), 2.5, true)
	canvas.draw_circle(center, INNER_RADIUS - 8.0, Color(0.03, 0.055, 0.11, 0.9))
	canvas.draw_arc(center, INNER_RADIUS - 8.0, 0.0, TAU, 64, EDGE, 1.5, true)
	if _pointer.length() > 4.0:
		canvas.draw_circle(center + _pointer.normalized() * (INNER_RADIUS - 8.0), 5.0, Color.WHITE)


func _segment(center: Vector2, inner: float, outer: float, from: float, to: float, color: Color) -> void:
	var points: PackedVector2Array = PackedVector2Array()
	var steps: int = maxi(6, int((to - from) / 0.05))
	for i: int in steps + 1:
		points.append(center + Vector2.from_angle(lerpf(from, to, float(i) / float(steps))) * outer)
	for i: int in range(steps, -1, -1):
		points.append(center + Vector2.from_angle(lerpf(from, to, float(i) / float(steps))) * inner)
	canvas.draw_colored_polygon(points, color)


func _make_count_labels() -> void:
	for label: Label in _count_labels:
		label.queue_free()
	_count_labels.clear()
	for item: GearItemData in items:
		var label: Label = _label(15, &"ui_bold", Color(0.86, 0.9, 0.96))
		label.text_direction = Control.TEXT_DIRECTION_LTR
		label.text = count_text(item)
		_count_labels.append(label)
	_place_labels()


func _place_labels() -> void:
	var center: Vector2 = canvas.size * 0.5
	for i: int in _count_labels.size():
		var at: Vector2 = center + Vector2.from_angle(_middle_angle(i)) * (INNER_RADIUS + OUTER_RADIUS) * 0.5
		_put(_count_labels[i], Rect2(at + Vector2(-50.0, 20.0), Vector2(100.0, 20.0)))
	_put(_name_label, Rect2(center + Vector2(-96.0, -44.0), Vector2(192.0, 32.0)))
	_put(_kind_label, Rect2(center + Vector2(-96.0, -12.0), Vector2(192.0, 22.0)))
	_put(_count_label, Rect2(center + Vector2(-96.0, 12.0), Vector2(192.0, 26.0)))
	_put(_hint_label, Rect2(Vector2(center.x - 330.0, center.y + OUTER_RADIUS + 16.0), Vector2(660.0, 24.0)))
	var font: Font = _name_label.get_theme_font(&"font")
	var size: int = 24
	while size > 14 and font.get_string_size(_name_label.text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, size).x > 180.0:
		size -= 1
	_name_label.add_theme_font_size_override(&"font_size", size)


func _label(font_size: int, font: StringName, color: Color) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_override(&"font", UIManager.get_font(font))
	label.add_theme_font_size_override(&"font_size", font_size)
	label.modulate = color
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	canvas.add_child(label)
	return label


func _put(label: Label, rect: Rect2) -> void:
	label.position = rect.position
	label.size = rect.size
