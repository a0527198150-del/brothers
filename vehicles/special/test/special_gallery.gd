extends Node3D
## Pictures of boats, trains and aircraft for looking at them. User args: --show=<id> --cam=x,y,z --look=x,y,z
## --fov=55 --night --storm --out=<png> --frames=60 --speed=<kmh>. Ids: boat kinds, freight, metro, ... (see _build).

var _show: String = "police_boat"
var _cam: Vector3 = Vector3(9.0, 4.0, 11.0)
var _look: Vector3 = Vector3(0.0, 0.8, 0.0)
var _fov: float = 50.0
var _out: String = ""
var _frames: int = 60
var _speed: float = 0.0
var _args: PackedStringArray = []
var _camera: Camera3D = null
var _subject: Node3D = null
var _count: int = 0


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_args.append(arg)
		if arg.begins_with("--show="):
			_show = arg.get_slice("=", 1)
		elif arg.begins_with("--cam="):
			_cam = _vec(arg.get_slice("=", 1))
		elif arg.begins_with("--look="):
			_look = _vec(arg.get_slice("=", 1))
		elif arg.begins_with("--fov="):
			_fov = arg.get_slice("=", 1).to_float()
		elif arg.begins_with("--out="):
			_out = arg.get_slice("=", 1)
		elif arg.begins_with("--frames="):
			_frames = arg.get_slice("=", 1).to_int()
		elif arg.begins_with("--speed="):
			_speed = arg.get_slice("=", 1).to_float()
	TimeWeather.set_clock_paused(true)
	TimeWeather.set_hour(22.0 if _args.has("--night") else 10.5)
	if _args.has("--storm"):
		SpecialWeather.force_state(SpecialWeather.STORM)
		TimeWeather.set_rain(true, true)
	WaterProbe.snap()
	var rig: WorldEnvironmentRig = WorldEnvironmentRig.new()
	add_child(rig)
	_camera = Camera3D.new()
	_camera.fov = _fov
	_camera.far = 2000.0
	_camera.cull_mask = Constants.PLAYER_CAMERA_CULL_MASK
	add_child(_camera)
	_camera.make_current()
	_subject = SpecialGalleryItems.build(self, _show, _args)
	if _speed != 0.0 and _subject is Boat:
		(_subject as Boat).set_speed_kmh(_speed)
		(_subject as Boat).set_drive_input(clampf(_speed / (_subject as Boat).spec.max_speed_kmh, 0.0, 1.0), 0.0, 0.0)


func _process(_delta: float) -> void:
	_count += 1
	var base: Vector3 = _subject.global_position if _subject != null else Vector3.ZERO
	var yaw: Basis = Basis(Vector3.UP, _subject.global_rotation.y) if _subject != null else Basis.IDENTITY
	_camera.look_at_from_position(base + yaw * _cam, base + yaw * _look)
	if _count == _frames and not _out.is_empty():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_out)
		print("draw calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				" primitives ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		get_tree().quit()


static func _vec(text: String) -> Vector3:
	var p: PackedStringArray = text.split(",")
	return Vector3(p[0].to_float(), p[1].to_float(), p[2].to_float())
