extends Control
## The countdown ring of a radio request (partD: a 10 second ring). fraction 1 = full, 0 = empty.

const RING_WIDTH: float = 5.0
const POINTS: int = 48

var fraction: float = 1.0:
	set(value):
		fraction = clampf(value, 0.0, 1.0)
		queue_redraw()
var seconds_left: int = 0:
	set(value):
		if value != seconds_left:
			seconds_left = value
			queue_redraw()


func _draw() -> void:
	var center: Vector2 = size * 0.5
	var radius: float = minf(size.x, size.y) * 0.5 - RING_WIDTH
	draw_arc(center, radius, 0.0, TAU, POINTS, Color(1.0, 1.0, 1.0, 0.15), RING_WIDTH, true)
	var color: Color = Constants.UI_COLOR_ACCENT if fraction > 0.3 else Color(0.98, 0.55, 0.3)
	if fraction > 0.0:
		draw_arc(center, radius, -PI * 0.5, -PI * 0.5 + TAU * fraction, POINTS, color, RING_WIDTH, true)
	if seconds_left > 0:
		var font: Font = UIManager.get_font(&"ui_bold")
		var text: String = str(seconds_left)
		var font_size: int = Constants.UI_FONT_SIZE_SMALL
		var text_size: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size)
		draw_string(font, center + Vector2(-text_size.x * 0.5, text_size.y * 0.3), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Constants.UI_COLOR_TEXT)
