class_name SettingsKit
extends RefCounted
## Shared look of the settings, pause and save/load screens: the main menu's navy background with the
## siren bars, a framed panel, labels and buttons in the same fonts and colours. Static helpers only.

const BACKGROUND_SHADER_PATH: String = "res://ui/menus/menu_background.gdshader"
const SILVER: Color = Color(0.753, 0.776, 0.808)
const OFF_WHITE: Color = Color(0.949, 0.949, 0.933)
const DIM: Color = Color(0.62, 0.66, 0.72)
const GOLD: Color = Color(0.93, 0.78, 0.36)
const WARN: Color = Color(0.98, 0.62, 0.32)
const SIREN_RED: Color = Color(0.784, 0.063, 0.18)
const SIREN_BLUE: Color = Color(0.122, 0.373, 0.839)
const NAVY: Color = Color(0.043, 0.075, 0.145)
const PANEL_COLOR: Color = Color(0.055, 0.09, 0.17, 0.96)
const ROW_COLOR: Color = Color(0.09, 0.13, 0.22, 0.95)
const DIM_OVERLAY: Color = Color(0.0, 0.02, 0.06, 0.72)
const TOP_BAR_HEIGHT: float = 6.0
const PANEL_RADIUS: int = 10
const PANEL_MARGIN: int = 22
const BUTTON_FONT_SIZE: int = 26
const TEXT_SIZE: int = 22
const SMALL_SIZE: int = 18
const HEADER_SIZE: int = 40


## Full-screen background: the main menu's navy shader (or a dim overlay over the game) and siren bars.
static func add_background(parent: Control, over_game: bool) -> void:
	var background: ColorRect = ColorRect.new()
	background.name = "Background"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_STOP
	if over_game:
		background.color = DIM_OVERLAY
	else:
		background.color = NAVY
		var shader: Shader = load(BACKGROUND_SHADER_PATH) as Shader
		if shader != null:
			var shader_material: ShaderMaterial = ShaderMaterial.new()
			shader_material.shader = shader
			background.material = shader_material
	parent.add_child(background)
	var bars: HBoxContainer = HBoxContainer.new()
	bars.name = "SirenBars"
	bars.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bars.custom_minimum_size = Vector2(0.0, TOP_BAR_HEIGHT)
	bars.add_theme_constant_override(&"separation", 0)
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(bars)
	for color: Color in [SIREN_RED, SIREN_BLUE]:
		var bar: ColorRect = ColorRect.new()
		bar.color = color
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size = Vector2(0.0, TOP_BAR_HEIGHT)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bars.add_child(bar)


## A framed dark panel style (silver border like the badge).
static func panel_style(color: Color = PANEL_COLOR) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(SILVER, 0.55)
	style.set_border_width_all(2)
	style.set_corner_radius_all(PANEL_RADIUS)
	style.set_content_margin_all(PANEL_MARGIN)
	return style


## A PanelContainer with panel_style(), added to [param parent].
static func add_panel(parent: Control, color: Color = PANEL_COLOR) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", panel_style(color))
	parent.add_child(panel)
	return panel


## A label in one of UIManager's fonts. [param key] is a strings.csv key ("" = no text yet).
static func add_label(parent: Control, key: String, font_size: int = TEXT_SIZE, font_kind: StringName = &"ui",
		color: Color = OFF_WHITE) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_override(&"font", UIManager.get_font(font_kind))
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	if not key.is_empty():
		label.text = label.tr(key)
	parent.add_child(label)
	return label


## A screen header in Rubik with an outline (like the main menu title, smaller).
static func add_header(parent: Control, key: String) -> Label:
	var header: Label = add_label(parent, key, HEADER_SIZE, &"title_black", OFF_WHITE)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_color_override(&"font_outline_color", Color.BLACK)
	header.add_theme_constant_override(&"outline_size", 8)
	return header


## A menu button in Heebo bold.
static func add_button(parent: Control, key: String, min_width: float = 0.0, font_size: int = BUTTON_FONT_SIZE) -> Button:
	var button: Button = Button.new()
	button.add_theme_font_override(&"font", UIManager.get_font(&"ui_bold"))
	button.add_theme_font_size_override(&"font_size", font_size)
	button.custom_minimum_size = Vector2(min_width, 0.0)
	button.focus_mode = Control.FOCUS_ALL
	if not key.is_empty():
		button.text = button.tr(key)
	parent.add_child(button)
	return button


## Small dim note text that wraps.
static func add_note(parent: Control, key: String, color: Color = DIM) -> Label:
	var note: Label = add_label(parent, key, SMALL_SIZE, &"ui", color)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return note


## Gives an OptionButton the theme's Button boxes (the default OptionButton look is plain grey).
static func style_option_button(option: OptionButton) -> void:
	var theme: Theme = UIManager.game_theme
	if theme == null:
		return
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled"]:
		if theme.has_stylebox(state, &"Button"):
			option.add_theme_stylebox_override(state, theme.get_stylebox(state, &"Button"))


## A visible slider track (silver) with a gold filled part.
static func style_slider(slider: Slider) -> void:
	var track: StyleBoxFlat = StyleBoxFlat.new()
	track.bg_color = Color(SILVER, 0.28)
	track.set_corner_radius_all(3)
	track.content_margin_top = 3.0
	track.content_margin_bottom = 3.0
	slider.add_theme_stylebox_override(&"slider", track)
	var fill: StyleBoxFlat = track.duplicate() as StyleBoxFlat
	fill.bg_color = Color(GOLD, 0.85)
	slider.add_theme_stylebox_override(&"grabber_area", fill)
	slider.add_theme_stylebox_override(&"grabber_area_highlight", fill)


## Quiet background for the TabContainer pages (matches the navy panel instead of the default grey).
static func tab_panel_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.0, 0.0, 0.0, 0.2)
	style.border_color = Color(SILVER, 0.25)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(6)
	return style
