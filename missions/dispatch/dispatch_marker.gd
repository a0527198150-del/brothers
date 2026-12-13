class_name DispatchMarker
extends Node3D
## The place of the running dispatch call: a tall see-through beam and a ring on the ground, seen from
## far away while driving. Two cheap meshes (unshaded, no shadows, no lights), hidden when no call runs.

const BEAM_RADIUS_M: float = 1.2
const RING_INNER_M: float = 3.0
const RING_OUTER_M: float = 3.6
const BEAM_ALPHA: float = 0.28
const RING_ALPHA: float = 0.7
## Seconds of one slow pulse of the beam.
const PULSE_PERIOD_S: float = 1.6
const PULSE_DEPTH: float = 0.35
const BEAM_SEGMENTS: int = 12

## Height of the beam (m).
@export var height_m: float = 30.0
@export var color: Color = Color(0.36, 0.72, 1.0)

var beam: MeshInstance3D = null
var ring: MeshInstance3D = null
var _beam_material: StandardMaterial3D = null
var _clock_s: float = 0.0


func _ready() -> void:
	_beam_material = _make_material(BEAM_ALPHA)
	var cylinder: CylinderMesh = CylinderMesh.new()
	cylinder.top_radius = BEAM_RADIUS_M
	cylinder.bottom_radius = BEAM_RADIUS_M
	cylinder.height = height_m
	cylinder.radial_segments = BEAM_SEGMENTS
	cylinder.rings = 1
	cylinder.cap_top = false
	cylinder.cap_bottom = false
	beam = MeshInstance3D.new()
	beam.name = "Beam"
	beam.mesh = cylinder
	beam.material_override = _beam_material
	beam.position = Vector3(0.0, height_m * 0.5, 0.0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = RING_INNER_M
	torus.outer_radius = RING_OUTER_M
	torus.rings = 24
	torus.ring_segments = 6
	ring = MeshInstance3D.new()
	ring.name = "Ring"
	ring.mesh = torus
	ring.material_override = _make_material(RING_ALPHA)
	ring.position = Vector3(0.0, 0.15, 0.0)
	ring.scale = Vector3(1.0, 0.15, 1.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)


func _process(delta: float) -> void:
	if not visible or _beam_material == null:
		return
	_clock_s += delta
	var pulse: float = 1.0 - PULSE_DEPTH * (0.5 + 0.5 * sin(_clock_s * TAU / PULSE_PERIOD_S))
	_beam_material.albedo_color.a = BEAM_ALPHA * pulse


## Shows the marker at [param world_position] (on the ground).
func show_at(world_position: Vector3) -> void:
	if is_inside_tree():
		global_position = world_position
	else:
		position = world_position
	visible = true
	set_process(true)


## Hides the marker.
func hide_marker() -> void:
	visible = false
	set_process(false)


func _make_material(alpha: float) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(color.r, color.g, color.b, alpha)
	material.disable_receive_shadows = true
	return material
