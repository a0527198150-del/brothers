extends Node3D
## All vehicle types in rows on a plain square, or one type close up (look at proportions):
##   godot --path . res://vehicles/test/lineup.tscn -- --out=/tmp/x.png [--types=sedan,taxi] [--night] [--back] [--far]

const SPACING_M: float = 3.0
const ROW_M: float = 13.0

var _out: String = ""
var _frames: int = 0


func _ready() -> void:
	var types: Array[StringName] = VehicleCatalog.IDS.duplicate()
	var night: bool = false
	var back: bool = false
	var far: bool = false
	var side: bool = false
	var hurt: float = 0.0
	var spin: float = 0.0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.get_slice("=", 1)
		elif arg.begins_with("--types="):
			types.clear()
			for id: String in arg.get_slice("=", 1).split(","):
				types.append(StringName(id))
		elif arg == "--night":
			night = true
		elif arg == "--back":
			back = true
		elif arg == "--side":
			side = true
		elif arg == "--far":
			far = true
		elif arg.begins_with("--spin="):
			spin = arg.get_slice("=", 1).to_float()
		elif arg.begins_with("--hurt="):
			hurt = arg.get_slice("=", 1).to_float()
	var rig: WorldEnvironmentRig = WorldEnvironmentRig.new()
	add_child(rig)
	TimeWeather.set_clock_paused(true)
	TimeWeather.set_hour(22.0 if night else 10.5)
	TimeWeather.push_shader_globals(true)
	var ground: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(400, 400)
	ground.mesh = plane
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.32, 0.33, 0.34)
	mat.roughness = 0.9
	ground.material_override = mat
	add_child(ground)
	var per_row: int = mini(types.size(), 10)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5
	var widest: float = 0.0
	for i: int in types.size():
		var model: VehicleModel = VehicleModel.create(types[i])
		add_child(model)
		var spec: VehicleSpec = model.spec
		if not spec.palette.is_empty():
			model.set_paint(spec.palette[rng.randi_range(0, spec.palette.size() - 1)])
		model.set_plate(VehicleDecals.make_plate(rng))
		model.set_fleet_number(12 + i)
		model.set_people_seed(i * 31)
		for seat: int in spec.seats.size():
			model.set_seat(seat, true, VehicleModel.Who.POLICE if spec.is_police() and seat < 2 else 0)
		if spec.has_siren:
			model.set_bar(Vector4(1, 0.2, 0.2, 1))
		model.set_wheels(spin, spin * 0.3)
		if hurt > 0.0:
			model.set_dents(Vector4(hurt, hurt * 0.6, hurt * 0.8, 0.0))
			model.set_grime(0.7)
		model.force_near(not far)
		if far:
			model.near.visible = false
			model.far.visibility_range_begin = 0.0
		var spacing: float = SPACING_M if types.size() > 1 else 0.0
		model.position = Vector3((float(i % per_row) - float(per_row - 1) * 0.5) * spacing, 0.0, -float(i / per_row) * ROW_M)
		model.rotation.y = (0.45 if not back else PI - 0.45) if not side else -PI * 0.5
		widest = maxf(widest, spec.length * 0.7)
		print("%-20s near %5d tris, %d surfaces; far %4d tris" % [types[i], _tris(model.near.mesh), model.near.mesh.get_surface_count(),
				_tris(model.far.mesh)])
	var cam: Camera3D = Camera3D.new()
	add_child(cam)
	cam.fov = 40.0
	var row_w: float = float(per_row - 1) * SPACING_M + widest
	var dist: float = maxf(row_w * 0.7, widest * 1.2)
	var rows: int = ceili(float(types.size()) / float(per_row))
	cam.position = Vector3(0.0, 1.9 if rows == 1 else 13.0, dist)
	cam.look_at(Vector3(0.0, 0.75, -float(rows - 1) * ROW_M * 0.5))
	cam.make_current()


func _tris(mesh: Mesh) -> int:
	var n: int = 0
	for s: int in mesh.get_surface_count():
		n += (mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return n


func _process(_delta: float) -> void:
	_frames += 1
	if _frames == 12 and not _out.is_empty():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_out)
		get_tree().quit()
