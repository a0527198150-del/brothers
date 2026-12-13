class_name DispatchCameraStill
extends Control
## The small camera picture on a dispatch call card (CLAUDE.md §7.11: a camera call comes with a
## small picture). It shows a still the monitor wall already rendered (MonitorTile.sub_viewport, no
## extra render) when one is given, else a quiet camera-screen placeholder with the camera's name and
## the time. Never renders anything itself.

const STILL_SIZE: Vector2 = Vector2(192.0, 108.0)
const BACKGROUND: Color = Color(0.09, 0.12, 0.13)
const SCANLINE: Color = Color(1.0, 1.0, 1.0, 0.05)
const SCANLINE_STEP: int = 4
const FRAME: Color = Color(0.36, 0.42, 0.45)
const VIGNETTE: Color = Color(0.0, 0.0, 0.0, 0.35)
const VIGNETTE_WIDTH: float = 10.0
const TEXT_MARGIN: float = 6.0

## A rendered still to show (null = the placeholder).
var texture: Texture2D = null:
	set(value):
		texture = value
		queue_redraw()
var name_label: Label = null
var time_label: Label = null
## The node the texture belongs to (a MonitorTile's SubViewport): when it leaves the tree the
## placeholder comes back, so a freed viewport is never drawn.
var _texture_source: Node = null


func _init() -> void:
	custom_minimum_size = STILL_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	name_label = _make_label(Control.PRESET_TOP_RIGHT)
	time_label = _make_label(Control.PRESET_BOTTOM_LEFT)


## Shows [param still_texture], which belongs to [param source] (e.g. the monitor wall's SubViewport of
## that camera; null = the placeholder). The still goes back to the placeholder when [param source]
## leaves the tree (the player stood up from the wall).
func show_texture(still_texture: Texture2D, source: Node) -> void:
	_release_source()
	texture = still_texture
	if still_texture != null and source != null and is_instance_valid(source):
		_texture_source = source
		source.tree_exiting.connect(_on_source_exiting, CONNECT_ONE_SHOT)


func _release_source() -> void:
	if _texture_source != null and is_instance_valid(_texture_source) and _texture_source.tree_exiting.is_connected(_on_source_exiting):
		_texture_source.tree_exiting.disconnect(_on_source_exiting)
	_texture_source = null


func _on_source_exiting() -> void:
	_texture_source = null
	texture = null


func _exit_tree() -> void:
	_release_source()


## Fills the overlay text: the camera's screen name and the time.
func set_caption(camera_name: String, time_text: String) -> void:
	name_label.text = camera_name
	time_label.text = time_text


func _draw() -> void:
	var area: Rect2 = Rect2(Vector2.ZERO, size)
	if texture != null:
		draw_texture_rect(texture, area, false)
	else:
		draw_rect(area, BACKGROUND)
		var y: int = 0
		while y < int(size.y):
			draw_line(Vector2(0.0, float(y)), Vector2(size.x, float(y)), SCANLINE, 1.0)
			y += SCANLINE_STEP
	draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, VIGNETTE_WIDTH)), VIGNETTE)
	draw_rect(Rect2(Vector2(0.0, size.y - VIGNETTE_WIDTH), Vector2(size.x, VIGNETTE_WIDTH)), VIGNETTE)
	draw_rect(area, FRAME, false, 2.0)


func _make_label(preset: Control.LayoutPreset) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override(&"font_size", 13)
	label.add_theme_color_override(&"font_color", Color(0.85, 0.92, 0.88))
	label.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	label.add_theme_constant_override(&"outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	label.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, int(TEXT_MARGIN))
	label.grow_horizontal = Control.GROW_DIRECTION_BEGIN if preset == Control.PRESET_TOP_RIGHT else Control.GROW_DIRECTION_END
	return label
