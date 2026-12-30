class_name TabCameras
extends TabletTab
## Cameras tab (CLAUDE.md §7.11, partF §13): the monitor wall in small. Closed until the camera room (rank 12) is
## built; in a vehicle it works only when the car stands or drives up to 20 km/h. A page for every district, one live
## picture, a mark on what it shows, a unit sent there, the wanted plates and the officer who watches. Running a
## recording back is done only in the room itself.

const PICTURE: Vector2 = Vector2(576.0, 324.0)
const SIDE_WIDTH: float = 268.0

var district: int = -1
var view: LiveCameraView = null

var _lock: StringName = &"x"
var _list: VBoxContainer = null


func refresh() -> void:
	var shown: StringName = view.camera_id if is_instance_valid(view) else &""
	TabletKit.clear_children(self)
	view = null
	_lock = _get_lock()
	if _lock == TabletModel.CAMERAS_LOCK_NO_ROOM:
		_add_locked_room()
		return
	if _lock == TabletModel.CAMERAS_LOCK_SPEED:
		_add_locked_speed()
		return
	if district < 0:
		district = _first_district()
	_add_pages()
	var row: HBoxContainer = TabletKit.add_row(self, 12)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var side: VBoxContainer = TabletKit.add_column(row, 0)
	side.custom_minimum_size = Vector2(SIDE_WIDTH, 0.0)
	_list = TabletKit.add_scroll_column(side, 5)
	var main: VBoxContainer = TabletKit.add_column(row, 8)
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	view = LiveCameraView.new()
	view.custom_minimum_size = PICTURE
	view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	main.add_child(view)
	_add_list()
	_add_tools(main)
	_add_watcher(main)
	_add_plates(main)
	var ids: Array[StringName] = _get_working()
	view.show_camera(shown if ids.has(shown) else (ids[0] if not ids.is_empty() else &""))
	_mark_current()


func _get_lock() -> StringName:
	return TabletModel.cameras_lock(context.in_vehicle(), context.speed_kmh(), context.settings.speed_lock_kmh)


## Rebuilds when the lock changes (the car sped up or stopped).
func live_update() -> void:
	if _get_lock() != _lock:
		refresh()


func _first_district() -> int:
	for d: int in Constants.DISTRICT_COUNT:
		if int(TabletModel.camera_counts(d)["installed"]) > 0:
			return d
	return 0


func _get_working() -> Array[StringName]:
	var ids: Array[StringName] = []
	for camera_id: StringName in CameraSystem.get_district_point_ids(district) + CameraSystem.pinned:
		if CameraSystem.is_working(camera_id) and not ids.has(camera_id):
			ids.append(camera_id)
	return ids


func _add_pages() -> void:
	var row: HBoxContainer = TabletKit.add_row(self, 6)
	for d: int in Constants.DISTRICT_COUNT:
		var counts: Dictionary = TabletModel.camera_counts(d)
		if not CameraSystem.is_district_open(d) and int(counts["installed"]) == 0:
			continue
		var button: Button = TabletKit.add_button(row, tr(CameraSystem.get_district_short_key(d)), TabletKit.SMALL_SIZE)
		button.toggle_mode = true
		button.button_pressed = d == district
		button.set_meta(&"district", d)
		button.pressed.connect(func() -> void:
			district = d
			refresh()
			focus_by_meta(&"district", d))


func _add_list() -> void:
	for camera_id: StringName in CameraSystem.get_district_point_ids(district):
		var state: StringName = CameraSystem.get_state(camera_id)
		var button: Button = TabletKit.add_button(_list, CameraSystem.get_screen_name(camera_id), TabletKit.TINY_SIZE)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.clip_text = true
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(SIDE_WIDTH - 20.0, 40.0)
		button.disabled = state != CameraSystem.STATE_INSTALLED
		button.set_meta(&"camera", camera_id)
		button.pressed.connect(func() -> void:
			view.show_camera(camera_id)
			_mark_current())
		if state != CameraSystem.STATE_INSTALLED:
			var key: String = "TABLET_CAMERAS_STATE_BROKEN" if state == CameraSystem.STATE_BROKEN else "TABLET_CAMERAS_STATE_FREE"
			TabletKit.add_text(_list, tr(key), TabletKit.TINY_SIZE, TabletKit.WARN if state == CameraSystem.STATE_BROKEN else TabletKit.DIM)


func _mark_current() -> void:
	for node: Node in _list.get_children():
		if node is Button:
			(node as Button).set_pressed_no_signal(node.get_meta(&"camera") == view.camera_id)


func _add_tools(parent: Control) -> void:
	var row: HBoxContainer = TabletKit.add_row(parent, 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var mark: Button = TabletKit.add_button(row, tr("TABLET_CAMERAS_MARK"))
	mark.pressed.connect(mark_center)
	var send: Button = TabletKit.add_button(row, tr("TABLET_CAMERAS_SEND_UNIT"))
	send.pressed.connect(send_unit)
	var clip: Button = TabletKit.add_button(row, tr("TABLET_CAMERAS_CLIP"))
	clip.pressed.connect(func() -> void: notice_requested.emit(tr("TABLET_CAMERAS_CLIP_DONE" if not CameraSystem.save_clip(view.camera_id).is_empty() else "CAM_WALL_CLIP_FAILED")))
	TabletKit.add_text(row, tr("TABLET_CAMERAS_TURN_HINT"), TabletKit.TINY_SIZE, TabletKit.DIM).size_flags_vertical = Control.SIZE_SHRINK_CENTER


## Marks what is in the middle of the picture (T on the wall).
func mark_center() -> String:
	var letter: String = view.mark_center()
	if letter != "":
		notice_requested.emit(tr("CAM_WALL_MARKED").format({"letter": letter}))
	return letter


## Sends the unit nearest to the picture: after a marked car, to arrest a marked man, or just there.
func send_unit() -> bool:
	if view.mark_center() == "":
		return false
	var unit: StringName = CameraSystem.find_nearest_unit(view.get_street_point())
	if unit == &"":
		unit = &"partners"
	var command: StringName = &"move_to"
	var tracker: CameraTracker = CameraSystem.tracker
	if tracker.is_following():
		command = &"pursue" if tracker.kind == CameraRecorder.KIND_CAR else &"arrest_marked"
	var sent: bool = RadioSystem.send_command(unit, command) or RadioSystem.send_command(unit, &"move_to")
	notice_requested.emit(tr("TABLET_CAMERAS_SENT").format({"unit": RadioSystem.get_call_sign(unit)}) if sent else tr("TABLET_CAMERAS_NO_UNIT"))
	return sent


func _add_watcher(parent: Control) -> void:
	var watcher: CameraWatcher = CameraSystem.watcher
	var row: HBoxContainer = TabletKit.add_row(TabletKit.add_card(parent, TabletKit.CARD, 8), 10)
	TabletKit.add_text(row, tr("TABLET_CAMERAS_WATCHER"), TabletKit.SMALL_SIZE, TabletKit.SILVER)
	TabletKit.add_text(row, watcher.officer_name if watcher.officer_id != 0 else tr("TABLET_CAMERAS_WATCHER_NONE"), TabletKit.SMALL_SIZE, TabletKit.OFF_WHITE, &"ui_bold")
	TabletKit.add_spacer(row)
	if watcher.officer_id != 0:
		TabletKit.add_button(row, tr("TABLET_CAMERAS_WATCHER_RELEASE"), TabletKit.TINY_SIZE).pressed.connect(func() -> void:
			watcher.release()
			refresh())
		return
	var choose: Button = TabletKit.add_button(row, tr("TABLET_CAMERAS_WATCHER_CHOOSE"), TabletKit.TINY_SIZE)
	choose.set_meta(&"watcher", true)
	choose.pressed.connect(choose_watcher)


func choose_watcher() -> void:
	var popup: TabletPopup = TabletPopup.open_on(self, tr("TABLET_CAMERAS_WATCHER_TITLE"))
	TabletKit.add_paragraph(popup.column, tr("TABLET_CAMERAS_WATCHER_TEXT"), TabletKit.SMALL_SIZE)
	var men: Array[Dictionary] = CameraWatcher.get_candidates()
	men.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["skill"]) > int(b["skill"]))
	if men.is_empty():
		TabletKit.add_paragraph(popup.column, tr("TABLET_CAMERAS_WATCHER_EMPTY"), TabletKit.TEXT_SIZE, TabletKit.WARN)
	for man: Dictionary in men.slice(0, 6):
		var button: Button = TabletKit.add_button(popup.column, tr("TABLET_CAMERAS_WATCHER_MAN").format({"name": man["name"], "skill": TabletText.number_ltr(man["skill"])}))
		button.pressed.connect(func() -> void:
			CameraSystem.watcher.assign(man["id"])
			popup.close()
			refresh())
	popup.add_cancel(popup.column)
	popup.focus_first()


func _add_plates(parent: Control) -> void:
	if CameraSystem.wanted_plates.is_empty():
		return
	var flow: HFlowContainer = HFlowContainer.new()
	flow.add_theme_constant_override(&"h_separation", 8)
	parent.add_child(flow)
	TabletKit.add_text(flow, tr("TABLET_CAMERAS_WANTED"), TabletKit.TINY_SIZE, TabletKit.DIM)
	for plate: String in CameraSystem.wanted_plates.slice(maxi(CameraSystem.wanted_plates.size() - 6, 0)):
		TabletKit.add_value(TabletKit.add_card(flow, Color(0.9, 0.9, 0.86), 4), plate, TabletKit.TINY_SIZE, StationScreen.INK)


func first_focus() -> Control:
	return _find_focusable(_list) if is_instance_valid(_list) else super()


func _add_locked_room() -> void:
	var terms: Dictionary = TabletModel.camera_room_terms()
	var card: PanelContainer = TabletKit.add_card(self, TabletKit.CARD_LOCKED)
	var column: VBoxContainer = TabletKit.add_column(card, 10)
	TabletKit.add_header(column, tr("TABLET_CAMERAS_LOCKED_TITLE"), TabletKit.GOLD)
	var rank: int = int(terms["rank"])
	TabletKit.add_paragraph(column, tr("TABLET_CAMERAS_LOCKED_BODY").format({
		"rank": TabletText.number_ltr(rank),
		"name": tr(RankSystem.get_rank_name_key(rank)),
		"price": TabletText.money_ltr(int(terms["price"]))}), TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE)
	TabletKit.add_paragraph(column, tr("TABLET_CAMERAS_LOCKED_NOW"), TabletKit.SMALL_SIZE)


func _add_locked_speed() -> void:
	var card: PanelContainer = TabletKit.add_card(self, TabletKit.CARD_LOCKED)
	var column: VBoxContainer = TabletKit.add_column(card, 10)
	TabletKit.add_header(column, tr("TABLET_CAMERAS_SPEED_TITLE"), TabletKit.WARN)
	TabletKit.add_paragraph(column, tr("TABLET_CAMERAS_SPEED_BODY").format({
		"limit": TabletText.number_ltr(roundi(context.settings.speed_lock_kmh))}), TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE)
