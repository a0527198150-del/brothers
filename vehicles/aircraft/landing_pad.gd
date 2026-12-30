class_name LandingPad
extends Node3D
## A helicopter pad: painted circle and arrow, green lamps on the rim, small wind sock. On the ground, on the station's
## roof (item "helipad"), on the Fox's tower, at the airfield. Group "landing_pads" (challenge: three landings).

const GROUP: StringName = &"landing_pads"
const SIZE_M: float = 12.0

@export var pad_id: StringName = &"pad"
## Draw the slab (off where the roof already has one).
@export var with_slab: bool = true
var _sock: Node3D = null


static func create(id: StringName, slab: bool = true) -> LandingPad:
	var p: LandingPad = LandingPad.new()
	p.pad_id = id
	p.with_slab = slab
	p.name = "Pad_%s" % id
	return p


func _ready() -> void:
	add_to_group(GROUP)
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	var top: float = 0.0
	if with_slab:
		top = 0.12
		kit.add_box(&"concrete_dark", Vector3(SIZE_M, 0.16, SIZE_M), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.04, 0.0)))
		var body: StaticBody3D = StaticBody3D.new()
		body.collision_layer = Constants.PHYSICS_LAYER_WORLD
		body.collision_mask = 0
		add_child(body)
		BoatHull.add_box(body, Vector3(0.0, 0.04, 0.0), Vector3(SIZE_M, 0.16, SIZE_M))
	var n: int = 36
	for i: int in n:
		var a: float = TAU * float(i) / float(n)
		var b: Basis = Basis(Vector3.UP, a)
		kit.add_box(&"paint_white", Vector3(0.88, 0.012, 0.32), Transform3D(b, Vector3(0.0, top + 0.008, 0.0) + b * Vector3(0.0, 0.0, 4.9)))
	# The mark in the middle: an arrow into the wind.
	kit.add_box(&"paint_yellow", Vector3(0.5, 0.012, 3.2), Transform3D(Basis.IDENTITY, Vector3(0.0, top + 0.008, -0.5)))
	for side: float in [-1.0, 1.0]:
		var b2: Basis = Basis(Vector3.UP, side * 0.75)
		kit.add_box(&"paint_yellow", Vector3(0.5, 0.012, 2.0), Transform3D(b2, Vector3(side * -0.62, top + 0.01, 1.35)))
	for i: int in 8:
		var a: float = TAU * float(i) / 8.0
		kit.add_box(&"nav_green", Vector3(0.14, 0.12, 0.14), Transform3D(Basis.IDENTITY, Vector3(sin(a) * 5.7, top + 0.06, cos(a) * 5.7)))
	kit.add_cylinder(&"steel", 0.05, 3.0, Transform3D(Basis.IDENTITY, Vector3(SIZE_M * 0.5 + 0.6, 1.5, -SIZE_M * 0.5)), 8)
	add_child(SpecialMaterials.commit(kit, "Pad", false))
	_sock = Node3D.new()
	_sock.position = Vector3(SIZE_M * 0.5 + 0.6, 2.9, -SIZE_M * 0.5)
	add_child(_sock)
	var sock: SpecialMeshKit = SpecialMeshKit.new()
	for i: int in 4:
		sock.add_cylinder(&"orange_life" if i % 2 == 0 else &"white_life", 0.2 - 0.03 * float(i), 0.36, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.0, 0.0, 0.25 + 0.36 * float(i))), 10)
	_sock.add_child(SpecialMaterials.commit(sock, "Sock", false))


func _process(_delta: float) -> void:
	var wind: Vector3 = SpecialWeather.get_wind(global_position, WaterProbe.now())
	var lift: float = clampf(wind.length() / 9.0, 0.08, 1.0)
	_sock.global_rotation = Vector3((1.0 - lift) * 1.2, atan2(wind.x, wind.z), 0.0)


static func nearest(tree: SceneTree, at: Vector3) -> LandingPad:
	var best: LandingPad = null
	for node: Node in tree.get_nodes_in_group(GROUP):
		var p: LandingPad = node as LandingPad
		if p != null and (best == null or p.global_position.distance_to(at) < best.global_position.distance_to(at)):
			best = p
	return best
