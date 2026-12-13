class_name TabletBar
extends Control
## A thin meter (XP, crime, trust): dark track, coloured fill from the right side (RTL), optional marker line
## (e.g. the crime floor 35 while the mafia head is free).

## Filled part 0..1.
var fraction: float = 0.0:
	set(value):
		fraction = clampf(value, 0.0, 1.0)
		queue_redraw()
var fill_color: Color = TabletKit.GOLD:
	set(value):
		fill_color = value
		queue_redraw()
## Marker 0..1 drawn as a white tick (negative = none).
var marker: float = -1.0:
	set(value):
		marker = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var track: Rect2 = Rect2(Vector2.ZERO, size)
	draw_rect(track, Color(0.0, 0.0, 0.0, 0.45))
	var width: float = size.x * fraction
	if width > 0.0:
		draw_rect(Rect2(Vector2(size.x - width, 0.0), Vector2(width, size.y)), fill_color)
	if marker >= 0.0:
		var x: float = size.x - size.x * clampf(marker, 0.0, 1.0)
		draw_line(Vector2(x, -2.0), Vector2(x, size.y + 2.0), TabletKit.OFF_WHITE, 2.0)
	draw_rect(track, Color(1.0, 1.0, 1.0, 0.18), false, 1.0)
