class_name MonitorWall
extends Control
## The monitor wall in the station (CLAUDE.md §7.11, partE "monitor wall", partF §5 and §13). Sit with E,
## stand up with Esc. A 3×3 grid: the 6 cameras of one district + 3 pinned places, pages by district (A / D).
## Exactly one live screen – the selected one – drawn by one 320×180 SubViewport with UPDATE_ONCE every
## Constants.CAMERA_LIVE_INTERVAL_S (10 fps); every other screen is a small still refreshed in turns, one
## every Constants.CAMERA_SNAPSHOT_INTERVAL_S. Every request goes through CameraSystem.claim_render_frame(),
## so there is never more than one camera render in a frame. Click (or Enter / pad A) enlarges the selected
## screen: mouse / right stick rotate (±90°, ±20°), wheel zooms ×1..×4, T marks, hold T clears the marks,
## hold Q opens the radio wheel with the nearest unit chosen, Z saves the last 20 s as data, Space pauses,
## arrows step frames of the event log, a rectangle dragged on a paused picture reads a plate, R / F scrub the
## log with the camera room, hold Space returns to live, right click / Esc returns to the grid.
## Uses the wall_* actions of the Input Map plus mark (T), radio_wheel (Q), radio_yes / radio_no (Y / N).

signal stood_up
signal camera_enlarged(camera_id: StringName)
signal returned_to_grid

const GRID_COLUMNS: int = 3
const DISTRICT_SLOTS: int = 6
const CAMERA_NEAR_M: float = 0.2
const CLOCK_UPDATE_INTERVAL_S: float = 0.25
const MARK_UPDATE_INTERVAL_S: float = 0.2
const SECONDS_PER_MINUTE: float = 60.0
const BACKGROUND_TOP: Color = Color(0.05, 0.06, 0.08)
const BACKGROUND_BOTTOM: Color = Color(0.02, 0.025, 0.035)
const HEADER_COLOR: Color = Color(0.09, 0.11, 0.15, 0.96)
const HEADER_LINE: Color = Color(0.36, 0.6, 0.98, 0.7)
const TEXT_COLOR: Color = Color(0.93, 0.95, 0.97)
const DIM_TEXT: Color = Color(0.62, 0.67, 0.74)
const GOLD: Color = Color(0.95, 0.8, 0.35)
const GRID_SEPARATION_PX: int = 14
const PAGE_MARGIN_PX: int = 22
const MARK_PICK_RADIUS_PX: float = 40.0
const STICK_DEADZONE: float = 0.2

var is_open: bool = false
var enlarged: bool = false
var selected_slot: int = 0
var page_index: int = 0
## District index of each page.
var pages: Array[int] = []
## Camera id of each of the 9 slots on the current page (&"" = free pin place).
var slot_ids: Array[StringName] = []
var tiles: Array[MonitorTile] = []
var live_viewport: SubViewport = null
var live_camera_node: Camera3D = null
var zoom_view: MonitorZoomView = null
var radio_wheel: RadioWheel = null
## Enlarged-view camera state (degrees around the point's pose, zoom ×1..×4).
var yaw_deg: float = 0.0
var pitch_deg: float = 0.0
var zoom: float = 1.0
var paused: bool = false
## How many samples back from the newest the paused picture is.
var frame_back: int = 0
## Live renders and still renders requested (for tests and the benchmark).
var live_renders: int = 0
var still_renders: int = 0
## Test hook: seconds between stills (default Constants.CAMERA_SNAPSHOT_INTERVAL_S).
var snapshot_interval_s: float = Constants.CAMERA_SNAPSHOT_INTERVAL_S
## Turn the main 3D view off while sitting (the world keeps running). Off when the renderer needs it.
var disable_main_3d_while_open: bool = false
## Bubbles of far cameras on this page (world/cameras/camera_bubble.gd), id -> Node3D.
var bubbles: Dictionary = {}

var _header_title: Label = null
var _header_page: Label = null
var _header_clock: Label = null
var _header_status: Label = null
var _legend: Label = null
var _grid: GridContainer = null
var _grid_holder: MarginContainer = null
var _live_left_s: float = 0.0
var _still_left_s: float = 0.0
var _still_cursor: int = 0
var _clock_left_s: float = 0.0
var _mark_left_s: float = 0.0
var _t_held_s: float = -1.0
var _space_held_s: float = -1.0
var _wheel_open: bool = false
var _main_3d_was_disabled: bool = false
var _bubble_root: Node3D = null
var _last_was_live: bool = false


func _init() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_RTL
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_live_viewport()
	_build_layout()
	_build_zoom_view()
	radio_wheel = RadioWheel.new()
	add_child(radio_wheel)
	radio_wheel.command_chosen.connect(_on_wheel_command)
	_bubble_root = Node3D.new()
	_bubble_root.name = "CameraBubbles"
	add_child(_bubble_root)
	CameraSystem.camera_state_changed.connect(_on_camera_state_changed)
	CameraSystem.camera_alert.connect(_on_camera_alert)
	CameraSystem.pinned_changed.connect(func(_ids: Array[StringName]) -> void: refresh_page())


func _process(delta: float) -> void:
	if not is_open:
		return
	_schedule_renders(delta)
	_clock_left_s -= delta
	if _clock_left_s <= 0.0:
		_clock_left_s = CLOCK_UPDATE_INTERVAL_S
		_update_clocks()
	if enlarged:
		_process_enlarged(delta)


## Sits down at the wall: builds the pages, selects the first working screen and starts the live picture.
func open() -> void:
	is_open = true
	visible = true
	enlarged = false
	zoom_view.visible = false
	_grid.visible = true
	_rebuild_pages()
	refresh_page()
	if disable_main_3d_while_open:
		_main_3d_was_disabled = get_viewport().disable_3d
		get_viewport().disable_3d = true
	_live_left_s = 0.0
	_still_left_s = 0.0
	_update_clocks()


## Stands up: stops every camera render and frees the bubbles.
func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	enlarged = false
	paused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if radio_wheel.is_open:
		radio_wheel.close(false)
	live_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_free_bubbles()
	if disable_main_3d_while_open:
		get_viewport().disable_3d = _main_3d_was_disabled
	CameraSystem.set_live_camera(&"")
	stood_up.emit()


## Districts that get a page: open districts and any district with an installed camera.
func _rebuild_pages() -> void:
	pages.clear()
	for district: int in Constants.DISTRICT_COUNT:
		var has_camera: bool = false
		for camera_id: StringName in CameraSystem.installed:
			var point: CameraPoint = CameraSystem.get_point(camera_id)
			if point != null and point.district == district:
				has_camera = true
		if has_camera or CameraSystem.is_district_open(district):
			pages.append(district)
	if pages.is_empty():
		pages.append(0)
	page_index = clampi(page_index, 0, pages.size() - 1)


## Rebuilds the 9 screens of the current page from CameraSystem (6 district points + 3 pinned).
func refresh_page() -> void:
	if not is_node_ready() or pages.is_empty():
		return
	var district: int = pages[page_index]
	slot_ids = CameraSystem.get_district_point_ids(district)
	while slot_ids.size() < DISTRICT_SLOTS:
		slot_ids.append(&"")
	for i: int in Constants.CAMERA_WALL_SCREENS - DISTRICT_SLOTS:
		slot_ids.append(CameraSystem.pinned[i] if i < CameraSystem.pinned.size() else &"")
	for i: int in tiles.size():
		var camera_id: StringName = slot_ids[i] if i < slot_ids.size() else &""
		var kind: MonitorTile.Kind = MonitorTile.Kind.PIN_SLOT
		if camera_id != &"":
			match CameraSystem.get_state(camera_id):
				CameraSystem.STATE_INSTALLED:
					kind = MonitorTile.Kind.WORKING
				CameraSystem.STATE_BROKEN:
					kind = MonitorTile.Kind.BROKEN
				_:
					kind = MonitorTile.Kind.EMPTY_POINT
		tiles[i].setup(camera_id, kind, i >= DISTRICT_SLOTS and camera_id != &"")
	_header_page.text = tr("CAM_WALL_PAGE").format({
		"district": tr(_district_name_key(district)), "page": page_index + 1, "pages": pages.size()})
	if not tiles[selected_slot].wants_still():
		selected_slot = _first_working_slot()
	select_slot(selected_slot)
	_ensure_bubbles()
	_update_status()
	_update_legend()


## Makes slot [param index] (0..8) the one live screen.
func select_slot(index: int) -> void:
	selected_slot = clampi(index, 0, tiles.size() - 1)
	for i: int in tiles.size():
		tiles[i].set_selected(i == selected_slot, live_viewport.get_texture())
	var camera_id: StringName = get_selected_camera()
	CameraSystem.set_live_camera(camera_id if tiles[selected_slot].wants_still() else &"")
	yaw_deg = 0.0
	pitch_deg = 0.0
	zoom = 1.0
	_apply_live_camera_pose()
	_live_left_s = 0.0


## Id of the selected screen's camera (&"" for a free place).
func get_selected_camera() -> StringName:
	return tiles[selected_slot].camera_id if selected_slot < tiles.size() else &""


## Goes to page [param index] (wraps around).
func go_to_page(index: int) -> void:
	if pages.is_empty():
		return
	page_index = posmod(index, pages.size())
	selected_slot = 0
	refresh_page()


## Enlarges the selected screen (only a working camera).
func enlarge() -> void:
	if not tiles[selected_slot].wants_still():
		return
	enlarged = true
	paused = false
	frame_back = 0
	_grid.visible = false
	zoom_view.visible = true
	zoom_view.set_texture(live_viewport.get_texture())
	_update_mouse_mode()
	_update_zoom_view()
	camera_enlarged.emit(get_selected_camera())


## Back from the enlarged screen to the grid.
func return_to_grid() -> void:
	if not enlarged:
		return
	enlarged = false
	paused = false
	zoom_view.visible = false
	_grid.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if radio_wheel.is_open:
		radio_wheel.close(false)
	yaw_deg = 0.0
	pitch_deg = 0.0
	zoom = 1.0
	_apply_live_camera_pose()
	tiles[selected_slot].set_selected(true, live_viewport.get_texture())
	_update_legend()
	returned_to_grid.emit()


## Rotates the enlarged camera by [param yaw_delta] / [param pitch_delta] degrees inside the limits.
func rotate_view(yaw_delta: float, pitch_delta: float) -> void:
	yaw_deg = clampf(yaw_deg + yaw_delta, -Constants.CAMERA_MAX_YAW_DEG, Constants.CAMERA_MAX_YAW_DEG)
	pitch_deg = clampf(pitch_deg + pitch_delta, -CameraSystem.settings.max_pitch_deg, CameraSystem.settings.max_pitch_deg)
	_apply_live_camera_pose()


## Sets the zoom (×1..×Constants.CAMERA_MAX_ZOOM).
func set_zoom(value: float) -> void:
	zoom = clampf(value, 1.0, Constants.CAMERA_MAX_ZOOM)
	_apply_live_camera_pose()


## Freezes or resumes the picture (Space). Resuming goes back to live.
func set_paused(value: bool) -> void:
	paused = value
	frame_back = 0
	_update_mouse_mode()
	_update_zoom_view()


## Mouse captured while the enlarged picture is live (the mouse turns the camera); visible on the grid,
## on a paused picture (to drag the plate rectangle) and while the radio wheel is open.
func _update_mouse_mode() -> void:
	var capture: bool = is_open and enlarged and not paused and not radio_wheel.is_open
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if capture else Input.MOUSE_MODE_VISIBLE


## Steps the paused picture [param steps] samples back (positive) or forward (negative) in the event log.
func step_frames(steps: int) -> void:
	if not paused:
		return
	frame_back = clampi(frame_back + steps, 0, maxi(CameraSystem.get_sample_count() - 1, 0))
	_update_zoom_view()


## Current pose of the live camera (point pose + rotation), Camera3D convention.
func get_live_transform() -> Transform3D:
	var base: Transform3D = CameraSystem.get_point_transform(get_selected_camera())
	var turned: Basis = base.basis * Basis.from_euler(Vector3(deg_to_rad(pitch_deg), deg_to_rad(yaw_deg), 0.0), EULER_ORDER_YXZ)
	return Transform3D(turned.orthonormalized(), base.origin)


## Field of view of the live camera after the zoom.
func get_live_fov() -> float:
	var point: CameraPoint = CameraSystem.get_point(get_selected_camera())
	var base_fov: float = point.fov_deg if point != null else live_camera_node.fov
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(base_fov) * 0.5) / zoom))


## T in the enlarged view: marks the tracked vehicle nearest the crosshair, else the ground under it.
## Returns the mark slot (-1 when nothing could be marked).
func mark_at_crosshair() -> int:
	var eye: Transform3D = get_live_transform()
	var fov: float = get_live_fov()
	var screen: Vector2 = Vector2(Constants.CAMERA_LIVE_SIZE)
	var center: Vector2 = screen * 0.5
	var best_id: StringName = &""
	var best_position: Vector3 = Vector3.ZERO
	var best_distance: float = MARK_PICK_RADIUS_PX
	for vehicle_id: Variant in CameraSystem.vehicles.keys():
		var world_point: Vector3 = (CameraSystem.vehicles[vehicle_id] as Dictionary)["position"] as Vector3
		var p: Vector2 = CameraSystem.project_point(eye, fov, screen, world_point)
		if p.x < 0.0:
			continue
		var distance: float = p.distance_to(center)
		if distance < best_distance:
			best_distance = distance
			best_id = vehicle_id as StringName
			best_position = world_point
	var slot: int = -1
	if best_id != &"":
		slot = RadioSystem.place_mark(best_position, best_id, &"vehicle")
	else:
		var forward: Vector3 = -eye.basis.z
		if forward.y < -0.01:
			var t: float = -eye.origin.y / forward.y
			slot = RadioSystem.place_mark(eye.origin + forward * t, &"", &"ground")
	if slot >= 0:
		zoom_view.show_message(tr("CAM_WALL_MARKED").format({"letter": RadioSystem.MARK_LETTERS[slot]}))
	_refresh_marks()
	return slot


## Opens the radio wheel over the screen with the unit nearest to the newest mark (or the crosshair) chosen.
func open_radio_wheel() -> void:
	if radio_wheel.is_open:
		return
	radio_wheel.open()
	_wheel_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var target: Vector3 = get_live_transform().origin
	for i: int in RadioSystem.MARK_SLOTS:
		var mark: Dictionary = RadioSystem.get_mark(i)
		if not mark.is_empty():
			target = mark["position"] as Vector3
	var candidates: Array[StringName] = []
	for recipient: Dictionary in radio_wheel.recipients:
		candidates.append(recipient["id"] as StringName)
	var nearest: StringName = CameraSystem.find_nearest_unit(target, candidates)
	for i: int in radio_wheel.recipients.size():
		if radio_wheel.recipients[i]["id"] == nearest:
			radio_wheel.select_recipient(i)


## Z: saves the last 20 s of the selected camera as evidence (data). Returns the clip.
func save_clip() -> Dictionary:
	var clip: Dictionary = CameraSystem.save_clip(get_selected_camera())
	if clip.is_empty():
		zoom_view.show_message(tr("CAM_WALL_CLIP_FAILED"))
	else:
		zoom_view.show_message(tr("CAM_WALL_CLIP_SAVED").format({"seconds": int(Constants.CAMERA_CLIP_SECONDS)}))
	return clip


## A rectangle drawn on the paused picture (320×180 pixels): reads the plate of the car inside it.
func read_plate(picture_rect: Rect2) -> Dictionary:
	if not paused:
		zoom_view.show_message(tr("CAM_WALL_PLATE_NEED_PAUSE"))
		return {}
	var index: int = CameraSystem.get_sample_count() - 1 - frame_back
	var result: Dictionary = CameraSystem.read_plate_in_rect(get_selected_camera(), get_live_transform(), get_live_fov(), zoom, Vector2(Constants.CAMERA_LIVE_SIZE), picture_rect, index)
	if result.is_empty():
		zoom_view.show_message(tr("CAM_WALL_PLATE_NONE"))
	elif bool(result["sharp"]):
		zoom_view.show_message(tr("CAM_WALL_PLATE_SHARP").format({"plate": isolate_ltr(str(result["plate"]))}))
	else:
		zoom_view.show_message(tr("CAM_WALL_PLATE_BLURRY").format({"plate": isolate_ltr(CameraSystem.blur_plate(str(result["plate"])))}))
	return result


# --- Rendering: one live screen at 10 fps, stills in turns, never two renders in a frame ----------------

func _schedule_renders(delta: float) -> void:
	_live_left_s -= delta
	_still_left_s -= delta
	var live_due: bool = tiles[selected_slot].wants_still() and not paused and _live_left_s <= 0.0
	var still_due: bool = not enlarged and _still_left_s <= 0.0
	# On a slow frame both are due: after a live render a waiting still goes first, so the stills never
	# starve; the live screen still gets at least every second frame.
	if live_due and not (still_due and _last_was_live):
		if CameraSystem.claim_render_frame():
			_apply_live_camera_pose()
			live_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
			live_renders += 1
			_last_was_live = true
			_live_left_s = maxf(_live_left_s + Constants.CAMERA_LIVE_INTERVAL_S, 0.0)
		return
	if not still_due:
		return
	var tile: MonitorTile = _next_still_tile()
	if tile == null:
		_still_left_s = snapshot_interval_s
		_last_was_live = false
		return
	if CameraSystem.claim_render_frame():
		tile.request_still_render()
		still_renders += 1
		_last_was_live = false
		_still_left_s = snapshot_interval_s


func _next_still_tile() -> MonitorTile:
	for step: int in tiles.size():
		var index: int = (_still_cursor + step) % tiles.size()
		if index != selected_slot and tiles[index].wants_still():
			_still_cursor = index + 1
			return tiles[index]
	return null


func _apply_live_camera_pose() -> void:
	if live_camera_node == null or get_selected_camera() == &"":
		return
	live_camera_node.global_transform = get_live_transform()
	live_camera_node.fov = get_live_fov()


# --- Input ---------------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		return
	if enlarged:
		_enlarged_input(event)
	else:
		_grid_input(event)


func _grid_input(event: InputEvent) -> void:
	for i: int in Constants.CAMERA_WALL_SCREENS:
		if event.is_action_pressed(StringName("wall_select_%d" % (i + 1))):
			if selected_slot == i:
				enlarge()
			else:
				select_slot(i)
			_accept()
			return
	if event.is_action_pressed(&"wall_page_prev") or event.is_action_pressed(&"wall_zoom_in"):
		go_to_page(page_index - 1)
		_accept()
	elif event.is_action_pressed(&"wall_page_next") or event.is_action_pressed(&"wall_zoom_out"):
		go_to_page(page_index + 1)
		_accept()
	elif event.is_action_pressed(&"ui_accept"):
		enlarge()
		_accept()
	elif event.is_action_pressed(&"wall_stand"):
		close()
		_accept()


func _enlarged_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_RIGHT and not radio_wheel.is_open:
		return_to_grid()
		_accept()
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and not paused and not radio_wheel.is_open:
		var k: float = CameraSystem.settings.mouse_degrees_per_px / zoom
		rotate_view(-motion.relative.x * k, -motion.relative.y * k)
		return
	if event.is_action_pressed(&"wall_stand"):
		return_to_grid()
		_accept()
	elif event.is_action_pressed(&"wall_zoom_in"):
		set_zoom(zoom + CameraSystem.settings.zoom_step)
		_accept()
	elif event.is_action_pressed(&"wall_zoom_out"):
		set_zoom(zoom - CameraSystem.settings.zoom_step)
		_accept()
	elif event.is_action_pressed(&"wall_page_prev"):
		_step_camera(-1)
		_accept()
	elif event.is_action_pressed(&"wall_page_next"):
		_step_camera(1)
		_accept()
	elif event.is_action_pressed(&"wall_save_clip"):
		save_clip()
		_accept()
	elif event.is_action_pressed(&"wall_pause"):
		_space_held_s = 0.0
		_accept()
	elif event.is_action_released(&"wall_pause"):
		if _space_held_s >= 0.0 and _space_held_s < CameraSystem.settings.hold_threshold_s:
			set_paused(not paused)
		_space_held_s = -1.0
		_accept()
	elif event.is_action_pressed(&"wall_frame_prev"):
		step_frames(1)
		_accept()
	elif event.is_action_pressed(&"wall_frame_next"):
		step_frames(-1)
		_accept()
	elif event.is_action_pressed(&"mark"):
		_t_held_s = 0.0
		_accept()
	elif event.is_action_released(&"mark"):
		if _t_held_s >= 0.0 and _t_held_s < CameraSystem.settings.hold_threshold_s:
			mark_at_crosshair()
		_t_held_s = -1.0
		_accept()
	elif event.is_action_pressed(&"radio_wheel"):
		open_radio_wheel()
		_accept()
	elif event.is_action_released(&"radio_wheel"):
		if radio_wheel.is_open:
			radio_wheel.close(true)
		_wheel_open = false
		_update_mouse_mode()
		_accept()
	elif event.is_action_pressed(&"radio_yes"):
		RadioSystem.answer_request(true)
		_accept()
	elif event.is_action_pressed(&"radio_no"):
		RadioSystem.answer_request(false)
		_accept()


func _process_enlarged(delta: float) -> void:
	if _t_held_s >= 0.0:
		_t_held_s += delta
		if _t_held_s >= CameraSystem.settings.hold_threshold_s:
			RadioSystem.clear_all_marks()
			zoom_view.show_message(tr("CAM_WALL_MARKS_CLEARED"))
			_t_held_s = -1.0
	if _space_held_s >= 0.0:
		_space_held_s += delta
		if _space_held_s >= CameraSystem.settings.hold_threshold_s:
			set_paused(false)
			_space_held_s = -1.0
	if paused and CameraSystem.has_camera_room():
		if Input.is_action_pressed(&"wall_rewind"):
			step_frames(1)
		elif Input.is_action_pressed(&"wall_forward"):
			step_frames(-1)
	if not paused and not radio_wheel.is_open:
		var stick: Vector2 = Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down", STICK_DEADZONE)
		if stick != Vector2.ZERO:
			var k: float = CameraSystem.settings.stick_degrees_per_s * delta / zoom
			rotate_view(-stick.x * k, -stick.y * k)
	_mark_left_s -= delta
	if _mark_left_s <= 0.0:
		_mark_left_s = MARK_UPDATE_INTERVAL_S
		_follow_marked_vehicles()
		_refresh_marks()
	_update_zoom_view()


func _step_camera(direction: int) -> void:
	for step: int in range(1, tiles.size()):
		var index: int = posmod(selected_slot + step * direction, tiles.size())
		if tiles[index].wants_still():
			select_slot(index)
			zoom_view.set_texture(live_viewport.get_texture())
			paused = false
			_update_zoom_view()
			return


func _on_wheel_command(recipient_id: StringName, command_id: StringName) -> void:
	RadioSystem.send_command(recipient_id, command_id)


func _accept() -> void:
	var viewport: Viewport = get_viewport()
	if viewport != null:
		viewport.set_input_as_handled()


# --- Marks, labels, status ------------------------------------------------------------------------------

func _follow_marked_vehicles() -> void:
	for i: int in RadioSystem.MARK_SLOTS:
		var mark: Dictionary = RadioSystem.get_mark(i)
		if mark.is_empty():
			continue
		var target: StringName = mark.get("target_id", &"") as StringName
		if target != &"" and CameraSystem.vehicles.has(target):
			RadioSystem.update_mark_position(i, (CameraSystem.vehicles[target] as Dictionary)["position"] as Vector3)


func _refresh_marks() -> void:
	var eye: Transform3D = get_live_transform()
	var fov: float = get_live_fov()
	var result: Array[Dictionary] = []
	for i: int in RadioSystem.MARK_SLOTS:
		var mark: Dictionary = RadioSystem.get_mark(i)
		if mark.is_empty():
			continue
		var p: Vector2 = CameraSystem.project_point(eye, fov, Vector2(Constants.CAMERA_LIVE_SIZE), mark["position"] as Vector3)
		if p.x >= 0.0:
			result.append({"letter": RadioSystem.MARK_LETTERS[i], "pos": p})
	zoom_view.marks = result
	zoom_view.queue_redraw()


func _update_zoom_view() -> void:
	if zoom_view == null:
		return
	var back_s: float = float(frame_back) / maxf(CameraSystem.settings.sample_hz, 0.1)
	zoom_view.set_view_state(paused, back_s, zoom, yaw_deg, pitch_deg, CameraSystem.has_camera_room())
	zoom_view.set_texts(CameraSystem.get_screen_name(get_selected_camera()), _clock_text(), "")
	_legend.text = _legend_text()


func _update_clocks() -> void:
	var text: String = _clock_text()
	for tile: MonitorTile in tiles:
		tile.set_clock_text(text)
	_header_clock.text = text
	_update_status()


func _clock_text() -> String:
	var total_minutes: float = TimeWeather.hour * Constants.MINUTES_PER_HOUR
	var hours: int = int(TimeWeather.hour) % int(Constants.HOURS_PER_DAY)
	var minutes: int = int(total_minutes) % int(Constants.MINUTES_PER_HOUR)
	var seconds: int = int((total_minutes - floorf(total_minutes)) * SECONDS_PER_MINUTE)
	return tr("CAM_WALL_CLOCK").format({"day": TimeWeather.day, "time": "%02d:%02d:%02d" % [hours, minutes, seconds]})


func _update_status() -> void:
	var broken_count: int = CameraSystem.broken.size()
	_header_status.text = tr("CAM_WALL_STATUS").format({
		"working": CameraSystem.installed.size() - broken_count, "broken": broken_count}) \
		+ "   ·   " + tr("CAM_WALL_FUNDS").format({"funds": isolate_ltr(format_money(EconomySystem.station_funds))})


func _update_legend() -> void:
	_legend.text = _legend_text()


func _legend_text() -> String:
	var parts: Array[String] = []
	if enlarged:
		parts.append(_prompt_text(tr("CAM_KEY_MOUSE"), "CAM_ACT_ROTATE"))
		parts.append(_prompt_text(tr("CAM_KEY_WHEEL"), "CAM_ACT_ZOOM"))
		parts.append(_prompt_text(GameState.get_action_prompt(&"mark"), "CAM_ACT_MARK"))
		parts.append(_prompt_text(GameState.get_action_prompt(&"radio_wheel"), "CAM_ACT_SEND"))
		parts.append(_prompt_text(GameState.get_action_prompt(&"wall_save_clip"), "CAM_ACT_CLIP"))
		parts.append(_prompt_text(GameState.get_action_prompt(&"wall_pause"), "CAM_ACT_PAUSE"))
		if paused:
			parts.append(_prompt_text(GameState.get_action_prompt(&"wall_frame_prev") + " / " + GameState.get_action_prompt(&"wall_frame_next"), "CAM_ACT_FRAME"))
			parts.append(_prompt_text(tr("CAM_KEY_DRAG"), "CAM_ACT_PLATE"))
		parts.append(_prompt_text(GameState.get_action_prompt(&"wall_page_prev") + " / " + GameState.get_action_prompt(&"wall_page_next"), "CAM_ACT_NEXT_CAMERA"))
		parts.append(_prompt_text(GameState.get_action_prompt(&"wall_stand"), "CAM_ACT_BACK"))
	else:
		parts.append(_prompt_text(tr("CAM_KEY_DIGITS"), "CAM_ACT_SELECT"))
		parts.append(_prompt_text(tr("CAM_KEY_MOUSE"), "CAM_ACT_ENLARGE"))
		parts.append(_prompt_text(GameState.get_action_prompt(&"wall_page_prev") + " / " + GameState.get_action_prompt(&"wall_page_next"), "CAM_ACT_PAGE"))
		parts.append(_prompt_text(GameState.get_action_prompt(&"wall_stand"), "CAM_ACT_STAND"))
	return "    ".join(parts)


func _prompt_text(key_text: String, action_key: String) -> String:
	return tr("PROMPT_FORMAT").format({"key": isolate_ltr(key_text), "action": tr(action_key)})


## Wraps digits / Latin text (keys, plates, money) so it keeps its order inside Hebrew lines.
static func isolate_ltr(text: String) -> String:
	return String.chr(0x2066) + text + String.chr(0x2069)


## Dollars with thousands separators, e.g. 5000 -> "$5,000".
static func format_money(amount: int) -> String:
	var digits: String = str(absi(amount))
	var result: String = ""
	while digits.length() > 3:
		result = "," + digits.substr(digits.length() - 3) + result
		digits = digits.substr(0, digits.length() - 3)
	return ("-$" if amount < 0 else "$") + digits + result


func _district_name_key(district: int) -> String:
	var data: Resource = CrimeSystem.get_district_data(district) as Resource
	if data != null:
		return str(data.get(&"name_key"))
	return CameraSystem.get_district_short_key(district)


func _first_working_slot() -> int:
	for i: int in tiles.size():
		if tiles[i].wants_still():
			return i
	return 0


func _on_camera_state_changed(_camera_id: StringName, _state: StringName) -> void:
	if is_open:
		refresh_page()


func _on_camera_alert(camera_id: StringName, _event_id: StringName) -> void:
	for tile: MonitorTile in tiles:
		if tile.camera_id == camera_id:
			tile.flash_alert()


# --- Bubbles of far cameras -------------------------------------------------------------------------------

func _ensure_bubbles() -> void:
	var wanted: Array[StringName] = []
	for tile: MonitorTile in tiles:
		if tile.camera_id != &"" and tile.kind != MonitorTile.Kind.PIN_SLOT and not CameraSystem.has_world_pose(tile.camera_id) and CameraSystem.installed.has(tile.camera_id):
			wanted.append(tile.camera_id)
	for camera_id: Variant in bubbles.keys():
		if not wanted.has(camera_id as StringName):
			(bubbles[camera_id] as Node).queue_free()
			bubbles.erase(camera_id)
	for camera_id: StringName in wanted:
		if not bubbles.has(camera_id):
			var bubble: CameraBubble = CameraBubble.new()
			bubble.setup(CameraSystem.get_point(camera_id), camera_id == get_selected_camera())
			_bubble_root.add_child(bubble)
			bubbles[camera_id] = bubble


func _free_bubbles() -> void:
	for camera_id: Variant in bubbles.keys():
		(bubbles[camera_id] as Node).queue_free()
	bubbles.clear()


# --- Building the UI --------------------------------------------------------------------------------------

func _build_live_viewport() -> void:
	live_viewport = SubViewport.new()
	live_viewport.size = Constants.CAMERA_LIVE_SIZE
	live_viewport.own_world_3d = false
	live_viewport.positional_shadow_atlas_size = 0
	live_viewport.msaa_3d = Viewport.MSAA_DISABLED
	live_viewport.use_occlusion_culling = true
	live_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	live_viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	live_viewport.audio_listener_enable_3d = false
	live_camera_node = Camera3D.new()
	live_camera_node.far = Constants.CAMERA_FAR_M
	live_camera_node.near = CAMERA_NEAR_M
	live_camera_node.cull_mask = Constants.SECURITY_CAMERA_CULL_MASK
	live_camera_node.current = true
	live_viewport.add_child(live_camera_node)
	add_child(live_viewport)


func _build_layout() -> void:
	var background: ColorRect = ColorRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gradient: Gradient = Gradient.new()
	gradient.set_color(0, BACKGROUND_TOP)
	gradient.set_color(1, BACKGROUND_BOTTOM)
	var gradient_texture: GradientTexture2D = GradientTexture2D.new()
	gradient_texture.gradient = gradient
	gradient_texture.fill_from = Vector2(0.5, 0.0)
	gradient_texture.fill_to = Vector2(0.5, 1.0)
	var background_texture: TextureRect = TextureRect.new()
	background_texture.texture = gradient_texture
	background_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background_texture.stretch_mode = TextureRect.STRETCH_SCALE
	background_texture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.color = BACKGROUND_BOTTOM
	add_child(background)
	add_child(background_texture)
	var column: VBoxContainer = VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override(&"separation", 0)
	add_child(column)
	column.add_child(_build_header())
	_grid_holder = MarginContainer.new()
	_grid_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_grid_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: StringName in [&"margin_left", &"margin_right", &"margin_top", &"margin_bottom"]:
		_grid_holder.add_theme_constant_override(side, PAGE_MARGIN_PX)
	column.add_child(_grid_holder)
	_grid = GridContainer.new()
	_grid.columns = GRID_COLUMNS
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid.add_theme_constant_override(&"h_separation", GRID_SEPARATION_PX)
	_grid.add_theme_constant_override(&"v_separation", GRID_SEPARATION_PX)
	_grid_holder.add_child(_grid)
	for i: int in Constants.CAMERA_WALL_SCREENS:
		var tile: MonitorTile = MonitorTile.new()
		tile.slot_index = i
		tile.pressed.connect(_on_tile_pressed)
		_grid.add_child(tile)
		tiles.append(tile)
	var footer: PanelContainer = PanelContainer.new()
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var footer_style: StyleBoxFlat = StyleBoxFlat.new()
	footer_style.bg_color = HEADER_COLOR
	footer_style.set_content_margin_all(10)
	footer_style.border_color = HEADER_LINE
	footer_style.border_width_top = 2
	footer.add_theme_stylebox_override(&"panel", footer_style)
	column.add_child(footer)
	_legend = _make_label(Constants.UI_FONT_SIZE_SMALL, &"ui", DIM_TEXT)
	_legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_legend.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_legend)


func _build_header() -> Control:
	var header: PanelContainer = PanelContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = HEADER_COLOR
	style.border_color = HEADER_LINE
	style.border_width_bottom = 2
	style.content_margin_left = PAGE_MARGIN_PX
	style.content_margin_right = PAGE_MARGIN_PX
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	header.add_theme_stylebox_override(&"panel", style)
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 28)
	header.add_child(row)
	var title_column: VBoxContainer = VBoxContainer.new()
	title_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_column.add_theme_constant_override(&"separation", 0)
	row.add_child(title_column)
	_header_title = _make_label(Constants.UI_FONT_SIZE_LARGE, &"title", TEXT_COLOR)
	_header_title.text = tr("CAM_WALL_TITLE")
	title_column.add_child(_header_title)
	var subtitle: Label = _make_label(Constants.UI_FONT_SIZE_SMALL, &"ui", DIM_TEXT)
	subtitle.text = tr("CAM_WALL_SUBTITLE")
	title_column.add_child(subtitle)
	var middle: VBoxContainer = VBoxContainer.new()
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(middle)
	_header_page = _make_label(Constants.UI_FONT_SIZE_DEFAULT + 2, &"ui_black", GOLD)
	_header_page.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(_header_page)
	_header_status = _make_label(Constants.UI_FONT_SIZE_SMALL, &"ui", DIM_TEXT)
	_header_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	middle.add_child(_header_status)
	_header_clock = _make_label(Constants.UI_FONT_SIZE_LARGE, &"ui_black", TEXT_COLOR)
	_header_clock.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_header_clock)
	return header


func _build_zoom_view() -> void:
	zoom_view = MonitorZoomView.new()
	zoom_view.visible = false
	_grid_holder.add_child(zoom_view)
	zoom_view.rect_drawn.connect(func(rect: Rect2) -> void: read_plate(rect))


func _on_tile_pressed(slot_index: int) -> void:
	if not is_open:
		return
	if slot_index == selected_slot:
		enlarge()
	else:
		select_slot(slot_index)


func _make_label(font_size: int, font_kind: StringName, color: Color) -> Label:
	var label: Label = Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override(&"font", UIManager.get_font(font_kind))
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	return label
