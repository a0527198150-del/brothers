class_name BenchmarkResultsScreen
extends Control
## Big, clear results screen of the automatic benchmark: recommended level, a table with one column per
## quality level, the machine, and buttons (copy report, save to file, run again, back to the menu).
## It only shows data and emits signals; the benchmark scene does the work.

signal copy_requested
signal save_requested
signal run_again_requested
signal back_requested

const BACKGROUND: Color = Color(0.106, 0.165, 0.29, 1.0)
const CARD: Color = Color(0.06, 0.09, 0.17, 0.95)
const SILVER: Color = Color(0.753, 0.776, 0.808)
const GOLD: Color = Color(0.831, 0.655, 0.173)
const GOOD: Color = Color(0.247, 0.639, 0.302)
const OKAY: Color = Color(0.91, 0.773, 0.278)
const BAD: Color = Color(0.784, 0.063, 0.18)
const SIREN_BLUE: Color = Color(0.122, 0.373, 0.839)
const OUTER_MARGIN_PX: int = 28
const CARD_MARGIN_PX: int = 18
const VALUE_FONT_SIZE: int = 30
const LABEL_FONT_SIZE: int = 22
const RECOMMEND_FONT_SIZE: int = 44
const TABLE_H_SEPARATION: int = 40
const TABLE_V_SEPARATION: int = 6
const OKAY_FPS_RATIO: float = 0.66
const BAR_HEIGHT_PX: float = 6.0
const TABLE_STRETCH_RATIO: float = 1.6

var status_label: Label = null
var copy_button: Button = null
var _stick_state: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _unhandled_input(event: InputEvent) -> void:
	if MenuFocus.handle_stick(event, get_viewport(), _stick_state):
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		back_requested.emit()


## Fills the screen. [param results]: one Dictionary per run (see BenchmarkReport); [param system]:
## BenchmarkReport.collect_system_info().
func show_results(results: Array[Dictionary], system: Dictionary) -> void:
	for child: Node in get_children():
		child.queue_free()
	var background: ColorRect = ColorRect.new()
	background.color = BACKGROUND
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	var bar: HBoxContainer = HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.custom_minimum_size = Vector2(0.0, BAR_HEIGHT_PX)
	bar.add_theme_constant_override(&"separation", 0)
	for colour: Color in [BAD, SIREN_BLUE]:
		var half: ColorRect = ColorRect.new()
		half.color = colour
		half.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.add_child(half)
	add_child(bar)
	var margin: MarginContainer = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		margin.add_theme_constant_override(side, OUTER_MARGIN_PX)
	add_child(margin)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", CARD_MARGIN_PX)
	margin.add_child(column)

	var header: HBoxContainer = HBoxContainer.new()
	column.add_child(header)
	var title: Label = Label.new()
	title.text = tr(&"BENCH_RESULTS_TITLE")
	title.theme_type_variation = &"TitleLabel"
	title.add_theme_font_size_override(&"font_size", Constants.UI_FONT_SIZE_HEADER + 8)
	header.add_child(title)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var recommend: Label = Label.new()
	var level: int = BenchmarkReport.recommend_level(results)
	recommend.text = tr(&"BENCH_RECOMMENDED").format({"level": BenchmarkReport.level_name(level)})
	recommend.add_theme_font_override(&"font", UIManager.get_font(&"title_black"))
	recommend.add_theme_font_size_override(&"font_size", RECOMMEND_FONT_SIZE)
	recommend.add_theme_color_override(&"font_color", GOLD)
	recommend.add_theme_color_override(&"font_outline_color", Color.BLACK)
	recommend.add_theme_constant_override(&"outline_size", 4)
	header.add_child(recommend)
	if BenchmarkReport.is_weak_machine(results):
		column.add_child(_small(tr(&"TOOLS_BENCH_WEAK_MACHINE"), OKAY))

	var cards: HBoxContainer = HBoxContainer.new()
	cards.add_theme_constant_override(&"separation", CARD_MARGIN_PX)
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(cards)
	var table_card: PanelContainer = _card(_build_table(results))
	table_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table_card.size_flags_stretch_ratio = TABLE_STRETCH_RATIO
	cards.add_child(table_card)
	var system_card: PanelContainer = _card(_build_system(system))
	system_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.add_child(system_card)

	var buttons: HBoxContainer = HBoxContainer.new()
	buttons.add_theme_constant_override(&"separation", CARD_MARGIN_PX)
	column.add_child(buttons)
	copy_button = _button(tr(&"REPORT_COPY"), copy_requested)
	buttons.add_child(copy_button)
	buttons.add_child(_button(tr(&"TOOLS_REPORT_SAVE"), save_requested))
	buttons.add_child(_button(tr(&"BENCH_RUN_AGAIN"), run_again_requested))
	buttons.add_child(_button(tr(&"MENU_BACK_TO_MENU"), back_requested))
	status_label = _small("", Constants.UI_COLOR_TEXT)
	column.add_child(status_label)
	copy_button.grab_focus.call_deferred()


## Shows a one-line message under the buttons (copied / saved / error).
func set_status(text: String) -> void:
	if status_label != null:
		status_label.text = text


func _build_table(results: Array[Dictionary]) -> Control:
	var grid: GridContainer = GridContainer.new()
	grid.columns = results.size() + 1
	grid.add_theme_constant_override(&"h_separation", TABLE_H_SEPARATION)
	grid.add_theme_constant_override(&"v_separation", TABLE_V_SEPARATION)
	grid.add_child(_cell(tr(&"BENCH_LEVEL"), LABEL_FONT_SIZE, SILVER))
	for result: Dictionary in results:
		grid.add_child(_cell(BenchmarkReport.level_name(BenchmarkReport.whole(result, "level", 0)), VALUE_FONT_SIZE, SILVER, true))
	_add_row(grid, "BENCH_AVG_FPS", results, "avg_fps", "%.1f", true)
	_add_row(grid, "BENCH_LOW_1", results, "low_1_fps", "%.1f", true)
	_add_row(grid, "BENCH_FRAME_TIME_MAX", results, "max_frame_ms", "%.1f", false)
	_add_row(grid, "BENCH_DRAW_CALLS", results, "draw_calls_avg", "%.0f", false)
	_add_row(grid, "TOOLS_BENCH_PRIMITIVES", results, "primitives_avg", "%.0f", false)
	_add_row(grid, "BENCH_VRAM", results, "video_mem_max_mb", "%.0f", false)
	return grid


func _add_row(grid: GridContainer, label_key: String, results: Array[Dictionary], field: String,
		number_format: String, colour_by_fps: bool) -> void:
	grid.add_child(_cell(tr(label_key), LABEL_FONT_SIZE, Constants.UI_COLOR_TEXT_DIM))
	for result: Dictionary in results:
		var value: float = BenchmarkReport.num(result, field)
		var colour: Color = Constants.UI_COLOR_TEXT
		if colour_by_fps:
			colour = _fps_colour(value)
		grid.add_child(_cell(number_format % value, VALUE_FONT_SIZE, colour, true))


func _fps_colour(fps: float) -> Color:
	if fps >= Constants.AUTO_QUALITY_TARGET_FPS:
		return GOOD
	if fps >= Constants.AUTO_QUALITY_TARGET_FPS * OKAY_FPS_RATIO:
		return OKAY
	return BAD


func _build_system(system: Dictionary) -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", TABLE_V_SEPARATION * 2)
	var heading: Label = _small(tr(&"TOOLS_REPORT_SECTION_SYSTEM"), SILVER)
	heading.add_theme_font_override(&"font", UIManager.get_font(&"title"))
	heading.add_theme_font_size_override(&"font_size", LABEL_FONT_SIZE + 4)
	column.add_child(heading)
	column.add_child(_small(BenchmarkReport.report_line("BENCH_GPU", BenchmarkReport.ltr(BenchmarkReport.gpu_text(system))), Constants.UI_COLOR_TEXT))
	column.add_child(_small(BenchmarkReport.report_line("BENCH_CPU", tr(&"TOOLS_REPORT_CPU_VALUE").format(
			{"name": BenchmarkReport.ltr(str(system.get("cpu", ""))), "count": system.get("cpu_count", 0)})), Constants.UI_COLOR_TEXT))
	column.add_child(_small(BenchmarkReport.report_line("BENCH_SYSTEM_RAM", tr(&"TOOLS_REPORT_RAM_VALUE").format({
		"total": BenchmarkReport.gb_text(BenchmarkReport.whole(system, "ram_total_bytes", -1)),
		"available": BenchmarkReport.gb_text(BenchmarkReport.whole(system, "ram_available_bytes", -1)),
	})), Constants.UI_COLOR_TEXT))
	column.add_child(_small(BenchmarkReport.report_line("BENCH_OS", BenchmarkReport.ltr("%s %s" % [system.get("os", ""),
			system.get("os_version", "")])), Constants.UI_COLOR_TEXT))
	column.add_child(_small(BenchmarkReport.report_line("BENCH_RESOLUTION", BenchmarkReport.ltr(str(system.get("screen", "")))),
			Constants.UI_COLOR_TEXT))
	return column


func _card(content: Control) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = CARD
	box.border_color = SILVER.darkened(0.4)
	box.set_border_width_all(1)
	box.set_corner_radius_all(Constants.UI_CORNER_RADIUS)
	box.set_content_margin_all(CARD_MARGIN_PX)
	panel.add_theme_stylebox_override(&"panel", box)
	panel.add_child(content)
	return panel


func _cell(text: String, font_size: int, colour: Color, centred: bool = false) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", colour)
	if centred:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_override(&"font", UIManager.get_font(&"ui_black"))
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _small(text: String, colour: Color) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_size_override(&"font_size", Constants.UI_FONT_SIZE_SMALL + 2)
	label.add_theme_color_override(&"font_color", colour)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _button(text: String, emitted: Signal) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, 58.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(func() -> void: emitted.emit())
	return button
