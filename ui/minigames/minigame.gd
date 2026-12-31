class_name Minigame
extends Control
## Base of the small games (docs/build/MISSIONS.md): a dark panel in the middle of the screen over the world. A game
## extends it, builds its board in _build(settings), reacts in the input functions and calls win() / lose(). Every input
## has a public function, so the bot and tests play it like the player: press(), move(), choose() and solve_step() (one
## right move). Register it in GAMES. MissionStage opens it (open_minigame) and gets finished(success).

## true = solved, false = left (Esc).
signal finished(success: bool)

const GAMES: Dictionary = {
	&"lock": "res://ui/minigames/lock_minigame.gd",
	&"cable": "res://ui/minigames/cable_minigame.gd",
}
const GAMES_DIR: String = "res://ui/minigames/"
const PANEL_SIZE: Vector2 = Vector2(860.0, 540.0)
const PANEL_COLOR: Color = Color(0.055, 0.07, 0.1, 0.94)
const BORDER_COLOR: Color = Color(0.42, 0.56, 0.8, 0.8)
const TITLE_COLOR: Color = Color(0.98, 0.86, 0.55)
const TEXT_COLOR: Color = Color(0.9, 0.93, 0.97)
const GOOD_COLOR: Color = Color(0.42, 0.86, 0.52)
const BAD_COLOR: Color = Color(0.95, 0.42, 0.34)
const CLOSE_AFTER_WIN_S: float = 0.9

## Keys of the texts: title and the help line under it.
var title_key: String = ""
var help_key: String = ""
var is_open: bool = false
var is_won: bool = false
## The board inside the panel (games draw / add children here).
var board: Control = null

var _title: Label = null
var _help: Label = null
var _status: Label = null
var _close_s: float = -1.0


## The game of an id: a file <id>_minigame.gd of this folder. Null (and an error) when it does not exist.
static func create(game_id: StringName) -> Minigame:
	var path: String = GAMES.get(game_id, GAMES_DIR + String(game_id) + "_minigame.gd") as String
	if not ResourceLoader.exists(path):
		push_error("Minigame: no game %s (%s)" % [game_id, path])
		return null
	return (load(path) as GDScript).new() as Minigame


## Shows the game. settings are the game's own (difficulty, seed ...).
func open(settings: Dictionary = {}) -> void:
	# The boards are drawn with plain coordinates; in the mirrored (Hebrew) layout they would slide out of the panel.
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	# With the offsets: it may already be in the tree, and then the anchors alone keep its size of nothing.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.0, 0.0, 0.0, 0.45)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	var panel: Panel = Panel.new()
	panel.layout_direction = Control.LAYOUT_DIRECTION_LTR
	panel.custom_minimum_size = PANEL_SIZE
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -PANEL_SIZE.x * 0.5
	panel.offset_right = PANEL_SIZE.x * 0.5
	panel.offset_top = -PANEL_SIZE.y * 0.5
	panel.offset_bottom = PANEL_SIZE.y * 0.5
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = PANEL_COLOR
	style.border_color = BORDER_COLOR
	style.set_border_width_all(2)
	style.set_corner_radius_all(12)
	panel.add_theme_stylebox_override(&"panel", style)
	add_child(panel)
	_title = _add_label(panel, 34, &"title", TITLE_COLOR, 18.0)
	_help = _add_label(panel, 19, &"ui", TEXT_COLOR, 66.0)
	_status = _add_label(panel, 24, &"ui_bold", GOOD_COLOR, PANEL_SIZE.y - 52.0)
	board = Control.new()
	board.name = "Board"
	board.layout_direction = Control.LAYOUT_DIRECTION_LTR
	panel.add_child(board)
	board.size = PANEL_SIZE - Vector2(60.0, 174.0)
	board.position = Vector2(30.0, 108.0)
	_build(settings)
	_title.text = tr(title_key)
	_help.text = tr(help_key).format({"use": GameState.get_action_prompt(&"interact"), "leave": GameState.get_action_prompt(&"pause")})
	is_open = true


func _add_label(parent: Control, font_size: int, font: StringName, color: Color, y: float) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_override(&"font", UIManager.get_font(font))
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.layout_direction = Control.LAYOUT_DIRECTION_LTR
	label.text_direction = Control.TEXT_DIRECTION_RTL
	parent.add_child(label)
	label.size = Vector2(PANEL_SIZE.x - 40.0, 34.0)
	label.position = Vector2(20.0, y)
	return label


## A line at the bottom of the panel.
func set_status(text_key: String, is_good: bool = true) -> void:
	_status.text = tr(text_key)
	_status.add_theme_color_override(&"font_color", GOOD_COLOR if is_good else BAD_COLOR)


## Solved: a short moment to enjoy it, then finished(true).
func win() -> void:
	if is_won or not is_open:
		return
	is_won = true
	set_status("MINIGAME_DONE")
	_close_s = CLOSE_AFTER_WIN_S


## Left without solving: finished(false).
func leave() -> void:
	if is_won or not is_open:
		return
	is_open = false
	finished.emit(false)


func _process(delta: float) -> void:
	if _close_s >= 0.0:
		_close_s -= delta
		if _close_s < 0.0:
			is_open = false
			finished.emit(true)
		return
	if is_open:
		_tick(delta)
		if board != null:
			board.queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_open or is_won:
		return
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		leave()
	elif event.is_action_pressed(&"interact") or event.is_action_pressed(&"jump"):
		get_viewport().set_input_as_handled()
		press()
	elif event.is_action_pressed(&"move_left"):
		move(-1)
	elif event.is_action_pressed(&"move_right"):
		move(1)
	else:
		_game_input(event)


# --- For the games ---------------------------------------------------------------------------------------------------------------

## Builds the board.
func _build(_settings: Dictionary) -> void:
	pass


## Every frame while it is open.
func _tick(_delta: float) -> void:
	pass


## Other input events (mouse).
func _game_input(_event: InputEvent) -> void:
	pass


## The main button (E / Space).
func press() -> void:
	pass


## Left (-1) or right (1).
func move(_direction: int) -> void:
	pass


## Picks a thing by number (mouse click, bot).
func choose(_index: int) -> void:
	pass


## Makes one right move (the bot calls it until is_won). Return false when it can't right now.
func solve_step() -> bool:
	return false
