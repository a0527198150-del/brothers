class_name ScreenTrophies
extends StationScreen
## The display case of the lobby and father's photo: what was earned, where it came from, what is still empty, and
## the story of the photo that grows with the chapters.

const TILE: Vector2 = Vector2(178.0, 128.0)
const PHOTO: Vector2 = Vector2(250.0, 300.0)

var _story: VBoxContainer = null
var _grid: HFlowContainer = null
var _note: Label = null


func get_screen_id() -> StringName:
	return &"station_trophies"


func get_title_key() -> String:
	return "TROPHIES_TITLE"


func get_subtitle_key() -> String:
	return "TROPHIES_SUB"


func shows_money() -> bool:
	return false


func _build_body() -> void:
	var row: HBoxContainer = TabletKit.add_row(body, 14)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var side: PanelContainer = TabletKit.add_card(row, Color(0.17, 0.12, 0.08))
	side.custom_minimum_size = Vector2(330.0, 0.0)
	_story = TabletKit.add_scroll_column(side, 8)
	var column: VBoxContainer = TabletKit.add_column(row, 8)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var holder: VBoxContainer = TabletKit.add_scroll_column(column, 8)
	_grid = HFlowContainer.new()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override(&"h_separation", 10)
	_grid.add_theme_constant_override(&"v_separation", 10)
	holder.add_child(_grid)
	_note = TabletKit.add_paragraph(column, tr("TROPHIES_LOOK"), TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE)
	_note.custom_minimum_size = Vector2(0.0, 58.0)


func refresh() -> void:
	TabletKit.clear_children(_story)
	TabletKit.clear_children(_grid)
	var lines: Array[String] = StationOps.get_photo_story()
	TabletKit.add_text(_story, tr("TROPHY_FATHER_PHOTO"), TabletKit.TITLE_SIZE, TabletKit.GOLD, &"title")
	var photo: FatherPhoto = FatherPhoto.new()
	photo.found = not lines.is_empty()
	photo.light = clampf(float(lines.size()) / 7.0, 0.0, 1.0)
	_story.add_child(photo)
	if lines.is_empty():
		TabletKit.add_paragraph(_story, tr("TROPHIES_NO_PHOTO"))
	for index: int in range(lines.size() - 1, -1, -1):
		TabletKit.add_paragraph(_story, tr(lines[index]), TabletKit.SMALL_SIZE, TabletKit.OFF_WHITE if index == lines.size() - 1 else TabletKit.DIM)
	for trophy: Dictionary in StationOps.get_trophies():
		var tile: TrophyTile = TrophyTile.new()
		tile.trophy_id = trophy["id"]
		tile.earned = bool(trophy["earned"])
		tile.is_medal = str(trophy["kind"]) == "medal"
		tile.focus_entered.connect(_describe.bind(tile))
		tile.mouse_entered.connect(_describe.bind(tile))
		_grid.add_child(tile)


func focus_first() -> void:
	var control: Control = find_focusable(_grid)
	if is_open and control != null:
		control.grab_focus()


func _describe(tile: TrophyTile) -> void:
	var up: String = String(tile.trophy_id).to_upper()
	_note.text = "%s. %s" % [tr("TROPHY_" + up), tr("TROPHY_NOTE_" + up)] if tile.earned else tr("TROPHIES_EMPTY_PLACE")


## One place in the glass case.
class TrophyTile:
	extends BaseButton

	var trophy_id: StringName = &""
	var earned: bool = false
	var is_medal: bool = false

	func _init() -> void:
		custom_minimum_size = ScreenTrophies.TILE
		focus_mode = Control.FOCUS_ALL

	func _ready() -> void:
		if not earned:
			return
		var label: Label = TabletKit.add_text(self, tr("TROPHY_" + String(trophy_id).to_upper()), 15, TabletKit.OFF_WHITE, &"ui_bold")
		label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		label.offset_top = -30.0
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _notification(what: int) -> void:
		if what in [NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT]:
			queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.13, 0.19) if earned else Color(0.06, 0.075, 0.11))
		draw_rect(Rect2(0.0, size.y - 34.0, size.x, 5.0), Color(0.36, 0.26, 0.15))
		draw_colored_polygon(PackedVector2Array([Vector2(size.x * 0.3, 0.0), Vector2(size.x * 0.45, 0.0), Vector2(size.x * 0.2, size.y - 34.0), Vector2(size.x * 0.05, size.y - 34.0)]), Color(1.0, 1.0, 1.0, 0.035))
		if earned:
			TrophyArt.draw(self, Rect2(size.x * 0.5 - 40.0, 10.0, 80.0, 80.0), trophy_id)
		if has_focus():
			draw_rect(Rect2(Vector2.ZERO, size), TabletKit.GOLD, false, 3.0)


## The old photo: a man in uniform at the station door. The one at the edge stays in the shade until the end.
class FatherPhoto:
	extends Control

	var found: bool = false
	var light: float = 0.0

	func _init() -> void:
		custom_minimum_size = ScreenTrophies.PHOTO
		size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.42, 0.29, 0.15))
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.62, 0.45, 0.24), false, 5.0)
		var paper: Rect2 = Rect2(Vector2.ZERO, size).grow(-16.0)
		if not found:
			draw_rect(paper, Color(0.25, 0.2, 0.15))
			return
		draw_rect(paper, Color(0.86, 0.79, 0.65))
		var view: Rect2 = paper.grow(-8.0)
		draw_rect(view, Color(0.68, 0.6, 0.47))
		draw_rect(Rect2(view.position + Vector2(24.0, 18.0), Vector2(view.size.x - 48.0, view.size.y * 0.8)), Color(0.55, 0.46, 0.35))
		draw_rect(Rect2(view.position + Vector2(view.size.x * 0.32, 66.0), Vector2(view.size.x * 0.36, view.size.y - 90.0)), Color(0.27, 0.22, 0.17))
		draw_rect(Rect2(view.position + Vector2(view.size.x * 0.2, 28.0), Vector2(view.size.x * 0.6, 24.0)), Color(0.24, 0.2, 0.16))
		draw_string(UIManager.get_font(&"title"), view.position + Vector2(view.size.x * 0.2 + 10.0, 46.0), StationData.text("TROPHIES_PHOTO_SIGN"), HORIZONTAL_ALIGNMENT_CENTER, view.size.x * 0.6 - 20.0, 16, Color(0.9, 0.84, 0.7))
		_man(view.position + Vector2(view.size.x * 0.5, view.size.y - 10.0), 1.0, Color(0.2, 0.18, 0.18), Color(0.8, 0.66, 0.5))
		var shade: Color = Color(0.2, 0.18, 0.18).lerp(Color(0.33, 0.28, 0.24), light)
		_man(view.position + Vector2(view.size.x * 0.88, view.size.y - 8.0), 0.92, shade, Color(0.32, 0.27, 0.22).lerp(Color(0.76, 0.63, 0.48), light))
		draw_rect(view, Color(0.5, 0.36, 0.15, 0.16))

	func _man(feet: Vector2, factor: float, cloth: Color, skin: Color) -> void:
		var h: float = 150.0 * factor
		draw_rect(Rect2(feet + Vector2(-13.0, -h * 0.46), Vector2(11.0, h * 0.46)), cloth.darkened(0.15))
		draw_rect(Rect2(feet + Vector2(2.0, -h * 0.46), Vector2(11.0, h * 0.46)), cloth.darkened(0.15))
		draw_colored_polygon(PackedVector2Array([feet + Vector2(-20.0, -h * 0.8), feet + Vector2(20.0, -h * 0.8), feet + Vector2(16.0, -h * 0.42), feet + Vector2(-16.0, -h * 0.42)]), cloth)
		draw_circle(feet + Vector2(0.0, -h * 0.89), h * 0.075, skin)
		draw_rect(Rect2(feet + Vector2(-14.0, -h * 1.0), Vector2(28.0, 8.0)), cloth.darkened(0.3))
		draw_rect(Rect2(feet + Vector2(-16.0, -h * 0.945), Vector2(32.0, 3.0)), Color(0.08, 0.07, 0.07))
		draw_circle(feet + Vector2(8.0, -h * 0.7), 3.0, Color(0.88, 0.84, 0.72))
