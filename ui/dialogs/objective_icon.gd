extends Control
## Square (mandatory) or circle (optional) objective mark of the briefing card and tracker (partC).

const LINE_WIDTH: float = 2.0

var mandatory: bool = true:
	set(value):
		mandatory = value
		queue_redraw()
## &"open", &"done" or &"failed".
var status: StringName = &"open":
	set(value):
		status = value
		queue_redraw()


func _init() -> void:
	custom_minimum_size = Vector2(18.0, 18.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _draw() -> void:
	var box: Rect2 = Rect2(Vector2(2.0, 2.0), size - Vector2(4.0, 4.0))
	var color: Color = Constants.UI_COLOR_SILVER
	if status == &"done":
		color = Color(0.45, 0.85, 0.5)
	elif status == &"failed":
		color = Color(0.6, 0.62, 0.66)
	if mandatory:
		draw_rect(box, color, false, LINE_WIDTH)
	else:
		draw_arc(box.get_center(), box.size.x * 0.5, 0.0, TAU, 32, color, LINE_WIDTH, true)
	if status == &"done":
		var points: PackedVector2Array = PackedVector2Array([box.position + box.size * Vector2(0.2, 0.55), box.position + box.size * Vector2(0.42, 0.78), box.position + box.size * Vector2(0.82, 0.22)])
		draw_polyline(points, color, LINE_WIDTH + 0.5, true)
	elif status == &"failed":
		draw_line(box.position + box.size * Vector2(0.2, 0.5), box.position + box.size * Vector2(0.8, 0.5), color, LINE_WIDTH)
