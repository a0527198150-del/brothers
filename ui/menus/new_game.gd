extends Control
## New-game screen (CLAUDE.md §8 stage-1 list): the officer's first name (default SLICE_NEWGAME_DEFAULT_FIRST,
## Yosef Chaim) and family name (default SLICE_NEWGAME_DEFAULT_FAMILY, Sagi), stored in GameState; "start" resets the game systems to a new game and opens the
## playable world (GameWorld: the South Quarter, start in the station lobby). Same look as the menus (partF),
## right-to-left, keyboard and gamepad navigable.

const SCREEN_NAME: StringName = &"new_game"
## The playable world (GameWorld.SCENE_PATH).
const GAME_WORLD_SCENE_PATH: String = "res://world/game/game_world.tscn"
const MAIN_MENU_SCENE_PATH: String = "res://ui/menus/main_menu.tscn"
const BACKGROUND_SHADER_PATH: String = "res://ui/menus/menu_background.gdshader"
const SILVER: Color = Color(0.753, 0.776, 0.808)
const OFF_WHITE: Color = Color(0.949, 0.949, 0.933)
const DIM: Color = Color(0.62, 0.66, 0.72)
const GOLD: Color = Color(0.851, 0.659, 0.239)
const NAVY: Color = Color(0.043, 0.075, 0.145)
const SIREN_RED: Color = Color(0.784, 0.063, 0.18)
const SIREN_BLUE: Color = Color(0.122, 0.373, 0.839)
const TOP_BAR_HEIGHT: float = 6.0
const CARD_WIDTH: float = 620.0
const FIELD_HEIGHT: float = 56.0
const FIELD_FONT_SIZE: int = 30
const NAME_MAX_LENGTH: int = 24

var first_name_edit: LineEdit
var family_name_edit: LineEdit
var start_button: Button
var back_button: Button
var _stick_state: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	start_button.pressed.connect(start_game)
	back_button.pressed.connect(_on_back)
	first_name_edit.text_submitted.connect(_on_first_submitted)
	family_name_edit.text_submitted.connect(_on_family_submitted)
	MenuFocus.link_vertical([first_name_edit, family_name_edit, start_button, back_button] as Array[Control])
	_focus_first.call_deferred()
	UIManager.push_screen(SCREEN_NAME)


func _focus_first() -> void:
	if first_name_edit.is_inside_tree():
		first_name_edit.grab_focus()


func _exit_tree() -> void:
	if UIManager.get_top_screen() == SCREEN_NAME:
		UIManager.pop_screen()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		_on_back()
	elif MenuFocus.handle_stick(event, get_viewport(), _stick_state):
		get_viewport().set_input_as_handled()


## Default first name of the officer (translated).
static func default_first_name() -> String:
	return TranslationServer.translate("SLICE_NEWGAME_DEFAULT_FIRST")


## Default family name of the officer (translated).
static func default_family_name() -> String:
	return TranslationServer.translate("SLICE_NEWGAME_DEFAULT_FAMILY")


## The names as typed; an empty field gives the default name.
func get_first_name() -> String:
	var text: String = first_name_edit.text.strip_edges()
	return text if not text.is_empty() else default_first_name()


func get_family_name() -> String:
	var text: String = family_name_edit.text.strip_edges()
	return text if not text.is_empty() else default_family_name()


## Stores the names, resets every game system to a new game and opens the playable world.
func start_game() -> void:
	apply_new_game(get_first_name(), get_family_name())
	get_tree().change_scene_to_file(GAME_WORLD_SCENE_PATH)


## New-game state: names in GameState, chapter 0, no flags, rank / money / crime / missions / radio from
## the start, the clock at the start hour.
static func apply_new_game(first_name: String, family_name: String) -> void:
	GameState.player_name = first_name
	GameState.player_family_name = family_name
	GameState.flags.clear()
	GameState.set_chapter(0)
	RankSystem.reset_state()
	EconomySystem.reset_state()
	CrimeSystem.reset_state()
	MissionManager.reset()
	RadioSystem.reset()
	CameraSystem.reset_state()
	TimeWeather.day = Constants.START_DAY
	StationOps.reset_state()
	CaseFiles.reset_state()
	OfficerForce.shared().reset_state()
	PartnerBond.shared().reset_state()
	TimeWeather.set_rain(false, true)
	TimeWeather.set_fog(false, true)
	var settings: SliceSettings = SliceSettings.new()
	TimeWeather.set_wetness_immediate(settings.new_game_wetness)
	TimeWeather.set_hour(settings.new_game_hour)
	TimeWeather.set_clock_paused(false)


func _build() -> void:
	var background: ColorRect = ColorRect.new()
	background.color = NAVY
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shader: Shader = load(BACKGROUND_SHADER_PATH) as Shader
	if shader != null:
		var shader_material: ShaderMaterial = ShaderMaterial.new()
		shader_material.shader = shader
		background.material = shader_material
	add_child(background)
	var bars: HBoxContainer = HBoxContainer.new()
	bars.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bars.add_theme_constant_override(&"separation", 0)
	add_child(bars)
	for color: Color in [SIREN_RED, SIREN_BLUE]:
		var bar: ColorRect = ColorRect.new()
		bar.color = color
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size = Vector2(0.0, TOP_BAR_HEIGHT)
		bars.add_child(bar)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(CARD_WIDTH, 0.0)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(NAVY.r, NAVY.g, NAVY.b, 0.86)
	style.border_color = Color(SILVER.r, SILVER.g, SILVER.b, 0.45)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.content_margin_left = 36.0
	style.content_margin_right = 36.0
	style.content_margin_top = 28.0
	style.content_margin_bottom = 28.0
	card.add_theme_stylebox_override(&"panel", style)
	center.add_child(card)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	card.add_child(column)
	var title: Label = _label(column, 48, &"title_black", OFF_WHITE, "SLICE_NEWGAME_TITLE")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var intro: Label = _label(column, 22, &"ui", SILVER, "SLICE_NEWGAME_INTRO")
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	intro.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(column, 22, &"ui_bold", GOLD, "SLICE_NEWGAME_FIRST_NAME")
	first_name_edit = _field(column, default_first_name())
	_label(column, 22, &"ui_bold", GOLD, "SLICE_NEWGAME_FAMILY_NAME")
	family_name_edit = _field(column, default_family_name())
	var hint: Label = _label(column, 18, &"ui", DIM, "SLICE_NEWGAME_HINT")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 16)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(row)
	start_button = _button(row, "SLICE_NEWGAME_START", 320.0)
	back_button = _button(row, "SLICE_NEWGAME_BACK", 180.0)


func _label(parent: Control, font_size: int, font_kind: StringName, color: Color, key: String) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_override(&"font", UIManager.get_font(font_kind))
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.text = tr(key)
	parent.add_child(label)
	return label


func _field(parent: Control, text: String) -> LineEdit:
	var edit: LineEdit = LineEdit.new()
	edit.text = text
	edit.max_length = NAME_MAX_LENGTH
	edit.custom_minimum_size = Vector2(0.0, FIELD_HEIGHT)
	edit.add_theme_font_override(&"font", UIManager.get_font(&"ui_bold"))
	edit.add_theme_font_size_override(&"font_size", FIELD_FONT_SIZE)
	edit.add_theme_color_override(&"font_color", OFF_WHITE)
	edit.select_all_on_focus = true
	edit.caret_blink = true
	parent.add_child(edit)
	return edit


func _button(parent: Control, key: String, width: float) -> Button:
	var button: Button = Button.new()
	button.text = tr(key)
	button.custom_minimum_size = Vector2(width, 0.0)
	button.add_theme_font_size_override(&"font_size", 30)
	button.add_theme_color_override(&"font_color", OFF_WHITE)
	parent.add_child(button)
	return button


func _on_first_submitted(_text: String) -> void:
	family_name_edit.grab_focus()


func _on_family_submitted(_text: String) -> void:
	start_game()


func _on_back() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE_PATH)
