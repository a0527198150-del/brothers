extends Node
## UIManager (autoload): builds the global Theme at startup and applies it to the root window, keeps the
## screen stack, and hands fonts to other systems (Label3D signs, SubViewport sign textures, overlays).
##
## Fonts (SIL OFL, Fontsource subsets in assets/fonts/): every font is a FontVariation whose base is the
## Hebrew subset, with fallbacks: same family Latin subset (digits, punctuation, Latin letters, en dash),
## then Assistant Hebrew + Latin as the backup family. Kinds: &"ui" (Heebo 400), &"ui_bold" (Heebo 700),
## &"ui_black" (Heebo 900), &"title" (Rubik 700), &"title_black" (Rubik 900), &"title_regular" (Rubik 400).
## Theme type variations: "TitleLabel" (Rubik, big, outlined), "HeaderLabel" (Rubik), "SmallLabel",
## "BigButton". The root layout direction is RTL (project setting), so containers flow right-to-left.
## Label3D does not read this Theme: set label_3d.font = UIManager.get_font(&"ui") (or &"title").

signal screen_opened(screen_name: StringName)
signal screen_closed(screen_name: StringName)
signal theme_ready

const FONT_KIND_UI: StringName = &"ui"
const FONT_KIND_UI_BOLD: StringName = &"ui_bold"
const FONT_KIND_UI_BLACK: StringName = &"ui_black"
const FONT_KIND_TITLE: StringName = &"title"
const FONT_KIND_TITLE_BLACK: StringName = &"title_black"
const FONT_KIND_TITLE_REGULAR: StringName = &"title_regular"

const THEME_TYPE_TITLE: StringName = &"TitleLabel"
const THEME_TYPE_HEADER: StringName = &"HeaderLabel"
const THEME_TYPE_SMALL: StringName = &"SmallLabel"
const THEME_TYPE_BIG_BUTTON: StringName = &"BigButton"

const FONT_DIR: String = "res://assets/fonts/"
const FONT_EXTENSION: String = ".woff2"
## Font kind -> files (without extension). The first file is the base font, the rest are fallbacks in order.
const FONT_STACKS: Dictionary = {
	FONT_KIND_UI: ["heebo-hebrew-400-normal", "heebo-latin-400-normal",
			"assistant-hebrew-400-normal", "assistant-latin-400-normal"],
	FONT_KIND_UI_BOLD: ["heebo-hebrew-700-normal", "heebo-latin-700-normal",
			"assistant-hebrew-700-normal", "assistant-latin-700-normal"],
	FONT_KIND_UI_BLACK: ["heebo-hebrew-900-normal", "heebo-latin-900-normal",
			"assistant-hebrew-700-normal", "assistant-latin-700-normal"],
	FONT_KIND_TITLE: ["rubik-hebrew-700-normal", "rubik-latin-700-normal",
			"heebo-hebrew-700-normal", "heebo-latin-700-normal"],
	FONT_KIND_TITLE_BLACK: ["rubik-hebrew-900-normal", "rubik-latin-900-normal",
			"heebo-hebrew-900-normal", "heebo-latin-900-normal"],
	FONT_KIND_TITLE_REGULAR: ["rubik-hebrew-400-normal", "rubik-latin-400-normal",
			"heebo-hebrew-400-normal", "heebo-latin-400-normal"],
}

## The global Theme (also set on get_tree().root.theme).
var game_theme: Theme = null
## Names of the open screens, last = top.
var stack: Array[StringName] = []
var _fonts: Dictionary = {}


func _ready() -> void:
	_build_fonts()
	game_theme = build_theme()
	get_tree().root.theme = game_theme
	ThemeDB.fallback_font = get_font(FONT_KIND_UI)
	ThemeDB.fallback_font_size = Constants.UI_FONT_SIZE_DEFAULT
	theme_ready.emit()


## Returns the font of one kind (see FONT_KIND_*). Unknown kinds return the UI font.
func get_font(kind: StringName) -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	return _fonts.get(FONT_KIND_UI, null)


## Builds a new Theme from the loaded fonts and Constants.UI_* values.
func build_theme() -> Theme:
	var theme: Theme = Theme.new()
	theme.default_font = get_font(FONT_KIND_UI)
	theme.default_font_size = Constants.UI_FONT_SIZE_DEFAULT

	theme.set_color(&"font_color", &"Label", Constants.UI_COLOR_TEXT)

	var bold: Font = get_font(FONT_KIND_UI_BOLD)
	for button_type: StringName in [&"Button", &"OptionButton", &"MenuButton"]:
		theme.set_font(&"font", button_type, bold)
		theme.set_font_size(&"font_size", button_type, Constants.UI_FONT_SIZE_BUTTON)
		theme.set_stylebox(&"normal", button_type, _flat_box(Constants.UI_COLOR_BUTTON))
		theme.set_stylebox(&"hover", button_type, _flat_box(Constants.UI_COLOR_BUTTON_HOVER))
		theme.set_stylebox(&"pressed", button_type, _flat_box(Constants.UI_COLOR_BUTTON_PRESSED))
		theme.set_stylebox(&"disabled", button_type, _flat_box(Constants.UI_COLOR_BUTTON.darkened(0.4)))
		theme.set_stylebox(&"focus", button_type, _focus_box())
		theme.set_color(&"font_color", button_type, Constants.UI_COLOR_TEXT)
		theme.set_color(&"font_hover_color", button_type, Color.WHITE)
		theme.set_color(&"font_pressed_color", button_type, Constants.UI_COLOR_SILVER)
		theme.set_color(&"font_focus_color", button_type, Color.WHITE)
		theme.set_color(&"font_disabled_color", button_type, Constants.UI_COLOR_TEXT_DIM)

	for toggle_type: StringName in [&"CheckBox", &"CheckButton"]:
		theme.set_font(&"font", toggle_type, get_font(FONT_KIND_UI))
		theme.set_font_size(&"font_size", toggle_type, Constants.UI_FONT_SIZE_DEFAULT)
		theme.set_color(&"font_color", toggle_type, Constants.UI_COLOR_TEXT)

	for panel_type: StringName in [&"Panel", &"PanelContainer"]:
		theme.set_stylebox(&"panel", panel_type, _flat_box(Constants.UI_COLOR_PANEL))

	theme.set_type_variation(THEME_TYPE_TITLE, &"Label")
	theme.set_font(&"font", THEME_TYPE_TITLE, get_font(FONT_KIND_TITLE))
	theme.set_font_size(&"font_size", THEME_TYPE_TITLE, Constants.UI_FONT_SIZE_TITLE)
	theme.set_color(&"font_color", THEME_TYPE_TITLE, Constants.UI_COLOR_SILVER)
	theme.set_color(&"font_outline_color", THEME_TYPE_TITLE, Color.BLACK)
	theme.set_constant(&"outline_size", THEME_TYPE_TITLE, Constants.UI_OUTLINE_SIZE_TITLE)

	theme.set_type_variation(THEME_TYPE_HEADER, &"Label")
	theme.set_font(&"font", THEME_TYPE_HEADER, get_font(FONT_KIND_TITLE))
	theme.set_font_size(&"font_size", THEME_TYPE_HEADER, Constants.UI_FONT_SIZE_HEADER)
	theme.set_color(&"font_color", THEME_TYPE_HEADER, Constants.UI_COLOR_TEXT)

	theme.set_type_variation(THEME_TYPE_SMALL, &"Label")
	theme.set_font_size(&"font_size", THEME_TYPE_SMALL, Constants.UI_FONT_SIZE_SMALL)
	theme.set_color(&"font_color", THEME_TYPE_SMALL, Constants.UI_COLOR_TEXT_DIM)

	theme.set_type_variation(THEME_TYPE_BIG_BUTTON, &"Button")
	theme.set_font_size(&"font_size", THEME_TYPE_BIG_BUTTON, Constants.UI_FONT_SIZE_LARGE)
	return theme


## Pushes a screen name on the stack and emits screen_opened.
func push_screen(screen_name: StringName) -> void:
	stack.append(screen_name)
	screen_opened.emit(screen_name)


## Pops the top screen (if any), emits screen_closed and returns its name.
func pop_screen() -> StringName:
	if stack.is_empty():
		return &""
	var screen_name: StringName = stack.pop_back()
	screen_closed.emit(screen_name)
	return screen_name


## Name of the top screen, or &"" when no screen is open.
func get_top_screen() -> StringName:
	return stack.back() if not stack.is_empty() else &""


func _build_fonts() -> void:
	for kind: StringName in FONT_STACKS.keys():
		var files: Array = FONT_STACKS[kind]
		var font: FontVariation = _make_font(files)
		if font != null:
			_fonts[kind] = font


func _make_font(files: Array) -> FontVariation:
	var loaded: Array[Font] = []
	for file_name: String in files:
		var path: String = FONT_DIR + file_name + FONT_EXTENSION
		var font_file: FontFile = load(path) as FontFile
		if font_file == null:
			push_error("UIManager: font missing: %s" % path)
			continue
		loaded.append(font_file)
	if loaded.is_empty():
		return null
	var variation: FontVariation = FontVariation.new()
	variation.base_font = loaded[0]
	variation.fallbacks = loaded.slice(1)
	return variation


func _flat_box(color: Color) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(Constants.UI_CORNER_RADIUS)
	box.set_content_margin_all(Constants.UI_BUTTON_PADDING)
	return box


func _focus_box() -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = Constants.UI_COLOR_ACCENT
	box.set_border_width_all(2)
	box.set_corner_radius_all(Constants.UI_CORNER_RADIUS)
	return box
