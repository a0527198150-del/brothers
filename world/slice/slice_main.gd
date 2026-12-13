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
	director = Mission01Director.new()
	director.name = "Mission01"
	add_child(director)
	director.setup(street, player, settings)
	player.global_transform = director.player_start
	player.set_facing_yaw(director.player_start.basis.get_euler().y)
	director.demo_finished.connect(_on_demo_finished)
	director.briefing_wanted.connect(_on_briefing_wanted)
	# First look: the grocery front from the sidewalk.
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


## Esc / Menu: the first press frees a captured mouse (PlayerController does that), the next one goes back
## to the main menu. While driving, or with a free mouse, one press goes back at once.
func _input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"pause") or briefing.visible or radio_hud.wheel.is_open:
		return
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not driving:
		return
	get_viewport().set_input_as_handled()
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
		"driving":
			if not driving:
				_cooldown_s = 0.0
				enter_car()
				return false
			car.set_drive_input(0.55, 0.0, 0.0, false)
			return car.get_speed_kmh() > 25.0
	return true


func _save_shot() -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var error: Error = image.save_png(_shot_out)
	print("SLICE_SHOT %s %d" % [_shot_out, error])
	Engine.time_scale = 1.0
	get_tree().quit(0)
