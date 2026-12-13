extends Node3D
## Test scene for the missions area: mission 0.1 with stand-in nodes (markers for the station
## rooms and the grocery, Rafi, Meir, Buddy, a dummy thief), the radio HUD, the mission tracker and the
## briefing card. Keys: WASD move, Q radio wheel, T mark the nearest person, Y / N, J log, E interact
## (nearest marker or person), F takedown / cuff the thief, Space = do the current step for me.
## Command line (after --): --demo (plays the mission by itself), --fast (skips dialogue waits),
## --capture-wheel=<png>, --capture-briefing=<png>, --capture-flow=<png>, --quit (quit when done).

const PLAYER_SPEED: float = 7.0
const THIEF_SPEED: float = 5.0
const INTERACT_RANGE: float = 3.0
const TACKLE_RANGE: float = 2.5
const DEMO_ACTION_DELAY_S: float = 0.6
const CAPTURE_FRAMES: int = 45
## Wheel capture: Rafi (outer ring) and "arrest the marked one" (inner ring).
const CAPTURE_RECIPIENT: int = 2
const CAPTURE_COMMAND: int = 4
const NAME_FONT_SIZE: int = 64
const NAME_PIXEL_SIZE: float = 0.014
const GROUND_SIZE: float = 140.0

## location id -> position on the stand-in map.
const LOCATIONS: Dictionary = {
	&"loc_station_staff_room": Vector3(-6.0, 0.0, -4.0),
	&"loc_station_cells": Vector3(-12.0, 0.0, -4.0),
	&"loc_station_garage": Vector3(-12.0, 0.0, 6.0),
	&"loc_grocery": Vector3(26.0, 0.0, -18.0),
}
## person id -> position.
const PEOPLE: Dictionary = {
	&"rafi": Vector3(-4.0, 0.0, 2.0),
	&"meir": Vector3(-1.0, 0.0, 4.0),
	&"buddy": Vector3(-14.0, 0.0, 8.0),
	&"weapons_locker": Vector3(-2.0, 0.0, -6.0),
	&"thief": Vector3(30.0, 0.0, -20.0),
}

var radio_hud: RadioHud = null
var tracker: MissionTracker = null
var briefing: BriefingCard = null
var player: CharacterBody3D = null
var thief: Node3D = null
var camera: Camera3D = null

var _people_nodes: Dictionary = {}
var _demo: bool = false
var _fast: bool = false
var _quit_when_done: bool = false
var _capture_wheel: String = ""
var _capture_briefing: String = ""
var _capture_flow: String = ""
var _action_left_s: float = 0.0
var _thief_running: bool = false
var _thief_tackled: bool = false
var _done: bool = false
var _frames: int = 0


func _ready() -> void:
	_read_args()
	_build_world()
	radio_hud = RadioHud.new()
	add_child(radio_hud)
	tracker = MissionTracker.new()
	add_child(tracker)
	var card_layer: CanvasLayer = CanvasLayer.new()
	card_layer.layer = 30
	add_child(card_layer)
	briefing = BriefingCard.new()
	card_layer.add_child(briefing)
	briefing.start_requested.connect(_on_briefing_start)
	MissionManager.reset()
	RadioSystem.reset()
	for location_id: StringName in LOCATIONS.keys():
		MissionManager.register_location_position(location_id, LOCATIONS[location_id] as Vector3)
	MissionManager.register_player(player)
	MissionManager.step_started.connect(_on_step_started)
	MissionManager.mission_completed.connect(_on_mission_completed)
	MissionManager.mission_failed.connect(_on_mission_failed)
	var thief_arrestable: Node = Node.new()
	thief_arrestable.name = "ArrestableComponent"
	thief_arrestable.add_user_signal(&"arrested")
	thief.add_child(thief_arrestable)
	MissionManager.connect_arrestable(thief_arrestable, &"thief")
	if not _capture_wheel.is_empty():
		_prepare_wheel_capture()
	elif not _capture_briefing.is_empty():
		briefing.show_mission(MissionManager.load_mission(&"m_0_1"))
	else:
		briefing.show_mission(MissionManager.load_mission(&"m_0_1"))
		if _demo:
			_action_left_s = DEMO_ACTION_DELAY_S


func _read_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--demo":
			_demo = true
		elif arg == "--fast":
			_fast = true
		elif arg == "--quit":
			_quit_when_done = true
		elif arg.begins_with("--capture-wheel="):
			_capture_wheel = arg.get_slice("=", 1)
		elif arg.begins_with("--capture-briefing="):
			_capture_briefing = arg.get_slice("=", 1)
		elif arg.begins_with("--capture-flow="):
			_capture_flow = arg.get_slice("=", 1)
			_demo = true


# --- World of stand-ins --------------------------------------------------------------------------------------

func _build_world() -> void:
	var environment: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.33, 0.42, 0.52)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.68)
	env.ambient_light_energy = 0.6
	environment.environment = env
	add_child(environment)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, -30.0, 0.0)
	sun.light_energy = 1.1
	add_child(sun)
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(GROUND_SIZE, GROUND_SIZE)
	ground.mesh = plane
	ground.material_override = _material(Color(0.3, 0.31, 0.33))
	add_child(ground)
	_add_box(Vector3(-9.0, 2.0, 0.0), Vector3(14.0, 4.0, 16.0), Color(0.55, 0.36, 0.28), 0.25)
	_add_box(Vector3(28.0, 1.6, -22.0), Vector3(8.0, 3.2, 5.0), Color(0.36, 0.55, 0.38), 1.0)
	_add_box(Vector3(12.0, 0.6, -8.0), Vector3(1.0, 1.2, 14.0), Color(0.6, 0.62, 0.66), 1.0)
	for location_id: StringName in LOCATIONS.keys():
		_add_marker(LOCATIONS[location_id] as Vector3, Color(0.36, 0.6, 0.98), String(location_id))
	for person_id: StringName in PEOPLE.keys():
		var color: Color = Color(0.95, 0.78, 0.35)
		if person_id == &"thief":
			color = Color(0.9, 0.35, 0.3)
		elif person_id == &"weapons_locker":
			color = Color(0.5, 0.5, 0.55)
		_people_nodes[person_id] = _add_person(PEOPLE[person_id] as Vector3, color, RadioSystem.get_speaker_name(person_id) if person_id != &"weapons_locker" else "")
	thief = _people_nodes[&"thief"] as Node3D
	player = CharacterBody3D.new()
	player.name = "Player"
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	shape.position.y = 1.0
	player.add_child(shape)
	var body: MeshInstance3D = MeshInstance3D.new()
	body.mesh = CapsuleMesh.new()
	body.position.y = 1.0
	body.material_override = _material(Color(0.3, 0.5, 0.95))
	player.add_child(body)
	player.position = Vector3(0.0, 0.0, 10.0)
	add_child(player)
	camera = Camera3D.new()
	camera.position = Vector3(0.0, 26.0, 30.0)
	camera.rotation_degrees = Vector3(-48.0, 0.0, 0.0)
	camera.fov = 60.0
	add_child(camera)


func _material(color: Color) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material


func _add_box(center: Vector3, box_size: Vector3, color: Color, alpha: float) -> void:
	var mesh: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = box_size
	mesh.mesh = box
	var material: StandardMaterial3D = _material(color)
	if alpha < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color.a = alpha
	mesh.material_override = material
	mesh.position = center
	add_child(mesh)


func _add_marker(at: Vector3, color: Color, _text: String) -> void:
	var mesh: MeshInstance3D = MeshInstance3D.new()
	var cylinder: CylinderMesh = CylinderMesh.new()
	cylinder.top_radius = 1.2
	cylinder.bottom_radius = 1.2
	cylinder.height = 0.08
	mesh.mesh = cylinder
	var material: StandardMaterial3D = _material(color)
	material.emission_enabled = true
	material.emission = color * 0.6
	mesh.material_override = material
	mesh.position = at + Vector3(0.0, 0.05, 0.0)
	add_child(mesh)


func _add_person(at: Vector3, color: Color, label_text: String) -> Node3D:
	var root: Node3D = Node3D.new()
	root.position = at
	var body: MeshInstance3D = MeshInstance3D.new()
	body.mesh = CapsuleMesh.new()
	body.position.y = 1.0
	body.material_override = _material(color)
	root.add_child(body)
	if not label_text.is_empty():
		var label: Label3D = Label3D.new()
		label.text = label_text
		label.font = UIManager.get_font(&"ui_bold")
		label.font_size = NAME_FONT_SIZE
		label.pixel_size = NAME_PIXEL_SIZE
		label.outline_size = 12
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position.y = 2.6
		root.add_child(label)
	add_child(root)
	return root


# --- Play ------------------------------------------------------------------------------------------------------

func _on_briefing_start(mission_id: StringName) -> void:
	MissionManager.start_mission(mission_id, true)


func _on_step_started(_mission_id: StringName, index: int, _hint: String) -> void:
	var step: MissionStep = MissionManager.get_current_step()
	print("STEP %d %s" % [index, step.step_type])
	_action_left_s = DEMO_ACTION_DELAY_S
	if step.step_type == &"chase_foot":
		_thief_running = true


func _on_mission_completed(mission_id: StringName) -> void:
	print("MISSION_COMPLETED %s %s" % [mission_id, MissionManager.last_result])
	_done = true


func _on_mission_failed(mission_id: StringName, reason_key: String) -> void:
	print("MISSION_FAILED %s %s" % [mission_id, reason_key])
	_done = true


func _physics_process(delta: float) -> void:
	_frames += 1
	var input: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	if input.length() > 0.0:
		player.velocity = Vector3(input.x, 0.0, input.y) * PLAYER_SPEED
		player.move_and_slide()
	if _thief_running and not _thief_tackled:
		var away: Vector3 = (thief.position - player.position)
		away.y = 0.0
		thief.position += away.normalized() * THIEF_SPEED * delta * 0.6
	if _demo:
		_demo_tick(delta)
	if _fast and RadioSystem.is_busy():
		RadioSystem.skip_all()
	_check_captures()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact") and not briefing.visible:
		var nearest: StringName = _nearest_person(INTERACT_RANGE)
		if nearest != &"":
			MissionManager.report_event(&"interacted", nearest)
	elif event.is_action_pressed(&"takedown_cuff"):
		if player.position.distance_to(thief.position) <= TACKLE_RANGE:
			if not _thief_tackled:
				_thief_tackled = true
				MissionManager.report_event(&"tackled", &"thief")
			else:
				thief.get_node("ArrestableComponent").emit_signal(&"arrested")
	elif event.is_action_pressed(&"mark"):
		var nearest_any: StringName = _nearest_person(1000.0)
		if nearest_any != &"":
			RadioSystem.place_mark((_people_nodes[nearest_any] as Node3D).position, nearest_any, &"person")
	elif event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).physical_keycode == KEY_SPACE:
		_do_step_now()


func _nearest_person(max_range: float) -> StringName:
	var best: StringName = &""
	var best_distance: float = max_range
	for person_id: StringName in _people_nodes.keys():
		var distance: float = player.position.distance_to((_people_nodes[person_id] as Node3D).position)
		if distance <= best_distance:
			best_distance = distance
			best = person_id
	return best


func _demo_tick(delta: float) -> void:
	if not MissionManager.has_active_mission():
		if briefing.visible:
			_action_left_s -= delta
			if _action_left_s <= 0.0:
				briefing.call(&"_on_start")
		return
	var step: MissionStep = MissionManager.get_current_step()
	if step == null:
		return
	match step.step_type:
		&"go_to":
			_walk_to(MissionManager.get_location_position(step.location_id), delta)
		&"chase_foot":
			_walk_to(thief.position, delta * 1.6)
			if player.position.distance_to(thief.position) <= TACKLE_RANGE and not _thief_tackled:
				_thief_tackled = true
				MissionManager.report_event(&"tackled", &"thief")
		_:
			_action_left_s -= delta
			if _action_left_s <= 0.0:
				_action_left_s = DEMO_ACTION_DELAY_S * 3.0
				_do_step_now()


func _walk_to(target: Vector3, delta: float) -> void:
	var offset: Vector3 = target - player.position
	offset.y = 0.0
	if offset.length() < 0.5:
		return
	player.position += offset.normalized() * minf(PLAYER_SPEED * delta, offset.length())


## Does what the current step waits for (Space, and the demo).
func _do_step_now() -> void:
	var step: MissionStep = MissionManager.get_current_step()
	if step == null:
		return
	match step.step_type:
		&"go_to", &"escort":
			player.position = MissionManager.get_location_position(step.location_id)
			MissionManager.report_event(&"reached", step.location_id)
		&"talk":
			if step.target_id != &"":
				MissionManager.report_event(&"interacted", step.target_id)
		&"interact":
			MissionManager.report_event(&"interacted", step.target_id)
		&"chase_foot":
			_thief_tackled = true
			MissionManager.report_event(&"tackled", &"thief")
		&"arrest":
			thief.get_node("ArrestableComponent").emit_signal(&"arrested")
		&"choice":
			RadioSystem.answer_request(true)
		_:
			MissionManager.complete_current_step()


func _prepare_wheel_capture() -> void:
	RadioSystem.say(&"dispatch", "DLG_M01_CALL_1", RadioSystem.PRIORITY_URGENT)
	RadioSystem.tick(0.0)
	RadioSystem.skip_current()
	RadioSystem.say(&"meir", "DLG_M01_CALL_2")
	RadioSystem.tick(RadioSystem.settings.line_gap_s + 0.01)
	RadioSystem.tick(0.0)
	RadioSystem.place_mark(thief.position, &"thief", &"person")
	radio_hud.open_wheel()
	radio_hud.wheel.select_recipient(CAPTURE_RECIPIENT)
	radio_hud.wheel.select_command(CAPTURE_COMMAND)


func _check_captures() -> void:
	if not _capture_wheel.is_empty() and _frames == CAPTURE_FRAMES:
		_save_capture(_capture_wheel)
	elif not _capture_briefing.is_empty() and _frames == CAPTURE_FRAMES:
		_save_capture(_capture_briefing)
	elif not _capture_flow.is_empty() and _done and _frames > CAPTURE_FRAMES:
		_save_capture(_capture_flow)
	elif _quit_when_done and _done:
		get_tree().quit(0 if MissionManager.is_completed(&"m_0_1") else 1)


func _save_capture(path: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var error: Error = image.save_png(path)
	print("CAPTURE %s %d" % [path, error])
	Engine.time_scale = 1.0
	get_tree().quit(0)
