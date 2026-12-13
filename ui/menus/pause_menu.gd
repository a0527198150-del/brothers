class_name PauseMenu
extends CanvasLayer
## Pause menu (Esc / Menu in gameplay, partF §12): resume, save (free patrol only – SaveSystem.can_manual_save()),
## load, settings, quit to menu. Opening pauses the SceneTree and shows the mouse; closing restores both.
## Saving and loading open the SaveLoadScreen, settings the SettingsMenu, both over the paused game.
## The game scene adds one instance (see docs/handoff/menus.md) and connects quit_to_menu_requested.

## The menu opened (tree paused).
signal opened
## The player chose resume (tree running again).
signal resumed
## The player confirmed quit to menu. The tree is already running again. When nothing is connected the
## menu changes to the main menu itself.
signal quit_to_menu_requested
## A save was loaded from the pause menu. When nothing is connected the current scene is reloaded.
signal save_loaded(slot: int)

const SCREEN_NAME: StringName = &"pause"
const LAYER: int = 50
const MAIN_MENU_SCENE_PATH: String = "res://ui/menus/main_menu.tscn"
const SETTINGS_SCENE_PATH: String = "res://ui/menus/settings_menu.tscn"
const SAVE_LOAD_SCENE_PATH: String = "res://ui/menus/save_load_screen.tscn"
const BUTTON_WIDTH: float = 380.0

## Opens / closes on the "pause" action by itself (Esc / Menu). Turn off when the scene opens it itself.
@export var handle_pause_action: bool = true
## Extra rule from the game scene: false blocks manual saving (e.g. a handcuffed suspect not delivered yet).
var save_allowed_by_scene: bool = true

var root_control: Control
var panel: PanelContainer
var resume_button: Button
var save_button: Button
var load_button: Button
var settings_button: Button
var quit_button: Button
var save_note: Label
var confirm_box: VBoxContainer
var confirm_yes: Button
var confirm_no: Button
var _open: bool = false
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _sub_screen: Control = null
var _thumbnail: Image = null
var _stick_state: Dictionary = {}


func _ready() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	root_control.visible = false


## True while the menu is open.
func is_open() -> bool:
	return _open


## Opens the menu: pauses the tree, shows the mouse, keeps a small picture of the game for the save slot.
func open() -> void:
	if _open:
		return
	_open = true
	_thumbnail = _grab_thumbnail()
	_previous_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	root_control.visible = true
	_show_main_buttons()
	refresh_save_state()
	UIManager.push_screen(SCREEN_NAME)
	_focus_later(resume_button)
	opened.emit()


## Closes the menu (and any sub-screen): the tree runs again and the mouse mode comes back.
func close() -> void:
	if not _open:
		return
	_open = false
	_close_sub_screen()
	root_control.visible = false
	get_tree().paused = false
	Input.mouse_mode = _previous_mouse_mode
	if UIManager.get_top_screen() == SCREEN_NAME:
		UIManager.pop_screen()
	resumed.emit()


## Opens when closed, closes when open.
func toggle() -> void:
	if _open:
		close()
	else:
		open()


## True when the save button works now: free patrol (no mission) and nothing in the scene blocks it.
func can_save() -> bool:
	return save_allowed_by_scene and SaveSystem.can_manual_save()


## Updates the save button and its note (call after the scene changes save_allowed_by_scene).
func refresh_save_state() -> void:
	var allowed: bool = can_save()
	save_button.disabled = not allowed
	save_note.visible = not allowed


func _unhandled_input(event: InputEvent) -> void:
	if _sub_screen != null:
		return
	if _open and confirm_box.visible and event.is_action_pressed(&"ui_cancel"):
		_show_main_buttons()
		get_viewport().set_input_as_handled()
		return
	if handle_pause_action and event.is_action_pressed(&"pause"):
		toggle()
		get_viewport().set_input_as_handled()
		return
	if _open and event.is_action_pressed(&"ui_cancel"):
		close()
		get_viewport().set_input_as_handled()
		return
	if _open and MenuFocus.handle_stick(event, get_viewport(), _stick_state):
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if _open:
		get_tree().paused = false
		Input.mouse_mode = _previous_mouse_mode
		if UIManager.get_top_screen() == SCREEN_NAME:
			UIManager.pop_screen()


# --- building -------------------------------------------------------------------------------------------

func _build() -> void:
	root_control = Control.new()
	root_control.name = "PauseRoot"
	root_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root_control)
	SettingsKit.add_background(root_control, true)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_control.add_child(center)
	panel = SettingsKit.add_panel(center)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	panel.add_child(column)
	SettingsKit.add_header(column, "MENUS_PAUSE_TITLE")
	resume_button = SettingsKit.add_button(column, "MENUS_PAUSE_RESUME", BUTTON_WIDTH)
	save_button = SettingsKit.add_button(column, "MENUS_PAUSE_SAVE", BUTTON_WIDTH)
	save_note = SettingsKit.add_note(column, "MENUS_PAUSE_SAVE_BLOCKED")
	save_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	save_note.custom_minimum_size = Vector2(BUTTON_WIDTH, 0.0)
	load_button = SettingsKit.add_button(column, "MENUS_PAUSE_LOAD", BUTTON_WIDTH)
	settings_button = SettingsKit.add_button(column, "MENUS_PAUSE_SETTINGS", BUTTON_WIDTH)
	quit_button = SettingsKit.add_button(column, "MENUS_PAUSE_QUIT", BUTTON_WIDTH)
	resume_button.pressed.connect(close)
	save_button.pressed.connect(_open_save_screen.bind(SaveLoadScreen.Mode.SAVE))
	load_button.pressed.connect(_open_save_screen.bind(SaveLoadScreen.Mode.LOAD))
	settings_button.pressed.connect(_open_settings)
	quit_button.pressed.connect(_ask_quit)
	MenuFocus.link_vertical([resume_button, save_button, load_button, settings_button, quit_button] as Array[Control])
	confirm_box = VBoxContainer.new()
	confirm_box.add_theme_constant_override(&"separation", 12)
	column.add_child(confirm_box)
	var question: Label = SettingsKit.add_label(confirm_box, "MENUS_PAUSE_QUIT_CONFIRM", 24, &"ui_bold")
	question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	question.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	question.custom_minimum_size = Vector2(BUTTON_WIDTH, 0.0)
	confirm_yes = SettingsKit.add_button(confirm_box, "MENUS_PAUSE_QUIT_YES", BUTTON_WIDTH)
	confirm_no = SettingsKit.add_button(confirm_box, "COMMON_CANCEL", BUTTON_WIDTH)
	confirm_yes.pressed.connect(_quit_to_menu)
	confirm_no.pressed.connect(_show_main_buttons)
	MenuFocus.link_vertical([confirm_yes, confirm_no] as Array[Control])


func _main_buttons() -> Array[Control]:
	return [resume_button, save_button, load_button, settings_button, quit_button] as Array[Control]


func _show_main_buttons() -> void:
	for button: Control in _main_buttons():
		button.visible = true
	refresh_save_state()
	confirm_box.visible = false
	panel.visible = true
	if _open:
		_focus_later(resume_button)


func _ask_quit() -> void:
	for button: Control in _main_buttons():
		button.visible = false
	save_note.visible = false
	confirm_box.visible = true
	_focus_later(confirm_no)


## Focuses [param control] on the next frame if it is still in the tree and visible.
func _focus_later(control: Control) -> void:
	var grab: Callable = func() -> void:
		if is_instance_valid(control) and control.is_inside_tree() and control.is_visible_in_tree():
			control.grab_focus()
	grab.call_deferred()


func _quit_to_menu() -> void:
	close()
	if quit_to_menu_requested.get_connections().is_empty():
		get_tree().change_scene_to_file.call_deferred(MAIN_MENU_SCENE_PATH)
	quit_to_menu_requested.emit()


func _open_settings() -> void:
	var scene: PackedScene = load(SETTINGS_SCENE_PATH) as PackedScene
	var menu: SettingsMenu = scene.instantiate() as SettingsMenu
	menu.over_game = true
	menu.closed.connect(_close_sub_screen)
	_show_sub_screen(menu)


func _open_save_screen(mode: SaveLoadScreen.Mode) -> void:
	var scene: PackedScene = load(SAVE_LOAD_SCENE_PATH) as PackedScene
	var screen: SaveLoadScreen = scene.instantiate() as SaveLoadScreen
	screen.mode = mode
	screen.over_game = true
	screen.confirm_load = true
	screen.thumbnail = _thumbnail
	screen.closed.connect(_close_sub_screen)
	screen.slot_saved.connect(func(_slot: int) -> void: _close_sub_screen())
	screen.slot_loaded.connect(_on_slot_loaded)
	_show_sub_screen(screen)


func _show_sub_screen(screen: Control) -> void:
	_close_sub_screen()
	panel.visible = false
	_sub_screen = screen
	root_control.add_child(screen)


func _close_sub_screen() -> void:
	if _sub_screen == null:
		return
	var screen: Control = _sub_screen
	_sub_screen = null
	if screen.is_inside_tree():
		screen.get_parent().remove_child(screen)
	screen.queue_free()
	if _open:
		_show_main_buttons()


func _on_slot_loaded(slot: int) -> void:
	close()
	if save_loaded.get_connections().is_empty():
		get_tree().reload_current_scene.call_deferred()
	save_loaded.emit(slot)


## A 320x180 picture of the game (taken before the menu shows) for the save slot; null when headless.
func _grab_thumbnail() -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	var texture: ViewportTexture = get_viewport().get_texture()
	if texture == null:
		return null
	var image: Image = texture.get_image()
	if image == null or image.is_empty():
		return null
	image.resize(SaveSystem.THUMBNAIL_SIZE.x, SaveSystem.THUMBNAIL_SIZE.y, Image.INTERPOLATE_BILINEAR)
	return image
