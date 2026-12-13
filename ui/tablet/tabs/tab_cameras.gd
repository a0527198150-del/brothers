class_name TabCameras
extends TabletTab
## Cameras tab (CLAUDE.md §7.11, partF): closed until the camera room (rank 12) is built, with the
## explanation; in a vehicle it works only when the car stands or drives up to 20 km/h. Open: every open
## district with its installed / broken / free points and each camera's state. The live picture stays on
## the monitor wall (one live camera render in the whole game).

var _lock: StringName = &"x"


func refresh() -> void:
	TabletKit.clear_children(self)
	_lock = TabletModel.cameras_lock(context.in_vehicle(), context.speed_kmh(), context.settings.speed_lock_kmh)
	if _lock == TabletModel.CAMERAS_LOCK_NO_ROOM:
		_add_locked_room()
		return
	if _lock == TabletModel.CAMERAS_LOCK_SPEED:
		_add_locked_speed()
		return
	var column: VBoxContainer = TabletKit.add_scroll_column(self, 8)
	TabletKit.add_paragraph(column, tr("TABLET_CAMERAS_LIVE_NOTE"))
	for d: int in Constants.DISTRICT_COUNT:
		if not TabletModel.is_district_open(d):
			continue
		_add_district(column, d)


## Rebuilds when the lock changes (the car sped up or stopped).
func live_update() -> void:
	var lock: StringName = TabletModel.cameras_lock(context.in_vehicle(), context.speed_kmh(), context.settings.speed_lock_kmh)
	if lock != _lock:
		refresh()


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


func _add_locked_speed() -> void:
	var card: PanelContainer = TabletKit.add_card(self, TabletKit.CARD_LOCKED)
	var column: VBoxContainer = TabletKit.add_column(card, 10)
	TabletKit.add_header(column, tr("TABLET_CAMERAS_SPEED_TITLE"), TabletKit.WARN)
	TabletKit.add_paragraph(column, tr("TABLET_CAMERAS_SPEED_BODY").format({
		"limit": TabletText.number_ltr(roundi(context.settings.speed_lock_kmh))}), TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE)


func _add_district(parent: Control, d: int) -> void:
	var counts: Dictionary = TabletModel.camera_counts(d)
	var card: PanelContainer = TabletKit.add_card(parent)
	var column: VBoxContainer = TabletKit.add_column(card, 6)
	var head: HBoxContainer = TabletKit.add_row(column, 16)
	TabletKit.add_text(head, tr(CrimeSystem.get_district_name_key(d)), TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE, &"ui_bold")
	TabletKit.add_spacer(head)
	_add_count(head, "TABLET_CAMERAS_INSTALLED", int(counts["installed"]), MapIcons.SIREN_BLUE.lightened(0.3))
	_add_count(head, "TABLET_CAMERAS_BROKEN", int(counts["broken"]), MapIcons.SIREN_RED.lightened(0.2))
	_add_count(head, "TABLET_CAMERAS_POINTS", int(counts["points"]), TabletKit.SILVER)
	for camera_id: StringName in CameraSystem.get_district_point_ids(d):
		var row: HBoxContainer = TabletKit.add_row(column, 10)
		TabletKit.add_text(row, CameraSystem.get_screen_name(camera_id), TabletKit.SMALL_SIZE, TabletKit.OFF_WHITE)
		TabletKit.add_spacer(row)
		var state: StringName = CameraSystem.get_state(camera_id)
		if state == CameraSystem.STATE_INSTALLED:
			TabletKit.add_text(row, tr("TABLET_CAMERAS_STATE_INSTALLED"), TabletKit.SMALL_SIZE, MapIcons.SIREN_BLUE.lightened(0.35))
		elif state == CameraSystem.STATE_BROKEN:
			TabletKit.add_text(row, tr("TABLET_CAMERAS_STATE_BROKEN"), TabletKit.SMALL_SIZE, MapIcons.SIREN_RED.lightened(0.25))
		else:
			TabletKit.add_text(row, tr("TABLET_CAMERAS_STATE_FREE"), TabletKit.SMALL_SIZE, TabletKit.DIM)


func _add_count(parent: Control, key: String, value: int, color: Color) -> void:
	TabletKit.add_text(parent, tr(key), TabletKit.SMALL_SIZE, TabletKit.DIM)
	TabletKit.add_value(parent, str(value), TabletKit.TEXT_SIZE, color)
