class_name Tablet
extends CanvasLayer
## The police tablet (Tab, pad View tap; partF "Tablet"): thick black frame, emblem, clock and battery on
## top, tabs down the right side. Opening slows the game to 25% (restored on close), shows the mouse and
## stops the player's input. In a vehicle above 20 km/h it does not open (TabletSettings.speed_lock_scope
## "all"; "cameras" limits only the cameras tab, as partF words it). A GameWorld extension:
## GameWorld calls bind_world(world).

signal opened
signal closed
## Opening was refused ("speed" while driving too fast, "busy" while another screen is open).
signal opening_refused(reason: StringName)
signal tab_changed(tab_id: StringName)

const SETTINGS_PATH: String = "res://ui/tablet/data/tablet_settings.tres"
const MAP_SETTINGS_PATH: String = "res://ui/map/data/map_settings.tres"
const MAP_DATA_PATH: String = "res://ui/map/data/city_map_data.tres"
const LAYER: int = 40
const GROUP: StringName = &"police_tablet"
const SCREEN_NAME: StringName = &"tablet"
const REFUSED_SPEED: StringName = &"speed"
const REFUSED_BUSY: StringName = &"busy"
const FRAME_MARGIN_X: float = 36.0
const FRAME_MARGIN_Y: float = 22.0
const TAB_COLUMN_WIDTH: float = 190.0
const EMBLEM_SIZE: float = 46.0
const DIM_COLOR: Color = Color(0.0, 0.0, 0.0, 0.45)
const TAB_KEYS: Dictionary = {
	TabletModel.TAB_MAP: "TABLET_TAB_MAP",
	TabletModel.TAB_MISSIONS: "TABLET_TAB_MISSIONS",
	TabletModel.TAB_RANK: "TABLET_TAB_RANK",
	TabletModel.TAB_SHOP: "TABLET_TAB_SHOP",
	TabletModel.TAB_OFFICERS: "TABLET_TAB_OFFICERS",
	TabletModel.TAB_DISTRICTS: "TABLET_TAB_DISTRICTS",
	TabletModel.TAB_CAMERAS: "TABLET_TAB_CAMERAS",
	TabletModel.TAB_RADIO: "TABLET_TAB_RADIO",
	TabletModel.TAB_CALLS: "TABLET_TAB_CALLS",
	TabletModel.TAB_BOARD: "TABLET_TAB_BOARD",
	TabletModel.TAB_SUSPECTS: "TABLET_TAB_SUSPECTS",
	TabletModel.TAB_STATION: "TABLET_TAB_STATION",
	TabletModel.TAB_SPIES: "TABLET_TAB_SPIES",
	TabletModel.TAB_MESSAGES: "TABLET_TAB_MESSAGES",
	TabletModel.TAB_STATS: "TABLET_TAB_STATS",
	TabletModel.TAB_GUIDE: "TABLET_TAB_GUIDE",
	TabletModel.TAB_SETTINGS: "TABLET_TAB_SETTINGS",
}
const DIGIT_KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9]
const TAB_BUTTON_HEIGHT: float = 31.0
const TAB_FONT_SIZE: int = 17
const SETTINGS_MENU_PATH: String = "res://ui/menus/settings_menu.tscn"

@export var settings: TabletSettings = null
@export var map_settings: MapSettings = null
@export var map_data: CityMapData = null

var is_open: bool = false
var current_tab: StringName = TabletModel.TAB_MAP
var context: TabletContext = TabletContext.new()

var _root: Control = null
var _frame: PanelContainer = null
var _content: PanelContainer = null
var _tab_column: VBoxContainer = null
var _tabs: Dictionary = {}
var _tab_buttons: Dictionary = {}
var _clock_label: Label = null
var _day_label: Label = null
var _hint_label: Label = null
var _notice_label: Label = null
var _toast_label: Label = null
var _speed_overlay: PanelContainer = null
var _speed_now_label: Label = null
var _saved_time_scale: float = 1.0
var _saved_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _player_input_saved: bool = true
var _notice_left_s: float = 0.0
var _toast_left_s: float = 0.0
var _refresh_left_s: float = 0.0
var _pad_press_ms: int = -1
var _stick_state: Dictionary = {}
var _badges: Dictionary[StringName, Label] = {}
var _settings_menu: Control = null


func _init() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	add_to_group(GROUP)
	if settings == null:
		settings = load(SETTINGS_PATH) as TabletSettings
	if map_settings == null:
		map_settings = load(MAP_SETTINGS_PATH) as MapSettings
	if map_data == null:
		map_data = load(MAP_DATA_PATH) as CityMapData
	context.settings = settings
	context.map_settings = map_settings
	context.painter = CityMapPainter.new(map_data, map_settings)
	context.roster = OfficerRoster.load_from_game_state()
	if context.probe == null:
		context.probe = MapWorldProbe.new(null)
	_build()
	_root.visible = false


## GameWorld extension hook: keeps the world to read the player, his vehicle and the locations.
func bind_world(world: Node) -> void:
	context.probe = MapWorldProbe.new(world)


## Opens the tablet on [param tab_id] (or the last tab). Returns false when refused (too fast in a
## vehicle, or another screen is open).
func open(tab_id: StringName = &"") -> bool:
	if is_open:
		if tab_id != &"":
			show_tab(tab_id)
		return true
	if get_tree().paused or (is_instance_valid(UIManager) and UIManager.get_top_screen() != &"") \
			or (context.probe != null and context.probe.is_ui_blocked()):
		opening_refused.emit(REFUSED_BUSY)
		return false
	if TabletSpeedLock.blocks_opening(settings.speed_lock_scope, context.in_vehicle(), context.speed_kmh(),
			settings.speed_lock_kmh):
		_show_toast(tr("TABLET_SPEED_NOTICE").format({"limit": TabletText.number_ltr(roundi(settings.speed_lock_kmh))}))
		opening_refused.emit(REFUSED_SPEED)
		return false
	is_open = true
	_saved_time_scale = Engine.time_scale
	Engine.time_scale = minf(Engine.time_scale, settings.open_time_scale)
	_saved_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_set_gameplay_input(false)
	context.roster.sync_free_officers(RankSystem.rank, context.current_day())
	context.roster.sync_payroll()
	context.roster.store_to_game_state()
	if is_instance_valid(UIManager):
		UIManager.push_screen(SCREEN_NAME)
	_root.visible = true
	_toast_left_s = 0.0
	_toast_label.visible = false
	show_tab(tab_id if tab_id != &"" else current_tab)
	_update_clock()
	opened.emit()
	return true


## Closes the tablet and gives back the game speed, the mouse and the player's input.
func close() -> void:
	if not is_open:
		return
	is_open = false
	TabletPopup.close_open()
	_close_settings()
	_root.visible = false
	Engine.time_scale = _saved_time_scale
	Input.mouse_mode = _saved_mouse_mode
	_set_gameplay_input(true)
	if is_instance_valid(UIManager) and UIManager.get_top_screen() == SCREEN_NAME:
		UIManager.pop_screen()
	closed.emit()


## Opens the map tab at a world point (a line of the radio log, a unit).
func show_map_point(world_position: Vector3) -> void:
	if open(TabletModel.TAB_MAP):
		_on_map_point(world_position)


## True while something lies over the tabs (a question, a clip, the settings): the keys then belong to it.
func has_overlay() -> bool:
	return is_instance_valid(_settings_menu) or ClipPlayer.is_showing() or TabletPopup.is_showing()


## Opens or closes the tablet.
func toggle(tab_id: StringName = &"") -> void:
	if is_open:
		close()
	else:
		open(tab_id)


## Shows tab [param tab_id] (builds it the first time).
func show_tab(tab_id: StringName) -> void:
	if not TAB_KEYS.has(tab_id):
		return
	current_tab = tab_id
	for id: StringName in _tabs:
		(_tabs[id] as TabletTab).visible = id == tab_id
	var tab: TabletTab = _tabs.get(tab_id) as TabletTab
	if tab == null:
		tab = _make_tab(tab_id)
		_tabs[tab_id] = tab
		_content.add_child(tab)
		tab.setup(context, tab_id)
	else:
		tab.refresh()
	tab.visible = true
	tab.live_update()
	for id: StringName in _tab_buttons:
		(_tab_buttons[id] as Button).set_pressed_no_signal(id == tab_id)
	_update_hints()
	update_badges()
	_focus_current_tab.call_deferred()
	tab_changed.emit(tab_id)


# Deferred: a tab may rebuild its rows in the same frame, so the focus target is looked up only now.
func _focus_current_tab() -> void:
	if not is_open:
		return
	var tab: TabletTab = _tabs.get(current_tab) as TabletTab
	var focus: Control = tab.first_focus() if tab != null else null
	if focus == null or not focus.is_visible_in_tree():
		focus = _tab_buttons.get(current_tab) as Control
	if focus != null and focus.is_visible_in_tree():
		focus.grab_focus()


## Shows the next (or previous, [param step] -1) tab.
func cycle_tab(step: int) -> void:
	var index: int = TabletModel.TAB_IDS.find(current_tab)
	var count: int = TabletModel.TAB_IDS.size()
	show_tab(TabletModel.TAB_IDS[(index + step + count) % count])


## The tab node of [param tab_id] once it was shown (tests, screenshots), else null.
func get_tab(tab_id: StringName) -> TabletTab:
	return _tabs.get(tab_id) as TabletTab


# --- input ------------------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if is_open:
		return
	if not event.is_action(&"tablet") or event.is_echo():
		return
	if event is InputEventJoypadButton:
		# Pad View: a tap opens the tablet, a hold is the radio log (partF).
		if event.is_pressed():
			_pad_press_ms = Time.get_ticks_msec()
		elif _pad_press_ms >= 0:
			var held_s: float = float(Time.get_ticks_msec() - _pad_press_ms) / 1000.0
			_pad_press_ms = -1
			if held_s < Constants.INPUT_HOLD_THRESHOLD_S:
				open()
		return
	if event.is_pressed():
		get_viewport().set_input_as_handled()
		open()


func _input(event: InputEvent) -> void:
	if not is_open or is_instance_valid(_settings_menu) or ClipPlayer.is_showing():
		return
	if TabletPopup.is_showing():
		_popup_input(event)
		return
	if event.is_echo():
		return
	if event.is_action_pressed(&"tablet") or event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause"):
		_handled()
		close()
		return
	if event.is_action_pressed(&"map"):
		_handled()
		if current_tab == TabletModel.TAB_MAP:
			close()
		else:
			show_tab(TabletModel.TAB_MAP)
		return
	if event is InputEventKey and event.is_pressed():
		var key: InputEventKey = event as InputEventKey
		var digit: int = DIGIT_KEYS.find(key.keycode)
		if digit >= 0 and digit < TabletModel.TAB_IDS.size():
			_handled()
			show_tab(TabletModel.TAB_IDS[digit])
			return
		if key.keycode == KEY_PAGEUP or key.keycode == KEY_PAGEDOWN:
			_handled()
			cycle_tab(1 if key.keycode == KEY_PAGEDOWN else -1)
			return
	if event is InputEventJoypadButton and event.is_pressed():
		var pad: InputEventJoypadButton = event as InputEventJoypadButton
		if pad.button_index == JOY_BUTTON_LEFT_SHOULDER or pad.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			_handled()
			# RTL: the tabs run top to bottom on the right; RB goes down the list.
			cycle_tab(1 if pad.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1)
			return
	if event is InputEventJoypadMotion:
		var tab: TabletTab = _tabs.get(current_tab) as TabletTab
		if tab != null and tab.uses_left_stick():
			return
		if MenuFocus.handle_stick(event, get_viewport(), _stick_state):
			_handled()
			return
	if _is_gui_event(event):
		return
	# Anything else is a game key (Q, J, G, F...): keep it from the game while the tablet is open.
	_handled()


## A question is open over the tab: Esc / B closes it, the arrows and the stick move in it, the game gets nothing.
func _popup_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"tablet") or event.is_action_pressed(&"pause"):
		_handled()
		TabletPopup.close_open()
	elif event is InputEventJoypadMotion and MenuFocus.handle_stick(event, get_viewport(), _stick_state):
		_handled()
	elif not _is_gui_event(event):
		_handled()


func _is_gui_event(event: InputEvent) -> bool:
	if event is InputEventMouse or event is InputEventJoypadMotion:
		return true
	for action: StringName in [&"ui_up", &"ui_down", &"ui_left", &"ui_right", &"ui_accept", &"ui_select",
			&"ui_focus_next", &"ui_focus_prev", &"ui_page_up", &"ui_page_down"]:
		if event.is_action(action):
			return true
	if event is InputEventKey:
		var keycode: Key = (event as InputEventKey).keycode
		return keycode in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT]
	return false


func _handled() -> void:
	get_viewport().set_input_as_handled()


# --- per frame ----------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	var real_delta: float = TabletContext.real_delta(delta)
	if _toast_left_s > 0.0:
		_toast_left_s -= real_delta
		_toast_label.visible = _toast_left_s > 0.0
	if not is_open:
		return
	if _notice_left_s > 0.0:
		_notice_left_s -= real_delta
		_notice_label.visible = _notice_left_s > 0.0
	_refresh_left_s -= real_delta
	if _refresh_left_s <= 0.0:
		_refresh_left_s = settings.refresh_interval_s
		_update_clock()
		_update_speed_overlay()
		_update_hints()
		update_badges()
		var tab: TabletTab = _tabs.get(current_tab) as TabletTab
		if tab != null:
			tab.live_update()


func _update_clock() -> void:
	_clock_label.text = TimeWeather.get_time_string() if is_instance_valid(TimeWeather) else ""
	_day_label.text = tr("TABLET_DAY").format({"day": TabletText.number_ltr(context.current_day())})


## The gold numbers on the buttons: what is new behind every tab.
func update_badges() -> void:
	for tab_id: StringName in _badges:
		var count: int = TabletBadges.get_count(tab_id, context)
		_badges[tab_id].text = str(count) if count < 100 else "99"
		_badges[tab_id].visible = count > 0


func _open_settings() -> void:
	var scene: PackedScene = load(SETTINGS_MENU_PATH) as PackedScene
	if scene == null or is_instance_valid(_settings_menu):
		return
	_settings_menu = scene.instantiate() as Control
	_settings_menu.connect(&"closed", _close_settings)
	add_child(_settings_menu)


func _close_settings() -> void:
	if is_instance_valid(_settings_menu):
		_settings_menu.queue_free()
		_settings_menu = null
		if is_open:
			var tab: TabletTab = get_tab(TabletModel.TAB_SETTINGS)
			if tab != null:
				tab.refresh()
			_focus_current_tab.call_deferred()


func _update_speed_overlay() -> void:
	var locked: bool = settings.speed_lock_scope == TabletSpeedLock.SCOPE_ALL and TabletSpeedLock.is_too_fast(
		context.in_vehicle(), context.speed_kmh(), settings.speed_lock_kmh)
	_speed_overlay.visible = locked
	if locked:
		_speed_now_label.text = tr("TABLET_SPEED_NOW").format({"speed": TabletText.number_ltr(roundi(context.speed_kmh()))})


func _update_hints() -> void:
	var prev_key: String = "LB" if GameState.last_input_device == "pad" else "PgUp"
	var next_key: String = "RB" if GameState.last_input_device == "pad" else "PgDn"
	_hint_label.text = "%s   ·   %s" % [
		tr("TABLET_HINT_CLOSE").format({"key": TabletText.ltr(GameState.get_action_prompt(&"tablet"))}),
		tr("TABLET_HINT_TABS").format({"prev": TabletText.ltr(prev_key), "next": TabletText.ltr(next_key)})]


func _show_notice(text: String) -> void:
	_notice_label.text = text
	_notice_label.visible = true
	_notice_left_s = settings.notice_seconds


func _show_toast(text: String) -> void:
	_toast_label.text = text
	_toast_label.visible = true
	_toast_left_s = settings.notice_seconds


func _set_gameplay_input(enabled: bool) -> void:
	var player: Node3D = context.probe.get_player() if context.probe != null else null
	if player != null and "input_enabled" in player:
		if not enabled:
			_player_input_saved = bool(player.get("input_enabled"))
			player.set("input_enabled", false)
		else:
			player.set("input_enabled", _player_input_saved)
	var world: Node = context.probe.world if context.probe != null else null
	if is_instance_valid(world) and world.has_method("set_gameplay_input_enabled"):
		world.call("set_gameplay_input_enabled", enabled)


# --- building -----------------------------------------------------------------------------------------------

func _make_tab(tab_id: StringName) -> TabletTab:
	var tab: TabletTab = null
	match tab_id:
		TabletModel.TAB_MAP:
			tab = TabMap.new()
		TabletModel.TAB_MISSIONS:
			tab = TabMissions.new()
		TabletModel.TAB_RANK:
			tab = TabRank.new()
		TabletModel.TAB_SHOP:
			tab = TabShop.new()
		TabletModel.TAB_OFFICERS:
			tab = TabOfficers.new()
		TabletModel.TAB_DISTRICTS:
			tab = TabDistricts.new()
		TabletModel.TAB_CAMERAS:
			tab = TabCameras.new()
		TabletModel.TAB_CALLS:
			tab = TabCalls.new()
		TabletModel.TAB_BOARD:
			tab = TabBoard.new()
		TabletModel.TAB_SUSPECTS:
			tab = TabSuspects.new()
		TabletModel.TAB_STATION:
			tab = TabStation.new()
		TabletModel.TAB_SPIES:
			tab = TabSpies.new()
		TabletModel.TAB_MESSAGES:
			tab = TabMessages.new()
		TabletModel.TAB_STATS:
			tab = TabStats.new()
		TabletModel.TAB_GUIDE:
			tab = TabGuide.new()
		TabletModel.TAB_SETTINGS:
			tab = TabSettings.new()
			(tab as TabSettings).settings_open_requested.connect(_open_settings)
		_:
			tab = TabRadio.new()
	tab.notice_requested.connect(_show_notice)
	tab.close_requested.connect(close)
	tab.tab_requested.connect(show_tab)
	tab.map_point_requested.connect(_on_map_point)
	return tab


func _on_map_point(world_position: Vector3) -> void:
	show_tab(TabletModel.TAB_MAP)
	var map_tab: TabMap = _tabs.get(TabletModel.TAB_MAP) as TabMap
	if map_tab != null:
		map_tab.show_point(world_position)


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.layout_direction = Control.LAYOUT_DIRECTION_RTL
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	if is_instance_valid(UIManager) and UIManager.game_theme != null:
		_root.theme = UIManager.game_theme
	add_child(_root)
	var dim: ColorRect = ColorRect.new()
	dim.color = DIM_COLOR
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	_frame = PanelContainer.new()
	_frame.add_theme_stylebox_override(&"panel", TabletKit.frame_box())
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.offset_left = FRAME_MARGIN_X
	_frame.offset_right = -FRAME_MARGIN_X
	_frame.offset_top = FRAME_MARGIN_Y
	_frame.offset_bottom = -FRAME_MARGIN_Y
	_root.add_child(_frame)
	var column: VBoxContainer = TabletKit.add_column(_frame, 8)
	_build_top_bar(column)
	var body: HBoxContainer = TabletKit.add_row(column, 10)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_tab_column(body)
	_content = PanelContainer.new()
	_content.add_theme_stylebox_override(&"panel", TabletKit.box(Color(0.07, 0.1, 0.17), 8, 12))
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_content)
	_build_speed_overlay()
	var footer: HBoxContainer = TabletKit.add_row(column, 12)
	_hint_label = TabletKit.add_text(footer, "", TabletKit.TINY_SIZE, TabletKit.DIM)
	TabletKit.add_spacer(footer)
	_notice_label = TabletKit.add_text(footer, "", TabletKit.SMALL_SIZE, TabletKit.GOLD, &"ui_bold")
	_notice_label.visible = false
	_toast_label = Label.new()
	_toast_label.text_direction = Control.TEXT_DIRECTION_RTL
	_toast_label.add_theme_font_size_override(&"font_size", TabletKit.TEXT_SIZE)
	_toast_label.add_theme_color_override(&"font_color", TabletKit.OFF_WHITE)
	_toast_label.add_theme_stylebox_override(&"normal", TabletKit.box(Color(0.05, 0.07, 0.12, 0.92), 10, 12))
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_label.offset_top = 80.0
	_toast_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast_label.visible = false
	var toast_holder: Control = Control.new()
	toast_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	toast_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(toast_holder)
	toast_holder.add_child(_toast_label)


func _build_top_bar(parent: Control) -> void:
	var bar: HBoxContainer = TabletKit.add_row(parent, 12)
	var emblem: WorldEmblemDrawing = WorldEmblemDrawing.new()
	emblem.custom_minimum_size = Vector2(EMBLEM_SIZE, EMBLEM_SIZE)
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(emblem)
	var titles: VBoxContainer = TabletKit.add_column(bar, 0)
	TabletKit.add_text(titles, tr("TABLET_EMBLEM_TEXT"), TabletKit.TEXT_SIZE, TabletKit.SILVER, &"title")
	TabletKit.add_text(titles, tr("TABLET_SUBTITLE"), TabletKit.TINY_SIZE, TabletKit.DIM)
	TabletKit.add_spacer(bar)
	var slowed: Label = TabletKit.add_text(bar, tr("TABLET_SLOWED"), TabletKit.TINY_SIZE, TabletKit.DIM)
	slowed.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_day_label = TabletKit.add_text(bar, "", TabletKit.SMALL_SIZE, TabletKit.SILVER)
	_day_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_clock_label = TabletKit.add_value(bar, "", TabletKit.TITLE_SIZE, TabletKit.OFF_WHITE)
	_clock_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var battery: BatteryIcon = BatteryIcon.new()
	bar.add_child(battery)


func _build_tab_column(parent: Control) -> void:
	_tab_column = TabletKit.add_column(parent, 3)
	_tab_column.custom_minimum_size = Vector2(TAB_COLUMN_WIDTH, 0.0)
	var buttons: Array[Control] = []
	var group: ButtonGroup = ButtonGroup.new()
	for i: int in TabletModel.TAB_IDS.size():
		var tab_id: StringName = TabletModel.TAB_IDS[i]
		var button: Button = TabletKit.add_button(_tab_column, tr(str(TAB_KEYS[tab_id])), TAB_FONT_SIZE)
		button.toggle_mode = true
		button.button_group = group
		# Right to left: "left" is the side where a line starts.
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(TAB_COLUMN_WIDTH, TAB_BUTTON_HEIGHT)
		for state: StringName in [&"normal", &"hover", &"focus"]:
			var box: StyleBoxFlat = button.get_theme_stylebox(state).duplicate() as StyleBoxFlat
			if box != null:
				box.content_margin_top = 2.0
				box.content_margin_bottom = 2.0
				button.add_theme_stylebox_override(state, box)
		_add_badge(button, tab_id)
		var selected: StyleBoxFlat = TabletKit.box(TabletKit.NAVY.lightened(0.15), 8, 8)
		selected.content_margin_top = 2.0
		selected.content_margin_bottom = 2.0
		selected.border_color = TabletKit.GOLD
		selected.border_width_right = 4
		button.add_theme_stylebox_override(&"pressed", selected)
		button.add_theme_color_override(&"font_pressed_color", TabletKit.GOLD)
		button.pressed.connect(show_tab.bind(tab_id))
		_tab_buttons[tab_id] = button
		buttons.append(button)
	MenuFocus.link_vertical(buttons)


func _add_badge(button: Button, tab_id: StringName) -> void:
	var badge: Label = Label.new()
	badge.add_theme_font_override(&"font", UIManager.get_font(&"ui_black"))
	badge.add_theme_font_size_override(&"font_size", 14)
	badge.add_theme_color_override(&"font_color", Color(0.08, 0.08, 0.1))
	var circle: StyleBoxFlat = TabletKit.box(TabletKit.GOLD, 10, 0)
	circle.content_margin_left = 7.0
	circle.content_margin_right = 7.0
	badge.add_theme_stylebox_override(&"normal", circle)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.visible = false
	button.add_child(badge)
	badge.layout_direction = Control.LAYOUT_DIRECTION_LTR
	badge.anchor_left = 0.0
	badge.anchor_right = 0.0
	badge.offset_left = 9.0
	badge.offset_top = 6.0
	badge.offset_bottom = 25.0
	_badges[tab_id] = badge


func _build_speed_overlay() -> void:
	_speed_overlay = PanelContainer.new()
	_speed_overlay.add_theme_stylebox_override(&"panel", TabletKit.box(Color(0.04, 0.05, 0.08, 0.96), 8, 40))
	_speed_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_speed_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_speed_overlay.visible = false
	_content.add_child(_speed_overlay)
	var column: VBoxContainer = TabletKit.add_column(_speed_overlay, 14)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	TabletKit.add_header(column, tr("TABLET_SPEED_LOCK_TITLE"), TabletKit.WARN)
	TabletKit.add_paragraph(column, tr("TABLET_SPEED_LOCK_BODY").format({
		"limit": TabletText.number_ltr(roundi(settings.speed_lock_kmh))}), TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE)
	_speed_now_label = TabletKit.add_text(column, "", TabletKit.SMALL_SIZE, TabletKit.DIM)


## The battery on the tablet's top bar (always full: it charges in the car).
class BatteryIcon:
	extends Control

	const ICON_SIZE: Vector2 = Vector2(40.0, 20.0)
	const BARS: int = 4

	func _ready() -> void:
		custom_minimum_size = ICON_SIZE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var body: Rect2 = Rect2(Vector2(4.0, 0.0), Vector2(size.x - 4.0, size.y))
		draw_rect(Rect2(Vector2(0.0, size.y * 0.3), Vector2(4.0, size.y * 0.4)), TabletKit.SILVER)
		draw_rect(body, TabletKit.SILVER, false, 2.0)
		var inner: Rect2 = body.grow(-4.0)
		var gap: float = 2.0
		var bar_width: float = (inner.size.x - gap * float(BARS - 1)) / float(BARS)
		for i: int in BARS:
			draw_rect(Rect2(Vector2(inner.end.x - bar_width * float(i + 1) - gap * float(i), inner.position.y),
				Vector2(bar_width, inner.size.y)), TabletKit.GOOD)
