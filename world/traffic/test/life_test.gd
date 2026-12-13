extends Node3D
## LIFE test scene: the stage-0 street with the new street life (lane-graph traffic with turns, criminal
## cars, HumanModel pedestrians, boys with their fathers by day), a basketball court with boys and a gang
## lookout boy at the corner, and a parked police car (the "player") at the junction.
## Arguments after "--": --hour=<h> (game hour, default 16), --siren (police car siren on),
## --shot=street|court|lookout|pair --out=<png> --frames=<n> (save a picture and quit), --quit=<frames>.

const STREET_SCENE_PATH: String = "res://world/test/stage0_street.tscn"
const POLICE_CAR_PATH: String = "res://vehicles/police_car.tscn"
const COURT_POSITION: Vector3 = Vector3(186.0, 0.0, 30.0)
const LOOKOUT_POSITION: Vector3 = Vector3(158.0, 0.15, 9.6)
const POLICE_CAR_POSITION: Vector3 = Vector3(-60.0, 0.6, 4.7)
const DEFAULT_HOUR: float = 16.0
const DEFAULT_SHOT_FRAMES: int = 240
const EYE_HEIGHT: float = 1.65

var street: Node3D = null
var life: StreetLife = null
var court: BasketballCourt = null
var lookout: GangLookout = null
var police_car: Node3D = null
var camera: Camera3D = null

var _shot: String = ""
var _out: String = ""
var _frames_left: int = -1
var _quit_left: int = -1
var _crimes_seen: int = 0


func _ready() -> void:
	var hour: float = DEFAULT_HOUR
	var siren: bool = false
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--hour="):
			hour = arg.get_slice("=", 1).to_float()
		elif arg == "--siren":
			siren = true
		elif arg.begins_with("--shot="):
			_shot = arg.get_slice("=", 1)
		elif arg.begins_with("--out="):
			_out = arg.get_slice("=", 1)
		elif arg.begins_with("--frames="):
			_frames_left = arg.get_slice("=", 1).to_int()
		elif arg.begins_with("--quit="):
			_quit_left = arg.get_slice("=", 1).to_int()
	if _shot != "" and _frames_left < 0:
		_frames_left = DEFAULT_SHOT_FRAMES
	TimeWeather.set_hour(hour)
	TimeWeather.set_clock_paused(true)
	street = (load(STREET_SCENE_PATH) as PackedScene).instantiate() as Node3D
	add_child(street)
	_replace_street_life()
	court = BasketballCourt.new()
	court.name = "Court"
	court.position = COURT_POSITION
	add_child(court)
	lookout = GangLookout.new()
	lookout.name = "Lookout"
	lookout.position = LOOKOUT_POSITION
	lookout.rotation.y = PI * 0.5
	lookout.flee_direction = Vector3(0.0, 0.0, -1.0)
	add_child(lookout)
	police_car = (load(POLICE_CAR_PATH) as PackedScene).instantiate() as Node3D
	police_car.name = "PoliceCar"
	police_car.add_to_group(&"police_vehicle")
	add_child(police_car)
	police_car.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), POLICE_CAR_POSITION)
	if siren and police_car.has_method(&"set_siren"):
		police_car.call(&"set_siren", true)
	life.set_player(police_car)
	life.traffic.traffic_crime_witnessed.connect(_on_crime_witnessed)
	_setup_camera()


## Removes the stage-0 street's own legacy traffic and crowd and adds StreetLife on its junction.
func _replace_street_life() -> void:
	var s0: Stage0Street = street as Stage0Street
	if s0.traffic != null:
		s0.traffic.queue_free()
	if s0.crowd != null:
		s0.crowd.queue_free()
	var layout: StreetKit.Layout = s0.layout
	life = StreetLife.new()
	life.name = "StreetLife"
	life.light = s0.traffic_light
	life.half_x = Stage0Street.STREET_HALF_LENGTH + Stage0Street.LANE_EXTRA_M
	life.half_z = Stage0Street.CROSS_HALF_LENGTH
	life.lane_offset = layout.lane_half_offset
	life.half_road = layout.half_road
	life.stop_distance = StreetKit.stop_line_distance(layout)
	life.sidewalk_half_length = Stage0Street.STREET_HALF_LENGTH - 10.0
	add_child(life)


func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.name = "EyeCamera"
	camera.fov = 70.0
	camera.far = 600.0
	add_child(camera)
	match _shot:
		"court":
			_look(Vector3(178.5, EYE_HEIGHT, 40.5), COURT_POSITION + Vector3(0.0, 1.2, -2.5))
		"lookout":
			_look(Vector3(140.0, EYE_HEIGHT, 6.0), LOOKOUT_POSITION + Vector3(0.0, 1.0, 0.0))
		_:
			_look(Vector3(-24.0, EYE_HEIGHT, 7.3), Vector3(6.0, 1.3, -2.0))
	camera.make_current()


func _look(from_pos: Vector3, at: Vector3) -> void:
	camera.global_position = from_pos
	camera.look_at(at, Vector3.UP)


## Puts the camera beside the first boy who walks with a man (shot "pair").
func _frame_pair() -> void:
	for p: PedestrianCrowd.Ped in life.crowd.peds:
		if p.is_boy and p.leader != null:
			var at: Vector3 = p.pos + Vector3(0.0, 1.1, 0.0)
			var side: float = signf(p.pos.z + 0.001)
			_look(at + Vector3(-p.dir_x * 5.5, 0.55, -side * 2.6), at)
			return


func _on_crime_witnessed(_car_id: StringName, _plate: String, _crime: StringName, _pos: Vector3) -> void:
	_crimes_seen += 1


func _process(_delta: float) -> void:
	if _quit_left > 0:
		_quit_left -= 1
		if _quit_left == 0:
			print("life_test: cars %d (criminal %d), people %d (boys %d), court boys %d, crimes seen %d" % [
				life.traffic.get_car_count(), life.traffic.get_criminal_count(), life.crowd.peds.size(),
				life.crowd.get_boy_count(), court.get_boy_count(), _crimes_seen])
			get_tree().quit()
	if _frames_left == 20 and _shot == "pair":
		_frame_pair()
	if _frames_left > 0:
		_frames_left -= 1
		if _frames_left == 0:
			var img: Image = get_viewport().get_texture().get_image()
			var path: String = _out if _out != "" else "user://life_%s.png" % _shot
			img.save_png(path)
			print("life_test: saved %s" % path)
			get_tree().quit()
