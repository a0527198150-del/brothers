class_name BreakableCover
extends StaticBody3D
## Cover that does not last (partE §1.4): cartons and glass break at once, wood holds a few rounds; concrete and
## iron containers are ordinary world bodies and hold for ever.
##   BreakableCover.make(parent, position, Vector3(1.2, 1.1, 0.8), BreakableCover.WOOD)

signal broken(cover: BreakableCover)

const CARTON: StringName = &"carton"
const WOOD: StringName = &"wood"
const GLASS: StringName = &"glass"
const HEALTH: Dictionary[StringName, float] = {CARTON: 45.0, WOOD: 190.0, GLASS: 1.0}
## Rounds go through cartons and glass; wood stops them until it breaks.
const LETS_THROUGH: Array[StringName] = [CARTON, GLASS]

@export var kind: StringName = WOOD
@export var health: float = 190.0

static var _materials: Dictionary = {}


## A crate (wood / carton) or a pane (glass) standing on the ground at [param at].
static func make(parent: Node, at: Vector3, size: Vector3, cover_kind: StringName = WOOD, yaw: float = 0.0) -> BreakableCover:
	var cover: BreakableCover = BreakableCover.new()
	cover.name = "Cover_%s" % cover_kind
	cover.kind = cover_kind
	cover.health = HEALTH.get(cover_kind, 100.0)
	cover.collision_layer = Constants.PHYSICS_LAYER_WORLD
	cover.collision_mask = 0
	cover.position = at
	cover.rotation.y = yaw
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3(0.0, size.y * 0.5, 0.0)
	cover.add_child(collision)
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.mesh = _crate_mesh(size, cover_kind)
	cover.add_child(mesh)
	cover.set_meta(Ballistics.META_SURFACE, &"glass" if cover_kind == GLASS else &"wood")
	parent.add_child(cover)
	return cover


## A round of [param damage] hits it at [param at]. Returns true when the round goes on behind it.
func take_bullet(damage: float, at: Vector3) -> bool:
	health -= maxf(damage, 1.0)
	if health <= 0.0:
		_break(at)
		return true
	return LETS_THROUGH.has(kind)


func _break(at: Vector3) -> void:
	collision_layer = 0
	visible = false
	var fx: CombatFx = CombatFx.get_fx(self)
	if fx != null:
		for i: int in 4:
			fx.puff(at + Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), randf_range(-0.3, 0.3)), Vector3.UP,
					CombatFx.PUFF_COLORS[&"glass" if kind == GLASS else &"wood"], 0.4)
	CombatAudio.play_at(self, &"impact_glass" if kind == GLASS else &"door_break", at)
	CombatBus.get_bus().cover_broken.emit(at, kind)
	broken.emit(self)


static func _crate_mesh(size: Vector3, cover_kind: StringName) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center: Vector3 = Vector3(0.0, size.y * 0.5, 0.0)
	match cover_kind:
		GLASS:
			GearModelBuilder._box(st, center, size, Color(0.7, 0.85, 0.92))
		CARTON:
			GearModelBuilder._box(st, center, size, Color(0.62, 0.47, 0.31))
			GearModelBuilder._box(st, center, Vector3(size.x * 0.16, size.y * 1.004, size.z * 1.004), Color(0.74, 0.62, 0.42))
		_:
			GearModelBuilder._box(st, center, size * Vector3(0.94, 0.98, 0.94), Color(0.4, 0.28, 0.17))
			var edge: float = minf(0.09, size.x * 0.12)
			for sy: float in [0.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					GearModelBuilder._box(st, Vector3(0.0, lerpf(edge * 0.5, size.y - edge * 0.5, sy), sz * (size.z - edge) * 0.5), Vector3(size.x, edge, edge), Color(0.52, 0.38, 0.23))
				for sx: float in [-1.0, 1.0]:
					GearModelBuilder._box(st, Vector3(sx * (size.x - edge) * 0.5, lerpf(edge * 0.5, size.y - edge * 0.5, sy), 0.0), Vector3(edge, edge, size.z), Color(0.5, 0.36, 0.22))
			for sx2: float in [-1.0, 1.0]:
				for sz2: float in [-1.0, 1.0]:
					GearModelBuilder._box(st, Vector3(sx2 * (size.x - edge) * 0.5, size.y * 0.5, sz2 * (size.z - edge) * 0.5), Vector3(edge, size.y, edge), Color(0.5, 0.36, 0.22))
	st.generate_normals()
	st.set_material(_material(cover_kind))
	return st.commit()


static func _material(cover_kind: StringName) -> StandardMaterial3D:
	if not _materials.has(cover_kind):
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = 0.88
		if cover_kind == GLASS:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.albedo_color = Color(1.0, 1.0, 1.0, 0.3)
			material.roughness = 0.1
		_materials[cover_kind] = material
	return _materials[cover_kind] as StandardMaterial3D
