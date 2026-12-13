class_name PromptsHud
extends Control
## On-screen action prompt "[F] <cuff>" (key label by the last used device, CLAUDE.md §7.12) with a hold
## progress ring, plus one subtitle line for shouts (partF HUD: prompt above the subtitles, bottom centre).
## Connect a PlayerController with attach_player(), or call show_prompt() / set_progress() / show_subtitle().

const PROMPT_FORMAT_KEY: String = "PLAYER_PROMPT_BRACKETS"
const RING_RADIUS: float = 22.0
const RING_WIDTH: float = 5.0
const RING_SEGMENTS: int = 48
const PANEL_BOTTOM_MARGIN: float = 150.0
const SUBTITLE_BOTTOM_MARGIN: float = 90.0
const SUBTITLE_SECONDS: float = 2.5
const RING_BACK_COLOR: Color = Color(1.0, 1.0, 1.0, 0.18)

var _prompt_action: StringName = &""
var _prompt_text_key: String = ""
var _progress: float = -1.0
var _subtitle_left_s: float = 0.0
var _prompt_panel: PanelContainer
var _prompt_label: Label
var _subtitle_label: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt_panel = PanelContainer.new()
	_prompt_panel.name = "PromptPanel"
	_prompt_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Constants.UI_COLOR_PANEL
	style.set_corner_radius_all(Constants.UI_CORNER_RADIUS)
	style.content_margin_left = Constants.UI_BUTTON_PADDING
	style.content_margin_right = Constants.UI_BUTTON_PADDING
	style.content_margin_top = Constants.UI_BUTTON_PADDING * 0.5
	style.content_margin_bottom = Constants.UI_BUTTON_PADDING * 0.5
	style.border_color = Constants.UI_COLOR_SILVER
	style.set_border_width_all(1)
	_prompt_panel.add_theme_stylebox_override(&"panel", style)
	add_child(_prompt_panel)
	_prompt_label = Label.new()
	_prompt_label.add_theme_font_size_override(&"font_size", Constants.UI_FONT_SIZE_DEFAULT)
	_prompt_label.add_theme_color_override(&"font_color", Constants.UI_COLOR_TEXT)
	_prompt_panel.add_child(_prompt_label)
	_subtitle_label = Label.new()
	_subtitle_label.name = "Subtitle"
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.add_theme_font_size_override(&"font_size", Constants.UI_FONT_SIZE_LARGE)
	_subtitle_label.add_theme_color_override(&"font_color", Constants.UI_COLOR_TEXT)
	_subtitle_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_subtitle_label.add_theme_constant_override(&"outline_size", 6)
	add_child(_subtitle_label)
	_prompt_panel.visible = false
	_subtitle_label.visible = false
	if has_node(^"/root/GameState"):
		GameState.input_device_changed.connect(_on_input_device_changed)
	resized.connect(_layout)
	_layout()


func _process(delta: float) -> void:
	if _subtitle_left_s > 0.0:
		_subtitle_left_s -= delta
		if _subtitle_left_s <= 0.0:
			_subtitle_label.visible = false


func _draw() -> void:
	if _progress < 0.0 or not _prompt_panel.visible:
		return
	var center: Vector2 = Vector2(size.x * 0.5, _prompt_panel.position.y - RING_RADIUS - 10.0)
	draw_arc(center, RING_RADIUS, 0.0, TAU, RING_SEGMENTS, RING_BACK_COLOR, RING_WIDTH, true)
	if _progress > 0.0:
		draw_arc(center, RING_RADIUS, -PI * 0.5, -PI * 0.5 + TAU * _progress, RING_SEGMENTS,
				Constants.UI_COLOR_ACCENT, RING_WIDTH, true)


## Connects the signals of a PlayerController (prompt, hold ring, shout subtitle).
func attach_player(player: PlayerController) -> void:
	player.prompt_changed.connect(show_prompt)
	player.hold_progressed.connect(set_progress)
	player.shouted.connect(_on_player_shouted)


## Shows "[key] action" for an Input Map action and an action text key; &"" hides the prompt.
func show_prompt(action: StringName, text_key: String) -> void:
	_prompt_action = action
	_prompt_text_key = text_key
	if action == &"" or text_key.is_empty():
		_prompt_panel.visible = false
		queue_redraw()
		return
	_prompt_label.text = format_prompt(action, text_key)
	_prompt_panel.visible = true
	_layout.call_deferred()
	queue_redraw()


## Sets the hold ring (0..1); negative hides it.
func set_progress(ratio: float) -> void:
	_progress = ratio
	queue_redraw()


## Shows a subtitle line (tr key) for a few seconds.
func show_subtitle(text_key: String, seconds: float = SUBTITLE_SECONDS) -> void:
	_subtitle_label.text = tr(text_key)
	_subtitle_label.visible = true
	_subtitle_left_s = seconds
	_layout.call_deferred()


## Prompt text for [param action] on the last used device, e.g. "[F] <cuff>" on keyboard or "[B] <cuff>" on a pad.
static func format_prompt(action: StringName, text_key: String) -> String:
	var key_label: String = ""
	var main_loop: SceneTree = Engine.get_main_loop() as SceneTree
	if main_loop != null and main_loop.root.has_node(^"GameState"):
		key_label = GameState.get_action_prompt(action)
	return TranslationServer.translate(PROMPT_FORMAT_KEY).format({"key": key_label,
			"action": TranslationServer.translate(text_key)})


## Text shown now ("" when hidden).
func get_prompt_text() -> String:
	return _prompt_label.text if _prompt_panel.visible else ""


func _layout() -> void:
	if _prompt_panel == null:
		return
	var panel_size: Vector2 = _prompt_panel.get_combined_minimum_size()
	_prompt_panel.size = panel_size
	_prompt_panel.position = Vector2((size.x - panel_size.x) * 0.5, size.y - PANEL_BOTTOM_MARGIN - panel_size.y)
	var subtitle_size: Vector2 = _subtitle_label.get_combined_minimum_size()
	_subtitle_label.size = Vector2(size.x, subtitle_size.y)
	_subtitle_label.position = Vector2(0.0, size.y - SUBTITLE_BOTTOM_MARGIN - subtitle_size.y)
	queue_redraw()


func _on_input_device_changed(_device: String) -> void:
	if _prompt_action != &"":
		show_prompt(_prompt_action, _prompt_text_key)


func _on_player_shouted(_origin: Vector3, _radius: float, line_key: String, _kneel: bool) -> void:
	show_subtitle(line_key)
