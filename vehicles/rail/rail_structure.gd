class_name RailStructure
extends Node3D
## Draws a railway along a RailTrack in pieces of 50 m: ballast, sleepers, rails, and a steel viaduct where the line
## is high above the ground. Pieces are built when the viewer comes near and freed far away (few draw calls, no
## collision except the ballast bed's low kerb, which nobody needs).
## If the city generator already draws a stretch, exclude it with [member skip].

const PIECE_M: float = 50.0
const NEAR_M: float = 330.0
const FAR_M: float = 420.0
const SLEEPER_M: float = 0.7
const VIADUCT_FROM_Y: float = 1.6
const RAIL_HALF: float = 0.72

var track: RailTrack = null
## Stretches [from, to] (distance along the track) somebody else draws.
var skip: Array[Vector2] = []
## Height of the ground under the line (0 in the flat city).
var ground_y: float = 0.0
var with_viaduct: bool = true
var _pieces: Dictionary[int, Node3D] = {}
var _timer_s: float = 0.0


static func create(on: RailTrack) -> RailStructure:
	var r: RailStructure = RailStructure.new()
	r.name = "RailStructure"
	r.track = on
	return r


func _process(delta: float) -> void:
	_timer_s -= delta
	if _timer_s > 0.0:
		return
	_timer_s = 0.5
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		update_view(camera.global_position)


## Builds what is near [param viewer] (one piece per call unless [param all]) and frees what is far.
func update_view(viewer: Vector3, all: bool = false) -> void:
	var count: int = int(ceilf(track.length / PIECE_M))
	for i: int in count:
		var d: float = viewer.distance_to(track.sample((float(i) + 0.5) * PIECE_M))
		if d < NEAR_M and not _pieces.has(i):
			_pieces[i] = _build(i)
			add_child(_pieces[i])
			if not all:
				return
		elif d > FAR_M and _pieces.has(i):
			_pieces[i].queue_free()
			_pieces.erase(i)


func _skipped(s: float) -> bool:
	for r: Vector2 in skip:
		if s >= r.x and s <= r.y:
			return true
	return false


func _build(index: int) -> Node3D:
	var kit: SpecialMeshKit = SpecialMeshKit.new()
	var root: Node3D = Node3D.new()
	root.name = "Piece%d" % index
	var s0: float = float(index) * PIECE_M
	var s1: float = minf(s0 + PIECE_M, track.length)
	var any: bool = false
	var step: float = 5.0
	var s: float = s0
	while s < s1 - 0.01:
		var e: float = minf(s + step, s1)
		if not _skipped((s + e) * 0.5):
			_stretch(kit, s, e)
			any = true
		s = e
	if any:
		root.add_child(SpecialMaterials.commit(kit, "Track", false))
	if with_viaduct:
		var steel: SpecialMeshKit = SpecialMeshKit.new()
		var bays: bool = false
		s = s0
		while s < s1 - 0.01:
			var y: float = track.sample(s).y - ground_y
			if y > VIADUCT_FROM_Y and not _skipped(s):
				_bay(steel, s, minf(s + 12.5, track.length))
				bays = true
			s += 12.5
		if bays:
			root.add_child(SpecialMaterials.commit(steel, "Viaduct"))
	return root


## Rails (two profiles), sleepers and the ballast bed between two points.
func _stretch(kit: SpecialMeshKit, a: float, b: float) -> void:
	var xa: Transform3D = track.get_transform(a)
	var xb: Transform3D = track.get_transform(b)
	for side: float in [-1.0, 1.0]:
		var ra: Array[Vector3] = _rail_ring(xa, side)
		var rb: Array[Vector3] = _rail_ring(xb, side)
		for i: int in 3:
			kit.add_panel(&"wheel_rim" if i == 1 else &"bogie", ra[i], ra[i + 1], rb[i + 1], rb[i], (xa.basis.x * [-1.0, 0.0, 1.0][i] + (xa.basis.y if i == 1 else Vector3.ZERO)).normalized())
	var high: bool = xa.origin.y - ground_y > VIADUCT_FROM_Y
	var n: int = maxi(1, int((b - a) / SLEEPER_M))
	for i: int in n:
		var x: Transform3D = track.get_transform(lerpf(a, b, (float(i) + 0.5) / float(n)))
		kit.add_box(&"wagon_deck", Vector3(2.5, 0.15, 0.24), x * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.24, 0.0)))
	if not high:
		var wa: Array[Vector3] = [xa * Vector3(2.3, -xa.origin.y + ground_y + 0.02, 0.0), xa * Vector3(1.5, -0.2, 0.0), xa * Vector3(-1.5, -0.2, 0.0), xa * Vector3(-2.3, -xa.origin.y + ground_y + 0.02, 0.0)]
		var wb: Array[Vector3] = [xb * Vector3(2.3, -xb.origin.y + ground_y + 0.02, 0.0), xb * Vector3(1.5, -0.2, 0.0), xb * Vector3(-1.5, -0.2, 0.0), xb * Vector3(-2.3, -xb.origin.y + ground_y + 0.02, 0.0)]
		kit.add_panel(&"gravel", wa[0], wa[1], wb[1], wb[0], (xa.basis.x + Vector3.UP).normalized())
		kit.add_panel(&"gravel", wa[1], wa[2], wb[2], wb[1], Vector3.UP)
		kit.add_panel(&"gravel", wa[2], wa[3], wb[3], wb[2], (Vector3.UP - xa.basis.x).normalized())


static func _rail_ring(x: Transform3D, side: float) -> Array[Vector3]:
	var c: float = side * (RAIL_HALF + 0.04)
	return [x * Vector3(c - 0.06, -0.17, 0.0), x * Vector3(c - 0.035, 0.0, 0.0), x * Vector3(c + 0.035, 0.0, 0.0), x * Vector3(c + 0.06, -0.17, 0.0)]


## One bay of the steel viaduct: two girders, cross beams, walkway plates and a pair of columns.
func _bay(kit: SpecialMeshKit, a: float, b: float) -> void:
	var xa: Transform3D = track.get_transform(a)
	var xb: Transform3D = track.get_transform(b)
	var length: float = xa.origin.distance_to(xb.origin)
	var mid: Transform3D = Transform3D(Basis.looking_at(-(xb.origin - xa.origin).normalized(), Vector3.UP), (xa.origin + xb.origin) * 0.5)
	for side: float in [-1.0, 1.0]:
		kit.add_box(&"steel_green", Vector3(0.1, 1.1, length + 0.05), mid * Transform3D(Basis.IDENTITY, Vector3(side * 1.25, -0.9, 0.0)))
		kit.add_box(&"steel_green", Vector3(0.4, 0.06, length + 0.05), mid * Transform3D(Basis.IDENTITY, Vector3(side * 1.25, -0.36, 0.0)))
		kit.add_box(&"steel_green", Vector3(0.4, 0.06, length + 0.05), mid * Transform3D(Basis.IDENTITY, Vector3(side * 1.25, -1.45, 0.0)))
		kit.add_box(&"steel_dark", Vector3(0.8, 0.05, length + 0.05), mid * Transform3D(Basis.IDENTITY, Vector3(side * 1.95, -0.34, 0.0)))
		kit.add_box(&"steel_green", Vector3(0.05, 0.05, length + 0.05), mid * Transform3D(Basis.IDENTITY, Vector3(side * 2.3, 0.7, 0.0)))
		for k: int in 5:
			var z: float = -length * 0.5 + length * (float(k) + 0.5) / 5.0
			kit.add_box(&"steel_green", Vector3(0.05, 1.05, 0.05), mid * Transform3D(Basis.IDENTITY, Vector3(side * 2.3, 0.18, z)))
			kit.add_box(&"steel_green", Vector3(0.05, 0.98, 0.12), mid * Transform3D(Basis.IDENTITY, Vector3(side * 1.32, -0.9, z)))
	for k: int in 5:
		kit.add_box(&"steel_green", Vector3(3.6, 0.22, 0.16), mid * Transform3D(Basis.IDENTITY, Vector3(0.0, -0.55, -length * 0.5 + length * (float(k) + 0.5) / 5.0)))
	# Columns under the start of the bay.
	var top: float = xa.origin.y - 1.45
	var yaw: Basis = Basis(Vector3.UP, atan2(xa.basis.z.x, xa.basis.z.z))
	var foot: Transform3D = Transform3D(yaw, Vector3(xa.origin.x, ground_y, xa.origin.z))
	for side: float in [-1.0, 1.0]:
		kit.add_box(&"steel_green", Vector3(0.36, top - ground_y, 0.36), foot * Transform3D(Basis.IDENTITY, Vector3(side * 1.45, (top - ground_y) * 0.5, 0.0)))
		kit.add_box(&"concrete", Vector3(0.9, 0.5, 0.9), foot * Transform3D(Basis.IDENTITY, Vector3(side * 1.45, 0.2, 0.0)))
	kit.add_box(&"steel_green", Vector3(3.4, 0.4, 0.4), foot * Transform3D(Basis.IDENTITY, Vector3(0.0, top - ground_y - 0.2, 0.0)))
	if top - ground_y > 4.5:
		kit.add_tube(&"steel_green", PackedVector3Array([foot * Vector3(-1.45, 0.8, 0.0), foot * Vector3(1.45, top - ground_y - 0.6, 0.0)]), 0.05, 5)
		kit.add_tube(&"steel_green", PackedVector3Array([foot * Vector3(1.45, 0.8, 0.0), foot * Vector3(-1.45, top - ground_y - 0.6, 0.0)]), 0.05, 5)
