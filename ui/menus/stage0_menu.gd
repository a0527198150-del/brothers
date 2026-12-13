extends Control
## Stage-0 main menu (CLAUDE.md §8.1, partF palette): police badge, title in Rubik, subtitle, and four
## buttons – free drive, automatic benchmark, voice test, exit. Right-to-left, keyboard and gamepad
## navigable (arrows / D-pad / left stick, Enter / A). All text through tr().

const SCREEN_NAME: StringName = &"stage0_menu"
## Scene of the stage-0 free drive (street + car + overlay). Proposed for Constants as STAGE0_MAIN_SCENE_PATH.
const STAGE0_MAIN_SCENE_PATH: String = "res://world/test/stage0_main.tscn"
const BADGE_SVG_PATH: String = "res://icon.svg"
const BADGE_SVG_SCALE: float = 2.0
const BACKGROUND_SHADER_PATH: String = "res://ui/menus/menu_background.gdshader"
const SILVER: Color = Color(0.753, 0.776, 0.808)
const OFF_WHITE: Color = Color(0.949, 0.949, 0.933)
const SIREN_RED: Color = Color(0.784, 0.063, 0.18)
const SIREN_BLUE: Color = Color(0.122, 0.373, 0.839)

@onready var background: ColorRect = %Background
@onready var badge: TextureRect = %Badge
@onready var title_label: Label = %TitleLabel
@onready var subtitle_label: Label = %SubtitleLabel
@onready var free_drive_button: Button = %FreeDriveButton
@onready var benchmark_button: Button = %BenchmarkButton
@onready var voice_button: Button = %VoiceButton
@onready var exit_button: Button = %ExitButton
@onready var status_label: Label = %StatusLabel
@onready var hint_label: Label = %HintLabel
@onready var version_label: Label = %VersionLabel
@onready var top_bar_red: ColorRect = %TopBarRed
@onready var top_bar_blue: ColorRect = %TopBarBlue

var _stick_state: Dictionary = {}


func _ready() -> void:
	_apply_look()
	_apply_texts()
	free_drive_button.pressed.connect(_on_free_drive_pressed)
	benchmark_button.pressed.connect(_on_benchmark_pressed)
	voice_button.pressed.connect(_on_voice_pressed)
	exit_button.pressed.connect(_on_exit_pressed)
	var buttons: Array[Control] = [free_drive_button, benchmark_button, voice_button, exit_button]
	MenuFocus.link_vertical(buttons)
	free_drive_button.grab_focus.call_deferred()
	GameState.input_device_changed.connect(_on_input_device_changed)
	UIManager.push_screen(SCREEN_NAME)


func _exit_tree() -> void:
	if UIManager.get_top_screen() == SCREEN_NAME:
		UIManager.pop_screen()


func _unhandled_input(event: InputEvent) -> void:
	if MenuFocus.handle_stick(event, get_viewport(), _stick_state):
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_apply_texts()


func _apply_look() -> void:
	var shader: Shader = load(BACKGROUND_SHADER_PATH) as Shader
	if shader != null:
		var shader_material: ShaderMaterial = ShaderMaterial.new()
		shader_material.shader = shader
		background.material = shader_material
	badge.texture = _load_badge_texture()
	title_label.add_theme_font_override(&"font", UIManager.get_font(&"title_black"))
	subtitle_label.add_theme_font_override(&"font", UIManager.get_font(&"title"))
	subtitle_label.add_theme_color_override(&"font_color", SILVER)
	top_bar_red.color = SIREN_RED
	top_bar_blue.color = SIREN_BLUE
	for button: Button in [free_drive_button, benchmark_button, voice_button, exit_button]:
		button.add_theme_color_override(&"font_color", OFF_WHITE)


func _apply_texts() -> void:
	title_label.text = tr(&"GAME_TITLE")
	subtitle_label.text = tr(&"TOOLS_MENU_SUBTITLE")
	free_drive_button.text = tr(&"MENU_FREE_DRIVE")
	benchmark_button.text = tr(&"MENU_AUTO_BENCHMARK")
	voice_button.text = tr(&"TOOLS_MENU_VOICE_TEST")
	exit_button.text = tr(&"MENU_EXIT")
	version_label.text = tr(&"GAME_VERSION_LABEL").format({"version": Constants.GAME_VERSION})
	status_label.text = ""
	_update_hint()


func _update_hint() -> void:
	var key: String = "TOOLS_MENU_HINT_PAD" if GameState.last_input_device == Constants.INPUT_DEVICE_PAD \
			else "TOOLS_MENU_HINT_KEYBOARD"
	hint_label.text = tr(key)


## The SVG badge drawn at twice its size (sharp at 220 px); falls back to the imported icon.
func _load_badge_texture() -> Texture2D:
	var file: FileAccess = FileAccess.open(BADGE_SVG_PATH, FileAccess.READ)
	if file != null:
		var image: Image = Image.new()
		if image.load_svg_from_string(file.get_as_text(), BADGE_SVG_SCALE) == OK:
			return ImageTexture.create_from_image(image)
	return load(BADGE_SVG_PATH) as Texture2D


func _open_scene_or_explain(scene_path: String) -> void:
	if ResourceLoader.exists(scene_path):
		get_tree().change_scene_to_file(scene_path)
		return
	status_label.text = tr(&"MENU_NOT_READY")


func _on_free_drive_pressed() -> void:
	_open_scene_or_explain(STAGE0_MAIN_SCENE_PATH)


func _on_benchmark_pressed() -> void:
	_open_scene_or_explain(Constants.BENCHMARK_SCENE_PATH)


func _on_voice_pressed() -> void:
	_open_scene_or_explain(Constants.VOICE_TEST_SCENE_PATH)


func _on_exit_pressed() -> void:
	get_tree().quit()


func _on_input_device_changed(_device: String) -> void:
	_update_hint()
