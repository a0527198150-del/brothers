extends Control
## Stage-0 main menu (placeholder owned by the foundation; the menu agent replaces the stubs).
## All text comes from localization/strings.csv through tr(). Auto-translate is off on this scene
## (the .tscn holds the keys for the editor view) and _apply_texts() sets the Hebrew at runtime.

const SCREEN_NAME: StringName = &"stage0_menu"

@onready var title_label: Label = %TitleLabel
@onready var subtitle_label: Label = %SubtitleLabel
@onready var free_drive_button: Button = %FreeDriveButton
@onready var benchmark_button: Button = %BenchmarkButton
@onready var exit_button: Button = %ExitButton
@onready var status_label: Label = %StatusLabel
@onready var version_label: Label = %VersionLabel


func _ready() -> void:
	_apply_texts()
	free_drive_button.pressed.connect(_on_free_drive_pressed)
	benchmark_button.pressed.connect(_on_benchmark_pressed)
	exit_button.pressed.connect(_on_exit_pressed)
	free_drive_button.grab_focus.call_deferred()
	UIManager.push_screen(SCREEN_NAME)


func _exit_tree() -> void:
	if UIManager.get_top_screen() == SCREEN_NAME:
		UIManager.pop_screen()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_apply_texts()


func _apply_texts() -> void:
	title_label.text = tr(&"GAME_TITLE")
	subtitle_label.text = tr(&"GAME_SUBTITLE_STAGE0")
	free_drive_button.text = tr(&"MENU_FREE_DRIVE")
	benchmark_button.text = tr(&"MENU_AUTO_BENCHMARK")
	exit_button.text = tr(&"MENU_EXIT")
	version_label.text = tr(&"GAME_VERSION_LABEL").format({"version": Constants.GAME_VERSION})
	status_label.text = ""


func _open_scene_or_explain(scene_path: String) -> void:
	if ResourceLoader.exists(scene_path):
		get_tree().change_scene_to_file(scene_path)
		return
	status_label.text = tr(&"MENU_NOT_READY")


func _on_free_drive_pressed() -> void:
	_open_scene_or_explain(Constants.STAGE0_STREET_SCENE_PATH)


func _on_benchmark_pressed() -> void:
	_open_scene_or_explain(Constants.BENCHMARK_SCENE_PATH)


func _on_exit_pressed() -> void:
	get_tree().quit()
