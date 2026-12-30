class_name EvidenceTrace
extends Interactable
## A trace at a scene (partE §5.1-5.2): fingerprint, footprint, tyre track, cartridge case, counterfeit note,
## crumpled paper, sample. Hard to see with the bare eye; in forensic mode (X) it sparkles (from far on easy, from
## near on normal, not at all on hard) and E collects it with the kit (hold 3 s for prints). Hidden traces
## ([member hidden_trace]) show only with the advanced kit (UV light).
##   EvidenceTrace.place(parent, &"trace_safe_print", EvidenceTrace.FINGERPRINT, position)
## Missions listen to MissionManager event "collected" with the trace id, or EvidenceLog.has(id).

const TRACES_GROUP: StringName = &"evidence_traces"
const FINGERPRINT: StringName = &"fingerprint"
const FOOTPRINT: StringName = &"footprint"
const TIRE_TRACK: StringName = &"tire_track"
const SHELL_CASE: StringName = &"shell_case"
const COUNTERFEIT: StringName = &"counterfeit"
const DOCUMENT: StringName = &"document"
const SAMPLE: StringName = &"sample"
## Kinds that need powder and tape (kit, hold 3 s); the rest go into a bag with a tap.
const PRINT_KINDS: Array[StringName] = [FINGERPRINT, FOOTPRINT, TIRE_TRACK, SAMPLE]
const NAME_KEYS: Dictionary[StringName, String] = {FINGERPRINT: "EVIDENCE_FINGERPRINT", FOOTPRINT: "EVIDENCE_FOOTPRINT",
	TIRE_TRACK: "EVIDENCE_TIRE_TRACK", SHELL_CASE: "EVIDENCE_SHELL_CASE", COUNTERFEIT: "EVIDENCE_COUNTERFEIT",
	DOCUMENT: "EVIDENCE_DOCUMENT", SAMPLE: "EVIDENCE_SAMPLE"}
const SIZES: Dictionary[StringName, Vector2] = {FINGERPRINT: Vector2(0.1, 0.12), FOOTPRINT: Vector2(0.14, 0.32),
	TIRE_TRACK: Vector2(0.34, 2.6), SHELL_CASE: Vector2(0.05, 0.05), COUNTERFEIT: Vector2(0.16, 0.07),
	DOCUMENT: Vector2(0.21, 0.29), SAMPLE: Vector2(0.12, 0.12)}
const COLLECT_HOLD_S: float = 3.0
## The powder and the lamp make traces shine in forensic mode.
const SCAN_COLOR: Color = Color(0.35, 0.78, 1.0)
const SCAN_ENERGY: float = 1.1
const SNAP_M: float = 0.6
## Seen without forensic mode at all (cases, papers); prints stay almost invisible.
const NAKED_ALPHA: Dictionary[StringName, float] = {SHELL_CASE: 0.9, COUNTERFEIT: 0.95, DOCUMENT: 0.95, TIRE_TRACK: 0.4,
	FOOTPRINT: 0.22, FINGERPRINT: 0.05, SAMPLE: 0.3}

@export var trace_id: StringName = &"trace"
@export var trace_kind: StringName = FINGERPRINT
## Only the advanced kit (rank 11) shows it.
@export var hidden_trace: bool = false
## Surface normal it lies on (up = ground).
@export var surface_normal: Vector3 = Vector3.UP
## Extra data for the evidence entry (e.g. {"points_to": "captain"}).
@export var data: Dictionary = {}

var collected: bool = false

var _mesh: MeshInstance3D = null
var _material: StandardMaterial3D = null
var _glint: MeshInstance3D = null
var _scanning: bool = false
var _glint_range: float = 0.0
var _phase: float = 0.0

static var _textures: Dictionary = {}


## Puts a trace at [param at]. One that lies on the ground is laid on the real floor under (or just above) the point.
static func place(parent: Node, id: StringName, kind_id: StringName, at: Vector3, normal: Vector3 = Vector3.UP,
		hidden: bool = false, extra: Dictionary = {}) -> EvidenceTrace:
	var trace: EvidenceTrace = EvidenceTrace.new()
	trace.name = "Trace_%s" % id
	trace.trace_id = id
	trace.trace_kind = kind_id
	trace.surface_normal = normal
	trace.hidden_trace = hidden
	trace.data = extra
	parent.add_child(trace)
	trace.global_position = _snap(trace, at) if normal.y > 0.9 else at
	return trace


static func _snap(trace: EvidenceTrace, at: Vector3) -> Vector3:
	if not trace.is_inside_tree():
		return at
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at + Vector3.UP * SNAP_M, at + Vector3.DOWN * SNAP_M,
			Constants.PHYSICS_LAYER_WORLD)
	var hit: Dictionary = trace.get_world_3d().direct_space_state.intersect_ray(query)
	return hit["position"] as Vector3 if not hit.is_empty() else at


func _ready() -> void:
	super()
	add_to_group(TRACES_GROUP)
	kind = KIND_USE
	range_m = 1.7
	priority = -1.0
	hold_seconds = COLLECT_HOLD_S if PRINT_KINDS.has(trace_kind) else 0.0
	prompt_key = "COMBAT_PROMPT_TAKE_PRINT" if PRINT_KINDS.has(trace_kind) else "COMBAT_PROMPT_BAG"
	_build()
	set_scanning(false, 0.0, false)
	interaction_completed.connect(_on_collected)


## Forensic mode on / off. [param hint_m] = sparkle distance, [param uv] = advanced kit in hand.
func set_scanning(on: bool, hint_m: float, uv: bool) -> void:
	_scanning = on and (not hidden_trace or uv)
	_glint_range = hint_m
	var naked: float = 0.0 if hidden_trace else NAKED_ALPHA.get(trace_kind, 0.3)
	enabled = not collected and (_scanning or (naked >= 0.9 and not hidden_trace))
	_material.albedo_color.a = 0.95 if _scanning else naked
	_material.emission_enabled = _scanning
	_glint.visible = false
	set_process(_scanning)


func _process(delta: float) -> void:
	_phase += delta
	var camera: Camera3D = get_viewport().get_camera_3d()
	var near: bool = camera != null and _glint_range > 0.0 and camera.global_position.distance_to(global_position) <= _glint_range + 3.0
	_glint.visible = near and not collected
	if near:
		var pulse: float = 0.5 + 0.5 * sin(_phase * 3.4)
		_glint.scale = Vector3.ONE * (0.1 + pulse * 0.12)
		(_glint.material_override as StandardMaterial3D).albedo_color.a = 0.25 + pulse * 0.55


## Collects it by [param who] (used by E and by partners).
func collect(_who: Node = null) -> void:
	if collected:
		return
	collected = true
	enabled = false
	EvidenceLog.add_item(trace_id, trace_kind, NAME_KEYS.get(trace_kind, "EVIDENCE_SAMPLE"), global_position, data)
	visible = false
	queue_free()


func _on_collected(actor: Node) -> void:
	var loadout: PlayerLoadout = actor.get("loadout") as PlayerLoadout if actor != null else null
	if PRINT_KINDS.has(trace_kind) and loadout != null and not loadout.use_forensic_kit():
		loadout.notify("COMBAT_NOTE_KIT_EMPTY")
		return
	CombatAudio.play_ui(self, &"brush" if PRINT_KINDS.has(trace_kind) else &"ping")
	collect(actor)


func _build() -> void:
	var size: Vector2 = SIZES.get(trace_kind, Vector2(0.12, 0.12))
	var quad: QuadMesh = QuadMesh.new()
	quad.size = size
	_mesh = MeshInstance3D.new()
	_mesh.mesh = quad
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material = StandardMaterial3D.new()
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_texture = _get_texture(trace_kind)
	_material.roughness = 0.9
	_material.emission = SCAN_COLOR
	_material.emission_energy_multiplier = SCAN_ENERGY
	_mesh.material_override = _material
	add_child(_mesh)
	var up: Vector3 = Vector3.UP if absf(surface_normal.y) < 0.9 else Vector3.FORWARD
	_mesh.basis = Basis.looking_at(-surface_normal.normalized(), up)
	_mesh.position = surface_normal.normalized() * 0.012
	_mesh.visibility_range_end = 30.0
	_glint = MeshInstance3D.new()
	var spark: QuadMesh = QuadMesh.new()
	spark.size = Vector2.ONE
	_glint.mesh = spark
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glow.billboard_keep_scale = true
	glow.albedo_texture = CombatFx.get_puff_texture()
	glow.albedo_color = Color(0.82, 0.92, 1.0, 0.5)
	_glint.material_override = glow
	_glint.position = surface_normal.normalized() * 0.08
	_glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_glint)


## Small drawn textures: a print with ridges, a shoe sole, tyre blocks, a note, a sheet of paper.
static func _get_texture(kind_id: StringName) -> ImageTexture:
	if _textures.has(kind_id):
		return _textures[kind_id] as ImageTexture
	var w: int = 48
	var h: int = 64 if kind_id != TIRE_TRACK else 256
	var image: Image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	for y: int in h:
		for x: int in w:
			var u: float = (float(x) + 0.5) / float(w) * 2.0 - 1.0
			var v: float = (float(y) + 0.5) / float(h) * 2.0 - 1.0
			image.set_pixel(x, y, _pixel(kind_id, u, v, float(y)))
	_textures[kind_id] = ImageTexture.create_from_image(image)
	return _textures[kind_id] as ImageTexture


static func _pixel(kind_id: StringName, u: float, v: float, row: float) -> Color:
	match kind_id:
		FINGERPRINT:
			var r: float = Vector2(u, v * 0.85).length()
			var ridge: float = sin((r + 0.12 * sin(v * 5.0 + u * 3.0)) * 34.0)
			return Color(0.92, 0.95, 1.0, 1.0 if r < 0.9 and ridge > 0.0 else 0.0)
		FOOTPRINT:
			var sole: bool = Vector2(u * 1.35, (v + 0.42) * 1.75).length() < 0.92 or Vector2(u * 1.75, (v - 0.62) * 2.9).length() < 0.95
			var tread: bool = sin(v * 46.0 + absf(u) * 6.0) > -0.2
			return Color(0.13, 0.11, 0.09, 1.0 if sole and tread else 0.0)
		TIRE_TRACK:
			var block: bool = fmod(row + (6.0 if u > 0.0 else 0.0) + absf(u) * 9.0, 14.0) < 9.5
			var groove: bool = absf(absf(u) - 0.33) < 0.06 or absf(u) < 0.05
			return Color(0.05, 0.05, 0.05, 0.9 if absf(u) < 0.94 and block and not groove else 0.0)
		SHELL_CASE:
			return Color(0.82, 0.62, 0.24, 1.0 if absf(u) < 0.34 and absf(v) < 0.8 else 0.0)
		COUNTERFEIT:
			var frame: bool = absf(u) > 0.88 or absf(v) > 0.84
			var seal: bool = Vector2(u * 1.6, v).length() < 0.42
			return Color(0.42, 0.55, 0.4) if frame or seal else Color(0.72, 0.8, 0.68)
		DOCUMENT:
			var line: bool = absf(u) < 0.78 and absf(v) < 0.85 and sin(v * 42.0) > 0.45
			return Color(0.28, 0.3, 0.36) if line else Color(0.93, 0.92, 0.87)
	return Color(0.75, 0.8, 0.86, 1.0 if Vector2(u, v).length() < 0.7 else 0.0)
