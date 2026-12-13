class_name SliceMain
extends Node3D
## First playable slice of stage 1: the stage-0 street (Street 4 with Shaul's grocery), the officer on foot
## by the grocery, the police car parked across the street (E to get in / E to get out), partner Rafi, the
## radio HUD, briefing card, mission tracker, prompts and the status HUD, the running game clock, and
## mission 0.1 from briefing to result (Mission01Director). Esc frees the mouse, a second Esc goes back
## to the main menu.
## Command line after `--`: --demo (plays 0.1 by itself), --fast (skips radio lines, 3x time),
## --quit (quit when the demo ends: exit 0 = completed), --shot=<briefing|onfoot|chase|driving> with
## --out=<png> (stages a picture, saves it and quits).

signal car_entered
signal car_exited

const STREET_SCENE_PATH: String = "res://world/test/stage0_street.tscn"
const PLAYER_SCENE_PATH: String = "res://actors/player/player.tscn"
const POLICE_CAR_SCENE_PATH: String = "res://vehicles/police_car.tscn"
const MAIN_MENU_SCENE_PATH: String = "res://ui/menus/main_menu.tscn"
const PAUSE_MENU_SCENE: String = "res://ui/menus/pause_menu.tscn"
const CAR_ID: StringName = &"police_car"
const FAST_TIME_SCALE: float = 3.0
const SHOT_SETTLE_FRAMES: int = 40
const SHOT_WAIT_FRAMES_MAX: int = 3000
const BRIEFING_LAYER: int = 30
const START_VIEW_YAW: float = 0.05
const START_VIEW_PITCH: float = -0.02

@export var settings: SliceSettings
## Show the briefing of 0.1 at start (off for tests that drive the mission themselves).
@export var show_briefing: bool = true
## Start the scripted demo of 0.1 at once (tests).
@export var auto_demo: bool = false
## Skip radio lines and run the clock faster (tests, demo).
@export var fast: bool = false
## Let SaveSystem autosave (off in tests, so they write no save files).
@export var enable_autosave: bool = true
## Capture the mouse for mouse look (off in tests and headless).
@export var capture_mouse: bool = true

var street: Stage0Street
var player: PlayerController
var car: PoliceCar
var car_door: Interactable
var director: Mission01Director
## The enterable station on the north-west corner of Street 4 and Liberty Avenue (station agent).
var station: StationBuilding
var monitor_seat: StationMonitorSeat
## The pause menu of the menus agent (Esc when the mouse is free / in the car); it pauses the tree.
var pause_menu: PauseMenu
var prompts: PromptsHud
var radio_hud: RadioHud
var tracker: MissionTracker
var briefing: BriefingCard
var hud: SliceHud
var driving: bool = false

var _cooldown_s: float = 0.0
var _quit_when_done: bool = false
var _shot: String = ""
var _shot_out: String = ""
var _shot_frames: int = 0
var _shot_staged: bool = false


func _ready() -> void:
	if settings == null:
		settings = SliceSettings.new()
	_read_args()
	if DisplayServer.get_name() == "headless":
		capture_mouse = false
	# New-game resets are done by the new-game screen; "continue" keeps the loaded progress.
	if MissionManager.has_active_mission():
		MissionManager.abandon_mission()
	RadioSystem.reset()
	TimeWeather.set_clock_paused(false)
	_build_world()
	_build_ui()
	_build_pause_menu()
	director = Mission01Director.new()
	director.name = "Mission01"
	director.station = station
	add_child(director)
	director.setup(street, player, settings)
	monitor_seat = StationMonitorSeat.new()
	monitor_seat.name = "MonitorSeat"
	monitor_seat.recapture_mouse = capture_mouse
	add_child(monitor_seat)
	monitor_seat.setup(station, player, self)
	monitor_seat.sat_down.connect(_on_monitor_sat_down)
	monitor_seat.stood_up.connect(_on_monitor_stood_up)
	player.global_transform = director.player_start
	player.set_facing_yaw(director.player_start.basis.get_euler().y)
	director.demo_finished.connect(_on_demo_finished)
	director.briefing_wanted.connect(_on_briefing_wanted)
	# First look: Rafi in the lobby, the counter and the dispatch desk behind him.
	player.set_view(START_VIEW_YAW, START_VIEW_PITCH)
	MissionManager.register_player(player)
	SaveSystem.autosave_enabled = enable_autosave and not auto_demo and _shot.is_empty()
	if fast:
		Engine.time_scale = FAST_TIME_SCALE
	if auto_demo:
		director.run_demo()
	elif show_briefing and _shot.is_empty() \
			and not MissionManager.is_completed(Mission01Director.MISSION_ID):
		open_briefing()
	_set_mouse_captured(not briefing.visible)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	SaveSystem.autosave_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _read_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--demo":
			auto_demo = true
		elif arg == "--fast":
			fast = true
		elif arg == "--quit":
			_quit_when_done = true
		elif arg.begins_with("--shot="):
			_shot = arg.get_slice("=", 1)
		elif arg.begins_with("--out="):
			_shot_out = arg.get_slice("=", 1)


func _build_world() -> void:
	street = (load(STREET_SCENE_PATH) as PackedScene).instantiate() as Stage0Street
	street.name = "Street"
	street.debug_camera_enabled = false
	add_child(street)
	_build_station()
	player = (load(PLAYER_SCENE_PATH) as PackedScene).instantiate() as PlayerController
	player.name = "Player"
	player.look = HumanLook.cadet()
	player.capture_mouse = capture_mouse
	add_child(player)
	car = (load(POLICE_CAR_SCENE_PATH) as PackedScene).instantiate() as PoliceCar
	car.name = "PoliceCar"
	add_child(car)
	car.global_transform = street.get_spawn_transform()
	car.set_controlled(false)
	car_door = Interactable.new()
	car_door.name = "Door"
	car_door.kind = Interactable.KIND_ENTER_VEHICLE
	car_door.prompt_key = "SLICE_PROMPT_ENTER_CAR"
	car_door.range_m = settings.car_interact_range_m
	car_door.target = car
	car_door.position = Vector3(0.0, 1.0, 0.0)
	car.add_child(car_door)
	player.vehicle_enter_requested.connect(_on_vehicle_enter_requested)
	car.exit_requested.connect(_on_car_exit_requested)


## The real station replaces the corner building(s) of the north-west block (front on Street 4, corner side on
## Liberty Avenue): the plot is cleared (buildings, their occluders and collision boxes), then StationBuilding.
func _build_station() -> void:
	station = StationBuilding.new()
	station.name = "Station"
	var front: float = street.layout.half_road + street.layout.sidewalk_width
	station.position = Vector3(-(front + StationBuilding.WIDTH * 0.5), 0.0, front)
	station.rotation.y = PI
	add_child(station)
	clear_plot(street, station.get_footprint_world())


## Removes the street's buildings (meshes, occluders, collision boxes) that stand on [param plot] (x / z).
static func clear_plot(street_node: Stage0Street, plot: Rect2) -> int:
	var holder: Node = street_node.get_node_or_null(^"Buildings")
	if holder == null:
		return 0
	var removed_x: Array[Vector2] = []
	for child: Node in holder.get_children():
		var occ: OccluderInstance3D = child as OccluderInstance3D
		if occ == null or not (occ.occluder is BoxOccluder3D):
			continue
		var size: Vector3 = (occ.occluder as BoxOccluder3D).size / Vector3(0.94, 0.96, 0.9)
		var r: Rect2 = Rect2(Vector2(occ.position.x - size.x * 0.5, occ.position.z - size.z * 0.5), Vector2(size.x, size.z))
		if r.intersects(plot):
			removed_x.append(Vector2(r.position.x, r.end.x))
			occ.queue_free()
			holder.remove_child(occ)
	var count: int = 0
	for child: Node in holder.get_children():
		var b: Node3D = child as Node3D
		if b == null or not b.name.begins_with("Building"):
			continue
		for range_x: Vector2 in removed_x:
			if b.position.x > range_x.x and b.position.x < range_x.y and signf(b.position.z) == signf(plot.get_center().y):
				holder.remove_child(b)
				b.queue_free()
				count += 1
				break
	for child: Node in street_node.collision.get_children():
		var cs: CollisionShape3D = child as CollisionShape3D
		if cs == null or not (cs.shape is BoxShape3D):
			continue
		var p: Vector2 = Vector2(cs.position.x, cs.position.z)
		if plot.grow(0.5).has_point(p) or _inside_any(p, removed_x, plot):
			street_node.collision.remove_child(cs)
			cs.queue_free()
	return count


static func _inside_any(p: Vector2, ranges: Array[Vector2], plot: Rect2) -> bool:
	for r: Vector2 in ranges:
		if p.x > r.x and p.x < r.y and p.y > plot.position.y and p.y < plot.end.y + 10.0:
			return true
	return false


func _on_monitor_sat_down() -> void:
	radio_hud.set_process_unhandled_input(false)


func _on_monitor_stood_up() -> void:
	radio_hud.set_process_unhandled_input(true)


func _build_pause_menu() -> void:
	pause_menu = (load(PAUSE_MENU_SCENE) as PackedScene).instantiate() as PauseMenu
	pause_menu.handle_pause_action = false
	add_child(pause_menu)
	pause_menu.quit_to_menu_requested.connect(leave_to_menu)


func _build_ui() -> void:
	hud = SliceHud.new()
	add_child(hud)
	var prompt_layer: CanvasLayer = CanvasLayer.new()
	prompt_layer.name = "Prompts"
	prompt_layer.layer = 21
	add_child(prompt_layer)
	prompts = (load("res://ui/hud/prompts_hud.tscn") as PackedScene).instantiate() as PromptsHud
	prompt_layer.add_child(prompts)
	prompts.attach_player(player)
	radio_hud = RadioHud.new()
	add_child(radio_hud)
	tracker = MissionTracker.new()
	add_child(tracker)
	var card_layer: CanvasLayer = CanvasLayer.new()
	card_layer.name = "BriefingLayer"
	card_layer.layer = BRIEFING_LAYER
	add_child(card_layer)
	briefing = BriefingCard.new()
	card_layer.add_child(briefing)
	briefing.visible = false
	briefing.start_requested.connect(_on_briefing_start)
	briefing.closed.connect(_on_briefing_closed)


## Shows the briefing card of mission 0.1 (the officer waits while it is open).
func open_briefing() -> void:
	briefing.show_mission(MissionManager.load_mission(Mission01Director.MISSION_ID))
	player.input_enabled = false
	_set_mouse_captured(false)


func _on_briefing_wanted(_mission_id: StringName) -> void:
	if not briefing.visible and not driving:
		open_briefing()


func _on_briefing_start(mission_id: StringName) -> void:
	MissionManager.start_mission(mission_id, true)
	_after_briefing()


func _on_briefing_closed(_mission_id: StringName) -> void:
	_after_briefing()


func _after_briefing() -> void:
	if not driving and not director.is_demo_running():
		player.input_enabled = true
	_set_mouse_captured(true)


func _set_mouse_captured(captured: bool) -> void:
	if not capture_mouse:
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured else Input.MOUSE_MODE_VISIBLE


# --- Car: enter / exit ---------------------------------------------------------------------------------------

## The officer gets into the police car: he is hidden, the car takes the input and its camera.
func enter_car() -> bool:
	if driving or _cooldown_s > 0.0:
		return false
	driving = true
	_cooldown_s = settings.enter_exit_cooldown_s
	player.release_takedown()
	player.release_interact()
	player.input_enabled = false
	player.visible = false
	player.process_mode = Node.PROCESS_MODE_DISABLED
	player.collision_layer = 0
	car_door.enabled = false
	car.play_door_sound(true)
	car.set_controlled(true)
	MissionManager.register_player(car)
	MissionManager.report_event(&"vehicle_entered", CAR_ID)
	prompts.show_prompt(&"exit_vehicle", "SLICE_PROMPT_EXIT_CAR")
	car_entered.emit()
	return true


## The officer steps out on the driver's side and gets his own camera back.
func exit_car() -> bool:
	if not driving or _cooldown_s > 0.0:
		return false
	driving = false
	_cooldown_s = settings.enter_exit_cooldown_s
	car.set_controlled(false)
	car.play_door_sound(false)
	var out: Vector3 = car.global_transform * settings.car_exit_offset
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.collision_layer = Constants.PHYSICS_LAYER_CHARACTERS
	player.global_position = out
	player.velocity = Vector3.ZERO
	var car_forward: Vector3 = car.global_basis.z
	player.set_facing_yaw(atan2(-car_forward.x, -car_forward.z))
	player.visible = true
	player.input_enabled = not director.is_demo_running() and not briefing.visible
	player.camera.current = true
	car_door.enabled = true
	MissionManager.register_player(player)
	prompts.show_prompt(&"", "")
	car_exited.emit()
	return true


func _on_vehicle_enter_requested(vehicle: Node) -> void:
	if vehicle == car:
		enter_car()


func _on_car_exit_requested() -> void:
	exit_car()


# --- Frame -------------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if _cooldown_s > 0.0:
		_cooldown_s -= delta
	if fast and RadioSystem.is_busy():
		RadioSystem.skip_all()
	if not _shot.is_empty():
		_shot_tick()


## Esc / Menu: the first press frees a captured mouse (PlayerController does that), the next one opens the
## pause menu (resume / save / load / settings / back to the main menu). While driving, or with a free mouse,
## one press opens it at once. Not while sitting at the monitor wall (Esc stands up there).
func _input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"pause") or briefing.visible or radio_hud.wheel.is_open:
		return
	# Esc while sitting at the monitor wall is the wall's "stand up" (wall_stand), not the pause / menu.
	if monitor_seat != null and monitor_seat.blocks_pause():
		return
	# The open pause menu closes itself on Esc.
	if pause_menu != null and pause_menu.is_open():
		return
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not driving:
		return
	get_viewport().set_input_as_handled()
	if pause_menu != null:
		pause_menu.open()
	else:
		leave_to_menu()


## Back to the main menu. A running mission is left (it stays available, partC) and the radio goes quiet,
## so no mission step or radio line keeps running behind the menu.
func leave_to_menu() -> void:
	if MissionManager.has_active_mission():
		MissionManager.abandon_mission()
	RadioSystem.reset()
	get_tree().change_scene_to_file.call_deferred(MAIN_MENU_SCENE_PATH)


func _on_demo_finished(completed: bool) -> void:
	print("SLICE_DEMO %s %s" % ["COMPLETED" if completed else "FAILED", MissionManager.last_result])
	if _quit_when_done:
		Engine.time_scale = 1.0
		get_tree().quit(0 if completed else 1)


# --- Screenshots -------------------------------------------------------------------------------------------

func _shot_tick() -> void:
	_shot_frames += 1
	if not _shot_staged:
		_shot_staged = _stage_shot()
		_shot_frames = 0
		return
	if _shot_frames == SHOT_SETTLE_FRAMES:
		_save_shot()
	elif _shot_frames > SHOT_WAIT_FRAMES_MAX:
		get_tree().quit(1)


## Puts the scene in the state of a screenshot. Returns true when it is ready to settle and capture.
func _stage_shot() -> bool:
	match _shot:
		"briefing":
			open_briefing()
			return true
		"onfoot":
			player.input_enabled = false
			# Look at the grocery front from the street side, the officer in the picture.
			if GameState.player_name.is_empty():
				var new_game: GDScript = load("res://ui/menus/new_game.gd") as GDScript
				GameState.player_name = str(new_game.call(&"default_first_name"))
				GameState.player_family_name = str(new_game.call(&"default_family_name"))
				hud.refresh()
			player.set_view(0.05, 0.16)
			return true
		"chase":
			if not director.is_demo_running():
				fast = true
				director.run_demo()
				return false
			var step: MissionStep = MissionManager.get_current_step()
			if step == null or step.step_type != &"arrest":
				return false
			if player.mode != PlayerController.Mode.CUFFING:
				return false
			var cuff_ratio: float = director.thief.arrestable.get_cuff_ratio()
			if cuff_ratio < 0.5:
				return false
			director.set_physics_process(false)
			Engine.time_scale = 1.0
			fast = false
			var to_thief: Vector3 = director.thief.global_position - player.global_position
			player.set_view(atan2(-to_thief.x, -to_thief.z) + 0.9, -0.28)
			player.hold_progressed.emit(cuff_ratio)
			return true
		"station_lobby", "station_monitors", "station_exterior":
			return _stage_station_shot()
		"driving":
			if not driving:
				_cooldown_s = 0.0
				enter_car()
				return false
			car.set_drive_input(0.55, 0.0, 0.0, false)
			return car.get_speed_kmh() > 25.0
	return true


## Station screenshots: a fixed eye-level camera (lobby, monitor corner, street front), the officer's input off,
## and the graphics-level label in the corner.
func _stage_station_shot() -> bool:
	player.input_enabled = false
	var view: Dictionary = station.get_lobby_view()
	if _shot == "station_monitors":
		# Staged as after mission 0.4 (the corner is handed out at its end); the officer stands by the chair.
		if not MissionManager.completed_missions.has(&"m_0_4"):
			MissionManager.completed_missions.append(&"m_0_4")
		CameraSystem.claim_monitor_corner()
		monitor_seat.refresh_unlocked()
		player.global_position = station.to_global(StationBuilding.MONITOR_CHAIR_POS + Vector3(0.75, 0.05, 1.05))
		player.set_facing_yaw(station.global_rotation.y - PI * 0.5)
		view = station.get_monitor_view()
	elif _shot == "station_exterior":
		view = station.get_exterior_view()
	var cam: Camera3D = Camera3D.new()
	cam.name = "ShotCamera"
	cam.fov = 62.0
	cam.far = 600.0
	add_child(cam)
	var from: Vector3 = view["from"]
	var to: Vector3 = view["to"]
	cam.look_at_from_position(from, to, Vector3.UP)
	cam.current = true
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	var label: Label = Label.new()
	label.text = tr("STATION_SHOT_LABEL")
	label.add_theme_font_size_override(&"font_size", 22)
	label.add_theme_color_override(&"font_color", Color(1.0, 1.0, 1.0, 0.9))
	label.add_theme_color_override(&"font_shadow_color", Color(0.0, 0.0, 0.0, 0.8))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	layer.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.offset_right = -24.0
	label.offset_left = 24.0
	label.offset_bottom = -14.0
	return true


func _save_shot() -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var error: Error = image.save_png(_shot_out)
	print("SLICE_SHOT %s %d" % [_shot_out, error])
	Engine.time_scale = 1.0
	get_tree().quit(0)
