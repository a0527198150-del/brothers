class_name SliceHud
extends CanvasLayer
## Status HUD of the first playable slice (partF colours, Hebrew, right-to-left): rank name and XP bar,
## station fund and personal money, the crime meter of the South Quarter (CrimeSystem tier colour), and the
## game clock. Sits in the physical top-left corner (the mission tracker uses the top right). Every value
## is its own Label, so numbers never mix with Hebrew inside one line (no BiDi reordering problems).

const LAYER: int = 18
const MARGIN: float = 18.0
const PANEL_WIDTH: float = 470.0
const BAR_HEIGHT: float = 10.0
## Text outline (px). 0: the navy panel behind the text gives the contrast, and an outline costs one more
## draw call per label (the HUD is part of the 500 draw calls of the low preset, CLAUDE.md §9).
const LABEL_OUTLINE: int = 0
const CRIME_BAR_WIDTH: float = 90.0
const CORNER_RADIUS: int = 10
const PANEL_ALPHA: float = 0.72
const GOLD: Color = Color(0.851, 0.659, 0.239)
const SILVER: Color = Color(0.753, 0.776, 0.808)
const NAVY: Color = Color(0.043, 0.075, 0.145)
const DIM: Color = Color(0.62, 0.66, 0.72)
const XP_COLOR: Color = Color(0.29, 0.56, 0.95)
const BAR_BACK: Color = Color(1.0, 1.0, 1.0, 0.12)
const DISTRICT_ID: StringName = &"south_quarter"
const REFRESH_S: float = 0.25
const THOUSANDS: int = 1000

var panel: PanelContainer
var rank_label: Label
var officer_label: Label
var xp_bar: ProgressBar
var xp_label: Label
var station_value: Label
var personal_value: Label
var district_label: Label
var crime_bar: ProgressBar
var crime_value: Label
var tier_label: Label
var day_label: Label
var time_label: Label

var _district: int = 0
var _refresh_s: float = 0.0


func _ready() -> void:
	layer = LAYER
	_district = maxi(0, CrimeSystem.get_district_index(DISTRICT_ID))
	var root: Control = Control.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Keep the physical left corner even though the project lays out right-to-left.
	root.layout_direction = Control.LAYOUT_DIRECTION_LTR
	add_child(root)
	panel = PanelContainer.new()
	panel.name = "StatusPanel"
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	panel.grow_horizontal = Control.GROW_DIRECTION_END
	panel.grow_vertical = Control.GROW_DIRECTION_END
	panel.position = Vector2(MARGIN, MARGIN)
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override(&"panel", _panel_style())
	root.add_child(panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 6)
	# The panel keeps its physical place (LTR); its content reads right-to-left.
	box.layout_direction = Control.LAYOUT_DIRECTION_RTL
	panel.add_child(box)
	# Rank and name.
	var rank_row: HBoxContainer = _row(box)
	rank_label = _label(rank_row, 26, &"title", GOLD)
	officer_label = _label(rank_row, 18, &"ui", SILVER)
	officer_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	officer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	# XP bar and numbers.
	xp_bar = _bar(box, XP_COLOR, 0.0)
	xp_label = _label(box, 16, &"ui", DIM)
	# Money.
	var money_row: HBoxContainer = _row(box)
	_label(money_row, 18, &"ui", SILVER, "SLICE_HUD_STATION")
	station_value = _label(money_row, 20, &"ui_bold", Constants.UI_COLOR_TEXT)
	_spacer(money_row)
	_label(money_row, 18, &"ui", SILVER, "SLICE_HUD_PERSONAL")
	personal_value = _label(money_row, 20, &"ui_bold", Constants.UI_COLOR_TEXT)
	# Crime meter of the district.
	var crime_row: HBoxContainer = _row(box)
	district_label = _label(crime_row, 18, &"ui_bold", SILVER)
	crime_bar = _bar(crime_row, Color.RED, CRIME_BAR_WIDTH)
	crime_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	crime_value = _label(crime_row, 18, &"ui_bold", Constants.UI_COLOR_TEXT)
	tier_label = _label(crime_row, 18, &"ui_bold", Color.RED)
	# Clock.
	var clock_row: HBoxContainer = _row(box)
	day_label = _label(clock_row, 18, &"ui", SILVER)
	time_label = _label(clock_row, 20, &"ui_bold", Constants.UI_COLOR_TEXT)
	RankSystem.xp_gained.connect(_on_changed_2)
	RankSystem.rank_up.connect(_on_changed_1)
	EconomySystem.funds_changed.connect(_on_changed_2)
	CrimeSystem.crime_changed.connect(_on_crime_changed)
	refresh()


func _process(delta: float) -> void:
	_refresh_s -= delta
	if _refresh_s <= 0.0:
		_refresh_s = REFRESH_S
		_refresh_clock()


## Reads every value again from the systems.
func refresh() -> void:
	rank_label.text = tr(RankSystem.get_rank_name_key())
	var first: String = GameState.player_name
	var family: String = GameState.player_family_name
	officer_label.text = tr("SLICE_HUD_OFFICER").format({"first": first, "family": family}) \
			if not first.is_empty() else ""
	var top: bool = RankSystem.rank >= RankSystem.get_max_rank()
	xp_bar.value = RankSystem.get_progress_to_next_rank() * 100.0
	if top:
		xp_label.text = tr("SLICE_HUD_XP_TOP").format({"xp": format_number(RankSystem.xp)})
	else:
		var next_xp: int = RankSystem.get_xp_required(RankSystem.rank + 1)
		xp_label.text = tr("SLICE_HUD_XP").format({"xp": format_number(RankSystem.xp),
				"next": format_number(next_xp)})
	station_value.text = format_money(EconomySystem.station_funds)
	personal_value.text = format_money(EconomySystem.personal_funds)
	_refresh_crime()
	_refresh_clock()
	_place_panel.call_deferred()


## Keeps the panel in the physical top-left corner after its content changed size (a growing panel
## would otherwise grow toward the screen edge in the right-to-left project layout).
func _place_panel() -> void:
	if panel == null:
		return
	panel.size = panel.get_combined_minimum_size()
	panel.position = Vector2(MARGIN, MARGIN)


func _refresh_crime() -> void:
	if district_label == null:
		return
	district_label.text = tr(CrimeSystem.get_district_name_key(_district))
	var crime: float = CrimeSystem.get_crime(_district)
	var tier: int = CrimeSystem.get_tier(_district)
	var color: Color = CrimeSystem.get_tier_color(tier)
	crime_bar.value = crime
	(crime_bar.get_theme_stylebox(&"fill") as StyleBoxFlat).bg_color = color
	crime_value.text = str(roundi(crime))
	tier_label.text = tr(CrimeSystem.get_tier_name_key(tier))
	tier_label.add_theme_color_override(&"font_color", color)


func _refresh_clock() -> void:
	day_label.text = tr("SLICE_HUD_DAY").format({"day": TimeWeather.day})
	time_label.text = TimeWeather.get_time_string()


## 12345 -> "12,345" (Latin digits, thousands with commas, minus sign in front).
static func format_number(value: int) -> String:
	var digits: String = str(absi(value))
	var out: String = ""
	var count: int = 0
	for i: int in range(digits.length() - 1, -1, -1):
		out = digits[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return ("-" + out) if value < 0 else out


## 5000 -> "$5,000"; -200 -> "-$200". One left-to-right run, safe inside a right-to-left line.
static func format_money(value: int) -> String:
	var text: String = "$" + format_number(absi(value))
	return ("-" + text) if value < 0 else text


func _panel_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(NAVY.r, NAVY.g, NAVY.b, PANEL_ALPHA)
	style.border_color = Color(SILVER.r, SILVER.g, SILVER.b, 0.35)
	style.set_border_width_all(1)
	style.set_corner_radius_all(CORNER_RADIUS)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	return style


func _row(parent: Control) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(row)
	return row


func _spacer(parent: Control) -> void:
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(spacer)


func _label(parent: Control, font_size: int, font_kind: StringName, color: Color, key: String = "") -> Label:
	var label: Label = Label.new()
	label.add_theme_font_override(&"font", UIManager.get_font(font_kind))
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_outline_color", Color(0.0, 0.0, 0.0, 0.8))
	label.add_theme_constant_override(&"outline_size", LABEL_OUTLINE)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not key.is_empty():
		label.text = tr(key)
	parent.add_child(label)
	return label


func _bar(parent: Control, color: Color, width: float) -> ProgressBar:
	var bar: ProgressBar = ProgressBar.new()
	bar.show_percentage = false
	bar.min_value = 0.0
	bar.max_value = 100.0
	bar.custom_minimum_size = Vector2(width, BAR_HEIGHT)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var back: StyleBoxFlat = StyleBoxFlat.new()
	back.bg_color = BAR_BACK
	back.set_corner_radius_all(4)
	var fill: StyleBoxFlat = StyleBoxFlat.new()
	fill.bg_color = color
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override(&"background", back)
	bar.add_theme_stylebox_override(&"fill", fill)
	parent.add_child(bar)
	return bar


func _on_changed_1(_a: int) -> void:
	refresh()


func _on_changed_2(_a: int, _b: int) -> void:
	refresh()


## The crime meter shows the quarter the officer is in (GameWorld calls this when he crosses into another one).
func show_district(index: int) -> void:
	if index < 0 or index == _district:
		return
	_district = index
	refresh()


func _on_crime_changed(district: int, _value: float) -> void:
	if district == _district:
		_refresh_crime()
