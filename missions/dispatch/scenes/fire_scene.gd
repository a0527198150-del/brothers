extends CallScene
## Call 14: a fire in a shop front. Close the street with cones, get the two men out, open the hydrant for the firemen,
## and keep people back until the engine has put it out. Nobody is hurt.

## Tongues of fire along the shop front, [x, depth, width, height].
const FLAMES: Array[Array] = [[-3.1, -1.0, 1.7, 1.3], [-2.5, -1.15, 2.2, 2.2], [-1.9, -0.8, 1.8, 1.5], [-1.2, -1.1, 2.4, 2.7], [-0.6, -0.75, 1.7, 1.3],
		[0.1, -1.1, 2.6, 3.1], [0.7, -0.8, 1.9, 1.6], [1.3, -1.15, 2.3, 2.5], [2.0, -0.8, 1.8, 1.4], [2.6, -1.1, 2.0, 2.0], [3.2, -0.95, 1.5, 1.1]]

var flames: Array[MeshInstance3D] = []
var sparks: CPUParticles3D = null
var smoke: CPUParticles3D = null
var glow: OmniLight3D = null
var people: Array[SceneActor] = []
var cones: Interactable = null
var hydrant: Interactable = null
var out_count: int = 0
var closed: bool = false
var water: bool = false
var engine: ServiceVehicles.Job = null
var engine_here: bool = false
var strength: float = 1.0
var sound: AudioStreamPlayer3D = null


func build() -> void:
	trust_event = &"harm_prevented"
	for row: Array in FLAMES:
		var flame: MeshInstance3D = SceneProps.make_flame(Vector2(float(row[2]), float(row[3])))
		flame.position = at(float(row[0]), float(row[1])) + Vector3.UP * 0.12
		add_child(flame)
		flames.append(flame)
	sparks = _particles(at(0.0, -0.9) + Vector3.UP * 1.2, false)
	smoke = _particles(at(0.0, -0.9) + Vector3.UP * 2.6, true)
	glow = OmniLight3D.new()
	glow.light_color = Color(1.0, 0.5, 0.15)
	glow.omni_range = 14.0
	glow.position = at(0.0, 0.6) + Vector3.UP * 1.8
	add_child(glow)
	for i: int in 2:
		var man: SceneActor = add_man(at(-3.6 + 7.2 * float(i), 0.5), dispatch_call.yaw)
		man.set_rest_pose(HumanModel.Pose.SHOUT)
		people.append(man)
	add_prop(at(8.5, 2.6), dispatch_call.yaw, {&"red": Color(0.62, 0.07, 0.04), &"metal": Color(0.55, 0.55, 0.57)}, func(kit: VehicleMeshKit) -> void:
		kit.add_cylinder(&"red", 0.13, 0.62, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.31, 0.0)), 14)
		kit.add_cylinder(&"red", 0.17, 0.07, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.6, 0.0)), 14)
		kit.add_cylinder(&"metal", 0.05, 0.42, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.0, 0.42, 0.0)), 10))


func _particles(where: Vector3, is_smoke: bool) -> CPUParticles3D:
	var p: CPUParticles3D = CPUParticles3D.new()
	p.amount = 44 if is_smoke else 16
	p.lifetime = 4.2 if is_smoke else 1.6
	p.direction = Vector3.UP
	p.spread = 14.0
	p.preprocess = p.lifetime
	p.gravity = Vector3(0.25, 1.2 if is_smoke else 2.4, 0.0)
	p.initial_velocity_min = 0.7
	p.initial_velocity_max = 1.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(2.4, 0.1, 0.3) if is_smoke else Vector3(2.6, 0.3, 0.2)
	p.scale_amount_min = 1.6 if is_smoke else 0.04
	p.scale_amount_max = 3.4 if is_smoke else 0.09
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.9, 0.9)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _soft_dot()
	if not is_smoke:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	quad.material = mat
	p.mesh = quad
	var ramp: Gradient = Gradient.new()
	if is_smoke:
		ramp.colors = PackedColorArray([Color(0.12, 0.11, 0.1, 0.0), Color(0.11, 0.105, 0.1, 0.85), Color(0.3, 0.3, 0.3, 0.0)])
	else:
		ramp.colors = PackedColorArray([Color(1.0, 0.75, 0.25, 0.0), Color(1.0, 0.45, 0.08, 0.8), Color(0.6, 0.08, 0.02, 0.0)])
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	p.color_ramp = ramp
	p.position = where
	add_child(p)
	return p


static func _soft_dot() -> GradientTexture2D:
	var texture: GradientTexture2D = GradientTexture2D.new()
	texture.width = 64
	texture.height = 64
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	var g: Gradient = Gradient.new()
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	texture.gradient = g
	return texture


func arrive() -> void:
	speak("CALL_S_FIRE_MAN")
	hint("CALL_H_FIRE_PEOPLE")
	for i: int in people.size():
		add_talk(people[i], "CALL_P_GET_OUT", _get_out.bind(i))
	cones = add_point(at(-7.0, 5.0), "CALL_P_CLOSE_STREET", 2.0, _close)
	hydrant = add_point(at(8.5, 2.6), "CALL_P_HYDRANT", 4.0, func() -> void:
		water = true
		_check())
	engine = call_service(ServiceVehicles.FIRE_ENGINE, at(0.0, 3.0), 6.0, func() -> void: strength = minf(strength, 0.0), func() -> void:
		engine_here = true
		_check())
	if engine != null:
		engine.stay = true
		engine.face = at(0.0, -1.0)
		if not for_unit:
			RadioSystem.say(RadioSystem.DISPATCH_UNIT, "CALL_S_ENGINE_COMES")


func _get_out(index: int) -> void:
	out_count += 1
	people[index].set_rest_pose(HumanModel.Pose.LOCOMOTION)
	people[index].walk_to(at(-15.0 + 30.0 * float(index), 3.0), 4.2)
	_check()


func _close() -> void:
	closed = true
	var points: PackedVector3Array = PackedVector3Array()
	for i: int in 5:
		points.append(at(-8.0, 4.0 + 1.6 * float(i)))
		points.append(at(9.5, 4.0 + 1.6 * float(i)))
	add_child(RoadProps.make_cones(points))
	_check()


func _check() -> void:
	if done:
		return
	if out_count < 2:
		hint("CALL_H_FIRE_PEOPLE")
	elif not closed or not water:
		hint("CALL_H_FIRE_WATER")
	else:
		hint("CALL_H_FIRE_WAIT")


func tick(delta: float) -> void:
	if engine == null and services() == null:
		engine_here = true
	if engine_here and ((water and closed) or for_unit):
		strength = maxf(strength - delta / 9.0, 0.0)
	var level: float = clampf(strength, 0.0, 1.0)
	for i: int in flames.size():
		SceneProps.set_flame(flames[i], clampf(level * 1.35 - 0.05 * float(i % 4), 0.0, 1.0))
	sparks.emitting = level > 0.2
	glow.light_energy = level * (2.0 + 0.6 * sin(time_s * 11.0) + 0.3 * sin(time_s * 23.0))
	if level <= 0.0 and (out_count >= 2 or for_unit):
		smoke.emitting = false
		if engine != null and services() != null:
			services().release(engine)
		speak("CALL_S_FIRE_OUT")
		dispatch_call.add_incident(&"life_saved")
		finish(true)


func unit_jobs() -> Array[Dictionary]:
	return [{"at": at(-3.4, 1.6), "s": 2.0, "pose": HumanModel.Pose.SHOUT, "face": at(-3.4, -1.0), "then": _get_out.bind(0)},
			{"at": at(3.4, 1.6), "s": 2.0, "pose": HumanModel.Pose.SHOUT, "face": at(3.4, -1.0), "then": _get_out.bind(1)},
			{"at": at(-7.4, 5.0), "s": 4.0, "then": _close}, {"at": at(8.0, 3.4), "s": 40.0, "face": at(8.5, 2.6)}]


func get_bot_action() -> Dictionary:
	for man: SceneActor in people:
		if man.talk != null and man.talk.enabled:
			return {"do": &"interact", "target": man.talk}
	for point: Interactable in [cones, hydrant]:
		if point != null and point.enabled:
			return {"do": &"interact", "target": point}
	return BOT_WAIT
