extends Control
## Main menu of stage 1 (partF look, same as the stage-0 menu): badge, title, and four buttons –
## new game, continue (only with a save), hardware check (the stage-0 menu) and exit. Right-to-left,
## keyboard and gamepad navigable. Built in code from a tiny root scene. All text through tr().

const SCREEN_NAME: StringName = &"main_menu"
const NEW_GAME_SCENE_PATH: String = "res://ui/menus/new_game.tscn"
## The playable world (GameWorld.SCENE_PATH): "continue" loads the save, then opens it (GameWorld puts the
## officer back from the save's world state).
const GAME_WORLD_SCENE_PATH: String = "res://world/game/game_world.tscn"
const BADGE_SVG_PATH: String = "res://icon.svg"
const BADGE_SVG_SCALE: float = 1.6
const BACKGROUND_SHADER_PATH: String = "res://ui/menus/menu_background.gdshader"
const SILVER: Color = Color(0.753, 0.776, 0.808)
const OFF_WHITE: Color = Color(0.949, 0.949, 0.933)
const DIM: Color = Color(0.62, 0.66, 0.72)
const SIREN_RED: Color = Color(0.784, 0.063, 0.18)
const SIREN_BLUE: Color = Color(0.122, 0.373, 0.839)
const NAVY: Color = Color(0.043, 0.075, 0.145)
const TOP_BAR_HEIGHT: float = 6.0
const BUTTON_WIDTH: float = 420.0
const BADGE_SIZE: float = 110.0
const TITLE_SIZE: int = 60
const SUBTITLE_SIZE: int = 24
const BUTTON_FONT_SIZE: int = 28

var new_game_button: Button
var continue_button: Button
var hardware_button: Button
var exit_button: Button
var status_label: Label
var _stick_state: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	continue_button.disabled = find_save_slot() < 0
	_apply_texts()
	new_game_button.pressed.connect(_on_new_game)
	continue_button.pressed.connect(_on_continue)
	hardware_button.pressed.connect(_on_hardware)
	exit_button.pressed.connect(_on_exit)
	MenuFocus.link_vertical([new_game_button, continue_button, hardware_button, exit_button] as Array[Control])
	_focus_first.call_deferred()
	UIManager.push_screen(SCREEN_NAME)


func _focus_first() -> void:
	if new_game_button.is_inside_tree():
		new_game_button.grab_focus()


func _exit_tree() -> void:
	if UIManager.get_top_screen() == SCREEN_NAME:
		UIManager.pop_screen()


func _unhandled_input(event: InputEvent) -> void:
	if MenuFocus.handle_stick(event, get_viewport(), _stick_state):
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_apply_texts()


## The newest slot with a save (autosave first), or -1 when there is none.
static func find_save_slot() -> int:
	if SaveSystem.has_save(SaveSystem.AUTOSAVE_SLOT):
		return SaveSystem.AUTOSAVE_SLOT
	for slot_number: int in range(1, Constants.MANUAL_SAVE_SLOTS + 1):
		if SaveSystem.has_save(slot_number):
			return slot_number
	return -1


func _build() -> void:
	var background: ColorRect = ColorRect.new()
	background.name = "Background"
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
	bars.custom_minimum_size = Vector2(0.0, TOP_BAR_HEIGHT)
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
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(column)
	var badge: TextureRect = TextureRect.new()
	badge.texture = _load_badge_texture()
	badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	badge.custom_minimum_size = Vector2(BADGE_SIZE, BADGE_SIZE)
	column.add_child(badge)
	var title: Label = _label(column, TITLE_SIZE, &"title_black", OFF_WHITE, "GAME_TITLE")
	title.add_theme_color_override(&"font_outline_color", Color.BLACK)
	title.add_theme_constant_override(&"outline_size", 10)
	_label(column, SUBTITLE_SIZE, &"title", SILVER, "SLICE_MENU_SUBTITLE")
	var gap: Control = Control.new()
	gap.custom_minimum_size = Vector2(0.0, 4.0)
	column.add_child(gap)
	new_game_button = _button(column)
	continue_button = _button(column)
	hardware_button = _button(column)
	exit_button = _button(column)
	status_label = _label(column, 20, &"ui", DIM, "")
	var version: Label = Label.new()
	version.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	version.offset_top = -40.0
	version.offset_bottom = -12.0
	version.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	version.add_theme_color_override(&"font_color", DIM)
	version.add_theme_font_size_override(&"font_size", 18)
	version.text = tr(&"GAME_VERSION_LABEL").format({"version": Constants.GAME_VERSION})
	add_child(version)


func _apply_texts() -> void:
	new_game_button.text = tr(&"SLICE_MENU_NEW_GAME")
	continue_button.text = tr(&"SLICE_MENU_CONTINUE")
	hardware_button.text = tr(&"SLICE_MENU_HARDWARE")
	exit_button.text = tr(&"SLICE_MENU_EXIT")
	if continue_button.disabled:
		status_label.text = tr(&"SLICE_MENU_NO_SAVE")


func _label(parent: Control, font_size: int, font_kind: StringName, color: Color, key: String) -> Label:
	var label: Label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override(&"font", UIManager.get_font(font_kind))
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	if not key.is_empty():
		label.text = tr(key)
	parent.add_child(label)
	return label


func _button(parent: Control) -> Button:
	var button: Button = Button.new()
	button.custom_minimum_size = Vector2(BUTTON_WIDTH, 0.0)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override(&"font_size", BUTTON_FONT_SIZE)
	button.add_theme_color_override(&"font_color", OFF_WHITE)
	parent.add_child(button)
	return button


## The SVG badge drawn sharp; falls back to the imported icon.
func _load_badge_texture() -> Texture2D:
	var file: FileAccess = FileAccess.open(BADGE_SVG_PATH, FileAccess.READ)
	if file != null:
		var image: Image = Image.new()
		if image.load_svg_from_string(file.get_as_text(), BADGE_SVG_SCALE) == OK:
			return ImageTexture.create_from_image(image)
	return load(BADGE_SVG_PATH) as Texture2D


func _on_new_game() -> void:
	get_tree().change_scene_to_file(NEW_GAME_SCENE_PATH)


func _on_continue() -> void:
	var slot_number: int = find_save_slot()
	if slot_number < 0 or not SaveSystem.load_from_slot(slot_number):
		status_label.text = tr(&"SLICE_MENU_LOAD_FAILED")
		return
	get_tree().change_scene_to_file(GAME_WORLD_SCENE_PATH)


func _on_hardware() -> void:
	get_tree().change_scene_to_file(Constants.MAIN_MENU_SCENE_PATH)


func _on_exit() -> void:
	get_tree().quit()
