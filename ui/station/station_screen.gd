class_name StationScreen
extends CanvasLayer
## Base of every screen that opens at a place in the station (armory counter, garage, booking desk, evidence board,
## interrogation room...): dark frame, title with the emblem, both wallets, keys at the bottom, a question before
## money is spent and a printed receipt after it. The game slows down while it is open, like the tablet.
## Subclasses fill _build_body() and refresh(). Opened by the world link; tests may call open() directly.

signal opened
signal closed
## The screen asks its opener for another screen.
signal screen_requested(screen_id: StringName, args: Dictionary)
## Show a place on the map (opens the tablet map).
signal map_point_requested(world_position: Vector3)
## The screen closed and the tablet should open on a tab.
signal tablet_requested(tab_id: StringName)

const LAYER: int = 42
const GROUP: StringName = &"station_screen"
const OPEN_TIME_SCALE: float = 0.25
const NOTICE_S: float = 3.5
const MARGIN_X: float = 40.0
const MARGIN_Y: float = 26.0
const EMBLEM_PX: float = 44.0
const RECEIPT_WIDTH: float = 340.0
const ASK_WIDTH: float = 520.0
const DIM: Color = Color(0.0, 0.0, 0.0, 0.62)
const PAPER: Color = Color(0.93, 0.91, 0.85)
const INK: Color = Color(0.13, 0.14, 0.18)
const FRAME: Color = Color(0.05, 0.065, 0.1, 0.97)

var is_open: bool = false
## World node (GameWorld or a stand-in with player, set_gameplay_input_enabled...), may be null.
var world: Node = null
var body: VBoxContainer = null

var _root: Control = null
var _title: Label = null
var _subtitle: Label = null
var _station_money: Label = null
var _personal_money: Label = null
var _hint: Label = null
## Mouse and pad way out; the choice falls back to it when a screen has nothing to press.
var _leave: Button = null
var _notice: Label = null
var _overlay: Control = null
var _overlay_accept: Callable = Callable()
var _overlay_focus_back: Control = null
var _saved_time_scale: float = 1.0
var _saved_mouse: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _saved_player_input: bool = true
var _notice_left_s: float = 0.0
var _stick_state: Dictionary = {}


func _init() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS


## Name in UIManager's screen stack and in the world link.
func get_screen_id() -> StringName:
	return &"station_screen"


## Text key of the title.
func get_title_key() -> String:
	return ""


## Text key of the line under the title ("" = none).
func get_subtitle_key() -> String:
	return ""


## Show the two wallets in the header.
func shows_money() -> bool:
	return true


func _ready() -> void:
	add_to_group(GROUP)
	_build_frame()
	_root.visible = false
	EconomySystem.funds_changed.connect(func(_a: int, _b: int) -> void: _update_money())


## Opens the screen. False when another screen is open or the game is paused.
func open() -> bool:
	if is_open:
		return true
	if get_tree().paused or UIManager.get_top_screen() != &"":
		return false
	is_open = true
	_saved_time_scale = Engine.time_scale
	Engine.time_scale = minf(Engine.time_scale, OPEN_TIME_SCALE)
	_saved_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_set_gameplay_input(false)
	UIManager.push_screen(get_screen_id())
	_root.visible = true
	_title.text = tr(get_title_key())
	_subtitle.text = tr(get_subtitle_key()) if get_subtitle_key() != "" else ""
	_subtitle.visible = _subtitle.text != ""
	_update_money()
	_update_hint()
	TabletKit.clear_children(body)
	_build_body()
	refresh()
	focus_first.call_deferred()
	opened.emit()
	return true


func close() -> void:
	if not is_open:
		return
	is_open = false
	_close_overlay()
	_on_closing()
	_root.visible = false
	Engine.time_scale = _saved_time_scale
	Input.mouse_mode = _saved_mouse
	_set_gameplay_input(true)
	if UIManager.get_top_screen() == get_screen_id():
		UIManager.pop_screen()
	closed.emit()


func _exit_tree() -> void:
	if is_open:
		close()


## Builds the fixed part of the screen inside [member body] (every time it opens).
func _build_body() -> void:
	pass


## Fills the changing part.
func refresh() -> void:
	pass


## Cleans up before the screen closes.
func _on_closing() -> void:
	pass


## Keys at the bottom: extra lines of the screen (already translated).
func get_extra_hint() -> String:
	return ""


## The first control that takes the focus (keyboard and pad). Override for a better one.
func focus_first() -> void:
	if not is_open:
		return
	var control: Control = find_focusable(_overlay if _overlay != null else body)
	if control == null:
		control = _leave
	control.grab_focus()


## First control under [param node] that can take the focus.
static func find_focusable(node: Node) -> Control:
	for child: Node in node.get_children():
		if child is Control and not (child as Control).visible:
			continue
		var control: Control = child as Control
		if control != null and control.focus_mode == Control.FOCUS_ALL and not (control is BaseButton and (control as BaseButton).disabled):
			return control
		var inner: Control = find_focusable(child)
		if inner != null:
			return inner
	return null


## One line at the bottom, for a few seconds.
func show_notice(text: String, color: Color = TabletKit.GOLD) -> void:
	_notice.text = text
	_notice.add_theme_color_override(&"font_color", color)
	_notice.visible = true
	_notice_left_s = NOTICE_S


## Says why something cannot be done now.
func show_refusal(reason: StringName) -> void:
	show_notice(tr(EconomySystem.get_purchase_fail_key(reason)), TabletKit.WARN)


# --- question and receipt -------------------------------------------------------------------------

## Asks before money moves (or before anything that cannot be undone).
func ask(title: String, text: String, accept_text: String, on_accept: Callable) -> void:
	var column: VBoxContainer = _open_overlay(TabletKit.CARD, ASK_WIDTH)
	TabletKit.add_header(column, title, TabletKit.GOLD)
	TabletKit.add_paragraph(column, text, TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE)
	_overlay_accept = on_accept
	var row: HBoxContainer = TabletKit.add_row(column, 12)
	var accept: Button = TabletKit.add_button(row, accept_text, TabletKit.TEXT_SIZE)
	accept.pressed.connect(_accept_overlay)
	var cancel: Button = TabletKit.add_button(row, tr("STATION_CANCEL"), TabletKit.TEXT_SIZE)
	cancel.pressed.connect(_close_overlay)
	accept.grab_focus.call_deferred()


## Asks about buying [param item_id] and shows the receipt. [param on_done] is called after a purchase.
func ask_purchase(item_id: StringName, on_done: Callable = Callable()) -> void:
	var item: ShopItemData = EconomySystem.get_item(item_id)
	var reason: StringName = EconomySystem.get_purchase_block_reason(item_id)
	if item == null or reason != &"":
		show_refusal(reason)
		return
	if item.price <= 0:
		_buy_now(item_id, on_done)
		return
	ask(tr(item.name_key), tr("STATION_ASK_BUY").format({"price": TabletText.money_ltr(item.price), "wallet": tr(EconomySystem.get_wallet_name_key(item.wallet)),
		"left": TabletText.money_ltr(EconomySystem.get_funds(item.wallet) - item.price)}), tr("STATION_BUY"), _buy_now.bind(item_id, on_done))


func _buy_now(item_id: StringName, on_done: Callable) -> void:
	var reason: StringName = StationOps.buy(item_id)
	if reason != &"":
		show_refusal(reason)
		return
	StationSounds.play(self, StationSounds.CASH)
	refresh()
	show_receipt(StationOps.get_last_receipt())
	if on_done.is_valid():
		on_done.call()


## A printed receipt over the screen.
func show_receipt(receipt: Dictionary) -> void:
	if receipt.is_empty():
		return
	var column: VBoxContainer = _open_overlay(PAPER, RECEIPT_WIDTH)
	column.add_theme_constant_override(&"separation", 6)
	_paper_line(column, tr("RECEIPT_HEAD"), 24, &"title").horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_paper_line(column, tr("RECEIPT_STATION"), 16).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_add_dashes(column)
	_paper_row(column, tr("RECEIPT_NUMBER"), "%05d" % StationData.i(receipt["number"]))
	_paper_row(column, tr("RECEIPT_DATE"), "%d  %s" % [StationData.i(receipt["day"]), StationData.clock_text(StationData.f(receipt["hour"]))])
	_add_dashes(column)
	_paper_line(column, tr(str(receipt["name_key"])), 20, &"ui_bold")
	_paper_row(column, tr("RECEIPT_TOTAL"), TabletText.money(StationData.i(receipt["amount"])), 24)
	_paper_row(column, tr("RECEIPT_WALLET"), tr(EconomySystem.get_wallet_name_key(StringName(str(receipt["wallet"])))))
	_add_dashes(column)
	var ok: Button = TabletKit.add_button(column, tr("STATION_OK"), TabletKit.TEXT_SIZE)
	ok.pressed.connect(_close_overlay)
	ok.grab_focus.call_deferred()


## True while a question or a receipt is over the screen.
func has_overlay() -> bool:
	return _overlay != null


## Same as pressing the accept button of the question.
func _accept_overlay() -> void:
	var accept: Callable = _overlay_accept
	_close_overlay()
	if accept.is_valid():
		accept.call()


func _open_overlay(color: Color, width: float) -> VBoxContainer:
	_close_overlay()
	_overlay_focus_back = get_viewport().gui_get_focus_owner()
	_overlay = ColorRect.new()
	(_overlay as ColorRect).color = Color(0.0, 0.0, 0.0, 0.6)
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_overlay)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(center)
	var card: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = TabletKit.box(color, 6, 24)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.7)
	style.shadow_size = 24
	card.add_theme_stylebox_override(&"panel", style)
	card.custom_minimum_size = Vector2(width, 0.0)
	center.add_child(card)
	return TabletKit.add_column(card, 14)


func _close_overlay() -> void:
	_overlay_accept = Callable()
	if _overlay == null:
		return
	_root.remove_child(_overlay)
	_overlay.queue_free()
	_overlay = null
	if is_open and is_instance_valid(_overlay_focus_back) and _overlay_focus_back.is_inside_tree() and _overlay_focus_back.is_visible_in_tree():
		_overlay_focus_back.grab_focus()
	elif is_open:
		focus_first.call_deferred()


static func _paper_line(parent: Control, text: String, size: int = 18, kind: StringName = &"ui") -> Label:
	return TabletKit.add_text(parent, text, size, INK, kind)


static func _paper_row(parent: Control, name: String, value: String, size: int = 18) -> void:
	var row: HBoxContainer = TabletKit.add_row(parent, 8)
	TabletKit.add_text(row, name, size, INK)
	TabletKit.add_spacer(row)
	TabletKit.add_value(row, value, size, INK)


static func _add_dashes(parent: Control) -> void:
	var line: DashLine = DashLine.new()
	line.custom_minimum_size = Vector2(0.0, 6.0)
	parent.add_child(line)


# --- input -----------------------------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not is_open or event.is_echo():
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause") or event.is_action_pressed(&"tablet"):
		_handled()
		_go_back()
		return
	if _overlay == null and handle_screen_input(event):
		_handled()
		return
	if event is InputEventJoypadMotion and MenuFocus.handle_stick(event, get_viewport(), _stick_state):
		_handled()
		return
	if event is InputEventMouse or event is InputEventJoypadMotion or _is_navigation(event):
		return
	_handled()


func _go_back() -> void:
	if _overlay != null:
		_close_overlay()
	elif not on_back():
		close()


## Esc / B inside the screen (e.g. from a detail back to the list). True = it was used.
func on_back() -> bool:
	return false


## Keys of the screen itself. True = it was used.
func handle_screen_input(_event: InputEvent) -> bool:
	return false


static func _is_navigation(event: InputEvent) -> bool:
	for action: StringName in [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept", &"ui_select", &"ui_focus_next", &"ui_focus_prev", &"ui_page_up", &"ui_page_down"]:
		if event.is_action(action):
			return true
	return false


func _handled() -> void:
	get_viewport().set_input_as_handled()


# --- frame -----------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_open:
		return
	var real_delta: float = TabletContext.real_delta(delta)
	if _notice_left_s > 0.0:
		_notice_left_s -= real_delta
		_notice.visible = _notice_left_s > 0.0
	_live(real_delta)


## Every frame while open, in real seconds.
func _live(_real_delta: float) -> void:
	pass


func _update_money() -> void:
	if _station_money == null:
		return
	_station_money.text = TabletText.money(EconomySystem.station_funds)
	_station_money.add_theme_color_override(&"font_color", TabletKit.SIREN_RED.lightened(0.25) if EconomySystem.station_funds < 0 else TabletKit.OFF_WHITE)
	_personal_money.text = TabletText.money(EconomySystem.personal_funds)


func _update_hint() -> void:
	var close_key: String = "B" if GameState.last_input_device == Constants.INPUT_DEVICE_PAD else "Esc"
	_leave.text = tr("STATION_HINT_CLOSE").format({"key": TabletText.ltr(close_key)})
	_hint.text = get_extra_hint()


func _set_gameplay_input(enabled: bool) -> void:
	if not is_instance_valid(world):
		return
	var player: Node = world.get(&"player") as Node
	if is_instance_valid(player) and &"input_enabled" in player:
		if not enabled:
			_saved_player_input = bool(player.get(&"input_enabled"))
			player.set(&"input_enabled", false)
		else:
			player.set(&"input_enabled", _saved_player_input)
	if world.has_method(&"set_gameplay_input_enabled"):
		world.call(&"set_gameplay_input_enabled", enabled)


func _build_frame() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	if UIManager.game_theme != null:
		_root.theme = UIManager.game_theme
	add_child(_root)
	var dim: ColorRect = ColorRect.new()
	dim.color = DIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	var frame: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = TabletKit.box(FRAME, 8, 18)
	style.border_color = Color(0.3, 0.34, 0.42)
	style.set_border_width_all(1)
	style.border_width_top = 3
	style.border_color = TabletKit.GOLD.darkened(0.25)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.7)
	style.shadow_size = 20
	frame.add_theme_stylebox_override(&"panel", style)
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = MARGIN_X
	frame.offset_right = -MARGIN_X
	frame.offset_top = MARGIN_Y
	frame.offset_bottom = -MARGIN_Y
	_root.add_child(frame)
	var column: VBoxContainer = TabletKit.add_column(frame, 12)
	var bar: HBoxContainer = TabletKit.add_row(column, 12)
	var emblem: WorldEmblemDrawing = WorldEmblemDrawing.new()
	emblem.custom_minimum_size = Vector2(EMBLEM_PX, EMBLEM_PX)
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(emblem)
	var titles: VBoxContainer = TabletKit.add_column(bar, 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title = TabletKit.add_text(titles, "", TabletKit.TITLE_SIZE, TabletKit.OFF_WHITE, &"title")
	_subtitle = TabletKit.add_text(titles, "", TabletKit.SMALL_SIZE, TabletKit.DIM)
	if shows_money():
		_station_money = _add_wallet(bar, "WALLET_STATION")
		_personal_money = _add_wallet(bar, "WALLET_PERSONAL")
	body = TabletKit.add_column(column, 12)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var footer: HBoxContainer = TabletKit.add_row(column, 12)
	_leave = TabletKit.add_button(footer, "", TabletKit.TINY_SIZE)
	_leave.pressed.connect(_go_back)
	_hint = TabletKit.add_text(footer, "", TabletKit.TINY_SIZE, TabletKit.DIM)
	TabletKit.add_spacer(footer)
	_notice = TabletKit.add_text(footer, "", TabletKit.SMALL_SIZE, TabletKit.GOLD, &"ui_bold")
	_notice.visible = false


func _add_wallet(parent: Control, name_key: String) -> Label:
	var card: PanelContainer = TabletKit.add_card(parent, Color(0.09, 0.12, 0.2), 8)
	card.custom_minimum_size = Vector2(170.0, 0.0)
	var column: VBoxContainer = TabletKit.add_column(card, 0)
	TabletKit.add_text(column, tr(name_key), TabletKit.TINY_SIZE, TabletKit.DIM)
	var value: Label = TabletKit.add_value(column, "", TabletKit.TEXT_SIZE)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return value


## Dashed line of a receipt.
class DashLine:
	extends Control

	const DASH_PX: float = 7.0

	func _draw() -> void:
		draw_dashed_line(Vector2(0.0, size.y * 0.5), Vector2(size.x, size.y * 0.5), Color(0.13, 0.14, 0.18, 0.6), 1.5, DASH_PX)
