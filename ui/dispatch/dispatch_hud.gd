class_name DispatchHud
extends CanvasLayer
## Dispatch calls on screen (partF: the call window sits right-middle): one card that shows the
## offered call (type, place, the camera picture for a camera call, Y / N by the last used device and
## the time left), then the running call (distance and time to the place, arrests, transport), then
## the result for a few seconds (XP, station money). Open-world arrests and street crimes use the same
## card. It also puts the "calls" list (DispatchCallsPanel) into the radio log (J).
## Reads DispatchDirector only; Y / N themselves are answered by RadioHud through RadioSystem.

const LAYER: int = 6
const CARD_WIDTH: float = 400.0
const MARGIN: float = 24.0
const CARD_TOP_OFFSET: float = -170.0
## Seconds between two refreshes of the live numbers (distance, timers).
const REFRESH_S: float = 0.2
## Seconds between two searches for the radio log.
const LOG_SEARCH_S: float = 2.0
## Full-tree searches for RadioHud before only the cheap sibling check goes on (GameWorld puts both
## HUDs under its hud_root, so the sibling check finds it at once there).
const LOG_SEARCH_TRIES: int = 15
const NOTICE_SHOW_S: float = 6.0
const TITLE_FONT_SIZE: int = 30
const TEXT_FONT_SIZE: int = 20
const COLOR_GOOD: Color = Color(0.45, 0.85, 0.5)
const COLOR_BAD: Color = Color(0.95, 0.6, 0.35)
const COLOR_WARN: Color = Color(1.0, 0.82, 0.35)

enum Mode { HIDDEN, OFFER, ACTIVE, RESULT, NOTICE }

var director: DispatchDirector = null
var mode: Mode = Mode.HIDDEN
var root: Control = null
var card: PanelContainer = null
var header_label: Label = null
var timer_label: Label = null
var title_label: Label = null
var place_label: Label = null
var still: DispatchCameraStill = null
var detail_label: Label = null
var facts_label: Label = null
var status_label: Label = null
var hint_label: Label = null
var calls_panel: DispatchCallsPanel = null

var _offer_left_s: float = -1.0
var _show_left_s: float = 0.0
var _refresh_left_s: float = 0.0
var _log_search_left_s: float = 0.0
var _log_attached: bool = false
var _log_search_tries: int = 0
var _radio_hud: RadioHud = null


func _ready() -> void:
	layer = LAYER
	root = Control.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Keep the physical right side even though the project lays out right-to-left.
	root.layout_direction = Control.LAYOUT_DIRECTION_LTR
	add_child(root)
	_build_card()
	calls_panel = DispatchCallsPanel.new()
	RadioSystem.request_timer_changed.connect(_on_request_timer)
	GameState.input_device_changed.connect(_on_input_device_changed)
	refresh()


func _notification(what: int) -> void:
	# The calls list lives in RadioHud's log (or nowhere yet): it goes with this HUD.
	if what == NOTIFICATION_PREDELETE and calls_panel != null and is_instance_valid(calls_panel):
		if calls_panel.is_inside_tree():
			calls_panel.queue_free()
		else:
			calls_panel.free()
		calls_panel = null


func _on_input_device_changed(_device: String) -> void:
	refresh()


## Follows [param dispatch_director] (DispatchDirector.bind_world calls this).
func bind_director(dispatch_director: DispatchDirector) -> void:
	director = dispatch_director
	director.calls_changed.connect(refresh)
	director.call_closed.connect(_on_call_closed)
	director.open_world_arrest_rewarded.connect(_on_open_world_arrest)
	director.street_crime_started.connect(_on_street_crime)
	calls_panel.bind_director(director)
	refresh()


func _process(delta: float) -> void:
	if not _log_attached:
		_log_search_left_s -= delta
		if _log_search_left_s <= 0.0:
			_log_search_left_s = LOG_SEARCH_S
			attach_to_radio_log()
	if mode == Mode.RESULT or mode == Mode.NOTICE:
		_show_left_s -= delta
		if _show_left_s <= 0.0:
			mode = Mode.HIDDEN
			refresh()
		return
	if mode == Mode.HIDDEN:
		return
	_refresh_left_s -= delta
	if _refresh_left_s <= 0.0:
		_refresh_left_s = REFRESH_S
		_update_live()


## Puts the calls list into RadioHud's log panel (above its close hint). Returns true when done.
func attach_to_radio_log() -> bool:
	if _log_attached:
		return true
	if not is_inside_tree():
		return false
	var radio_hud: RadioHud = null
	var parent: Node = get_parent()
	if parent != null:
		for sibling: Node in parent.get_children():
			if sibling is RadioHud:
				radio_hud = sibling as RadioHud
				break
	if radio_hud == null and _log_search_tries < LOG_SEARCH_TRIES:
		_log_search_tries += 1
		radio_hud = _find_radio_hud(get_tree().root)
	_radio_hud = radio_hud
	if radio_hud == null or radio_hud.log_panel == null or radio_hud.log_panel.get_child_count() == 0:
		return false
	var column: VBoxContainer = radio_hud.log_panel.get_child(0) as VBoxContainer
	if column == null:
		return false
	column.add_child(calls_panel)
	column.move_child(calls_panel, maxi(column.get_child_count() - 2, 0))
	_log_attached = true
	sync_radio_prompt()
	return true


## partF: the Y / N window of a dispatch call is this card (same place, right at mid-height, with the
## camera still), so RadioHud's plain request window hides while the card shows that same request.
## Y / N still go through RadioHud's input. Other requests (a unit asking) keep RadioHud's window.
func sync_radio_prompt() -> void:
	if _radio_hud == null or not is_instance_valid(_radio_hud):
		return
	var panel: Control = _radio_hud.get("request_panel") as Control
	if panel == null or not panel.visible:
		return
	if mode == Mode.OFFER and director != null and director.offered_call != null and RadioSystem.has_active_request():
		if int(RadioSystem.active_request.get("id", -1)) == director.offered_call.request_id:
			panel.visible = false


func _find_radio_hud(node: Node) -> RadioHud:
	if node is RadioHud:
		return node as RadioHud
	for child: Node in node.get_children():
		var found: RadioHud = _find_radio_hud(child)
		if found != null:
			return found
	return null


# --- Card -------------------------------------------------------------------------------------------------------

func _build_card() -> void:
	card = PanelContainer.new()
	card.name = "CallCard"
	card.anchor_left = 1.0
	card.anchor_right = 1.0
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -MARGIN - CARD_WIDTH
	card.offset_right = -MARGIN
	card.offset_top = CARD_TOP_OFFSET
	card.grow_vertical = Control.GROW_DIRECTION_END
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(Constants.UI_COLOR_PANEL.r, Constants.UI_COLOR_PANEL.g, Constants.UI_COLOR_PANEL.b, 0.92)
	style.border_color = Constants.UI_COLOR_ACCENT
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(14.0)
	card.add_theme_stylebox_override(&"panel", style)
	root.add_child(card)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	column.layout_direction = Control.LAYOUT_DIRECTION_RTL
	card.add_child(column)
	var header_row: HBoxContainer = HBoxContainer.new()
	column.add_child(header_row)
	header_label = _label(header_row, Constants.UI_FONT_SIZE_SMALL, &"ui_bold", Constants.UI_COLOR_ACCENT)
	header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	timer_label = _label(header_row, Constants.UI_FONT_SIZE_SMALL, &"ui_bold", Constants.UI_COLOR_TEXT)
	title_label = _label(column, TITLE_FONT_SIZE, &"title", Constants.UI_COLOR_TEXT)
	place_label = _label(column, TEXT_FONT_SIZE, &"ui_bold", Constants.UI_COLOR_SILVER)
	still = DispatchCameraStill.new()
	still.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	column.add_child(still)
	detail_label = _label(column, Constants.UI_FONT_SIZE_SMALL, &"ui", Constants.UI_COLOR_TEXT_DIM)
	detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	facts_label = _label(column, Constants.UI_FONT_SIZE_SMALL, &"ui", Constants.UI_COLOR_TEXT)
	facts_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label = _label(column, TEXT_FONT_SIZE, &"ui", Constants.UI_COLOR_TEXT)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label = _label(column, TEXT_FONT_SIZE, &"ui_bold", Constants.UI_COLOR_ACCENT)
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# "[Y] ..." starts with a Latin letter: force right-to-left so the yes stays first (on the right).
	hint_label.text_direction = Control.TEXT_DIRECTION_RTL
	card.visible = false


func _label(parent: Control, font_size: int, font_kind: StringName, color: Color) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_override(&"font", UIManager.get_font(font_kind))
	label.add_theme_font_size_override(&"font_size", font_size)
	label.modulate = color
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.custom_minimum_size = Vector2(0.0, 0.0)
	parent.add_child(label)
	return label


## Shows what the director has now: the offered call, the running call, or nothing (a result or
## notice on screen stays until its time is up).
func refresh() -> void:
	if card == null:
		return
	if director != null and director.offered_call != null:
		mode = Mode.OFFER
		_show_call(director.offered_call)
	elif director != null and director.active_call != null:
		mode = Mode.ACTIVE
		_show_call(director.active_call)
	elif mode != Mode.RESULT and mode != Mode.NOTICE:
		mode = Mode.HIDDEN
	card.visible = mode != Mode.HIDDEN
	sync_radio_prompt()


func _show_call(dispatch_call: DispatchCall) -> void:
	var from_camera: bool = dispatch_call.camera_id != &""
	header_label.text = tr("DISPATCH_CARD_HEADER_CAMERA" if from_camera else "DISPATCH_CARD_HEADER")
	title_label.text = tr(dispatch_call.get_name_key())
	title_label.modulate = Constants.UI_COLOR_TEXT
	place_label.text = director.get_place_text(dispatch_call)
	place_label.visible = true
	still.visible = from_camera
	if from_camera:
		var tile_viewport: SubViewport = _find_wall_viewport(dispatch_call.camera_id)
		still.show_texture(tile_viewport.get_texture() if tile_viewport != null else null, tile_viewport)
		still.set_caption(CameraSystem.get_screen_name(dispatch_call.camera_id), "%02d:%02d" % [int(float(dispatch_call.minute) / 60.0) % 24, dispatch_call.minute % 60])
	var detail_key: String = dispatch_call.type.detail_key if dispatch_call.type != null else ""
	detail_label.text = tr(detail_key) if not detail_key.is_empty() else ""
	detail_label.visible = not detail_label.text.is_empty()
	facts_label.text = get_facts_text(dispatch_call)
	facts_label.visible = not facts_label.text.is_empty()
	facts_label.modulate = COLOR_WARN if dispatch_call.armed else Constants.UI_COLOR_TEXT
	_update_live()


## "Suspects: 2" (+ a weapon warning), or the boy note for a kid call.
func get_facts_text(dispatch_call: DispatchCall) -> String:
	if dispatch_call.type != null and dispatch_call.type.kid_call:
		return tr("DISPATCH_CARD_KID")
	if dispatch_call.suspects_count <= 0:
		return ""
	var text: String = tr("DISPATCH_CARD_SUSPECTS").format({"count": dispatch_call.suspects_count})
	if dispatch_call.armed:
		text += "\n" + tr("DISPATCH_CARD_ARMED")
	return text


func _update_live() -> void:
	if director == null:
		return
	if mode == Mode.OFFER and director.offered_call != null:
		timer_label.text = format_time(_offer_left_s) if _offer_left_s >= 0.0 else ""
		status_label.text = ""
		status_label.visible = false
		hint_label.text = "%s     %s" % [
			tr("RADIO_REQUEST_ACCEPT").format({"key": GameState.get_action_prompt(&"radio_yes")}),
			tr("RADIO_REQUEST_DECLINE").format({"key": GameState.get_action_prompt(&"radio_no")}),
		]
		hint_label.visible = true
		return
	if mode != Mode.ACTIVE or director.active_call == null:
		return
	var dispatch_call: DispatchCall = director.active_call
	hint_label.visible = false
	status_label.visible = true
	match dispatch_call.state:
		DispatchCall.STATE_EN_ROUTE:
			timer_label.text = format_time(dispatch_call.time_left_s)
			var distance: int = roundi(director.distance_to_player(dispatch_call.position))
			status_label.text = tr("DISPATCH_CARD_EN_ROUTE").format({"distance": distance})
		DispatchCall.STATE_ON_SCENE:
			timer_label.text = ""
			status_label.text = get_on_scene_text(dispatch_call)
		DispatchCall.STATE_TRANSPORT:
			timer_label.text = "" if dispatch_call.loaded else format_time(dispatch_call.transport_left_s)
			status_label.text = tr("DISPATCH_CARD_TRANSPORT_LOADED" if dispatch_call.loaded else "DISPATCH_CARD_TRANSPORT")


## Status line on the scene: arrests so far, or what to do with the boy.
func get_on_scene_text(dispatch_call: DispatchCall) -> String:
	if not dispatch_call.hint_key.is_empty():
		return tr(dispatch_call.hint_key).format(dispatch_call.hint_args)
	if dispatch_call.suspects_count <= 0:
		return tr("DISPATCH_CARD_ON_SCENE_EMPTY")
	if dispatch_call.type != null and dispatch_call.type.kid_call:
		return tr("DISPATCH_CARD_ON_SCENE_KID").format({"key": GameState.get_action_prompt(&"interact")})
	return tr("DISPATCH_CARD_ON_SCENE").format({"arrested": dispatch_call.arrested_count, "total": dispatch_call.suspects_count})


## "m:ss" of [param seconds] (never negative).
static func format_time(seconds: float) -> String:
	var whole: int = maxi(ceili(seconds), 0)
	return "%d:%02d" % [int(float(whole) / 60.0), whole % 60]


func _on_request_timer(request_id: int, left_s: float, _total_s: float) -> void:
	if director != null and director.offered_call != null and director.offered_call.request_id == request_id:
		_offer_left_s = left_s
		if mode == Mode.OFFER:
			timer_label.text = format_time(left_s)
			sync_radio_prompt()


## The monitor wall's picture of [param camera_id] (its tile's SubViewport, already rendered by the wall;
## no extra render), or null when the wall is closed or does not show that camera.
func _find_wall_viewport(camera_id: StringName) -> SubViewport:
	var wall: MonitorWall = _find_wall(get_tree().root) if is_inside_tree() else null
	if wall == null:
		return null
	for tile: MonitorTile in wall.tiles:
		if tile != null and tile.camera_id == camera_id and tile.sub_viewport != null:
			return tile.sub_viewport
	return null


func _find_wall(node: Node) -> MonitorWall:
	if node is MonitorWall:
		return node as MonitorWall
	for child: Node in node.get_children():
		var found: MonitorWall = _find_wall(child)
		if found != null:
			return found
	return null


# --- Results and notices -------------------------------------------------------------------------------------------

func _on_call_closed(dispatch_call: DispatchCall) -> void:
	if dispatch_call.outcome == DispatchCall.OUTCOME_DECLINED:
		return
	# A unit's call, or one that waited in vain: Shalom and the unit say it on the radio, no card.
	if dispatch_call.unit_id != &"" or not dispatch_call.by_player:
		return
	show_result(get_result_title_key(dispatch_call), dispatch_call.result, get_result_color(dispatch_call))


## Title key of a closed call's result card.
static func get_result_title_key(dispatch_call: DispatchCall) -> String:
	match dispatch_call.outcome:
		DispatchCall.OUTCOME_EXPIRED:
			return "DISPATCH_CARD_RESULT_EXPIRED"
		DispatchCall.OUTCOME_ESCAPED:
			return "DISPATCH_CARD_RESULT_ESCAPED"
		DispatchCall.OUTCOME_CANCELLED:
			return "DISPATCH_CARD_RESULT_CANCELLED"
		DispatchCall.OUTCOME_FAILED:
			return "OFF_CARD_RESULT_FAILED"
	if dispatch_call.talked_count > 0 and dispatch_call.arrested_count == 0:
		return "DISPATCH_CARD_RESULT_KID"
	if bool(dispatch_call.result.get("clean", false)):
		return "DISPATCH_CARD_RESULT_CLEAN"
	return "DISPATCH_CARD_RESULT_DONE"


static func get_result_color(dispatch_call: DispatchCall) -> Color:
	if dispatch_call.outcome == DispatchCall.OUTCOME_RESOLVED:
		return COLOR_GOOD
	if dispatch_call.outcome == DispatchCall.OUTCOME_CANCELLED:
		return Constants.UI_COLOR_TEXT_DIM
	return COLOR_BAD


## Lines of a result: XP (or XP lost), station money, self transport, crime change.
static func get_result_lines(result: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var xp: int = int(result.get("xp", 0))
	if xp > 0:
		lines.append(str(TranslationServer.translate("DISPATCH_RESULT_XP")).format({"xp": xp}))
	elif xp < 0:
		lines.append(str(TranslationServer.translate("DISPATCH_RESULT_XP_LOST")).format({"xp": -xp}))
	var money: int = int(result.get("money", 0))
	if money > 0:
		lines.append(str(TranslationServer.translate("DISPATCH_RESULT_MONEY")).format({"money": "$%d" % money}))
	if bool(result.get("self_transport", false)):
		lines.append(str(TranslationServer.translate("DISPATCH_RESULT_SELF_TRANSPORT")))
	var crime: float = float(result.get("crime", 0.0))
	if crime < -0.01:
		lines.append(str(TranslationServer.translate("DISPATCH_RESULT_CRIME_DOWN")))
	elif crime > 0.01:
		lines.append(str(TranslationServer.translate("DISPATCH_RESULT_CRIME_UP")))
	return lines


## Shows a result card for a few seconds.
func show_result(title_key: String, result: Dictionary, color: Color) -> void:
	mode = Mode.RESULT
	_show_left_s = director.settings.result_show_s if director != null else NOTICE_SHOW_S
	header_label.text = tr("DISPATCH_CARD_HEADER")
	timer_label.text = ""
	title_label.text = tr(title_key)
	title_label.modulate = color
	place_label.visible = false
	still.visible = false
	detail_label.visible = false
	var lines: Array[String] = get_result_lines(result)
	facts_label.text = "\n".join(lines)
	facts_label.visible = not lines.is_empty()
	facts_label.modulate = Constants.UI_COLOR_TEXT
	status_label.visible = false
	hint_label.visible = false
	card.visible = true


func _on_open_world_arrest(result: Dictionary) -> void:
	if mode == Mode.OFFER or mode == Mode.ACTIVE:
		return
	show_result("DISPATCH_CARD_RESULT_OPEN_WORLD", result, COLOR_GOOD)


func _on_street_crime(info: Dictionary) -> void:
	if mode == Mode.OFFER or mode == Mode.ACTIVE:
		return
	mode = Mode.NOTICE
	_show_left_s = NOTICE_SHOW_S
	header_label.text = tr("DISPATCH_STREET_CRIME_HEADER")
	timer_label.text = ""
	title_label.text = tr("DISPATCH_STREET_CRIME_TITLE")
	title_label.modulate = COLOR_WARN
	var street_id: StringName = info.get("street_id", &"") as StringName
	var street_name: String = ""
	if director != null and director.layout != null:
		street_name = tr(str(director.layout.get_street(street_id).get("name_key", "")))
	place_label.text = tr("DISPATCH_STREET_CRIME_PLACE").format({"street": street_name})
	place_label.visible = not street_name.is_empty()
	still.visible = false
	detail_label.visible = false
	facts_label.visible = false
	status_label.visible = false
	hint_label.text = tr("DISPATCH_STREET_CRIME_HINT").format({"key": GameState.get_action_prompt(&"shout")})
	hint_label.visible = true
	card.visible = true
