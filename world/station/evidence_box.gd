class_name EvidenceBox
extends Node3D
## A thing that somebody left at a scene (a box, a bag, papers): E puts it into an evidence bag and into the case
## files. Used by the hot spots, by calls and by missions: FieldWork.drop_box().

signal taken(evidence_id: String)

const RANGE_M: float = 2.0
const HOLD_S: float = 1.2
const VIEW_M: float = 60.0
## Definition -> looks: "box", "papers", "bag".
const SHAPES: Dictionary[StringName, StringName] = {&"ledger": &"papers", &"document": &"papers", &"fake_bill": &"papers", &"phone": &"bag",
	&"plate": &"bag", &"stolen_goods": &"box", &"burglary_tools": &"bag", &"shell": &"bag"}

var def_id: StringName = &"stolen_goods"
var info: Dictionary = {}
var item: Interactable = null
var _glint: MeshInstance3D = null
var _time: float = 0.0


static func create(definition: StringName, evidence_info: Dictionary) -> EvidenceBox:
	var box: EvidenceBox = EvidenceBox.new()
	box.def_id = definition
	box.info = evidence_info
	box.name = "EvidenceBox"
	return box


func _ready() -> void:
	item = Interactable.new()
	item.kind = Interactable.KIND_USE
	item.prompt_key = "FIELD_TAKE_EVIDENCE"
	item.hold_seconds = HOLD_S / RankPerks.get_factor(&"evidence_speed")
	item.range_m = RANGE_M
	item.target = self
	item.position = Vector3(0.0, 0.3, 0.0)
	item.interaction_completed.connect(func(_actor: Node) -> void: take())
	add_child(item)
	var mesh: MeshInstance3D = MeshInstance3D.new()
	mesh.mesh = _make_mesh(SHAPES.get(def_id, &"box"))
	mesh.visibility_range_end = VIEW_M
	add_child(mesh)
	_glint = MeshInstance3D.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(0.22, 0.22)
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glow.albedo_texture = _star_texture()
	glow.albedo_color = Color(1.0, 0.93, 0.7)
	quad.material = glow
	_glint.mesh = quad
	_glint.position = Vector3(0.12, 0.42, 0.0)
	_glint.visibility_range_end = 26.0
	add_child(_glint)


func _process(delta: float) -> void:
	_time += delta
	var beat: float = maxf(sin(_time * 2.6), 0.0)
	_glint.scale = Vector3.ONE * (0.25 + beat * beat)


## Into the bag. Returns the evidence id.
func take() -> String:
	if is_queued_for_deletion():
		return ""
	var evidence_id: String = CaseFiles.add_evidence(def_id, info)
	taken.emit(evidence_id)
	queue_free()
	return evidence_id


static func _star_texture() -> Texture2D:
	var gradient: GradientTexture2D = GradientTexture2D.new()
	var colors: Gradient = Gradient.new()
	colors.set_color(0, Color.WHITE)
	colors.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	gradient.gradient = colors
	gradient.fill = GradientTexture2D.FILL_RADIAL
	gradient.fill_from = Vector2(0.5, 0.5)
	gradient.fill_to = Vector2(0.5, 0.0)
	gradient.width = 32
	gradient.height = 32
	return gradient


static func _make_mesh(shape: StringName) -> ArrayMesh:
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	match shape:
		&"papers":
			for index: int in 4:
				mb.add_box(&"st_paper", Transform3D(Basis(Vector3.UP, float(index) * 0.7), Vector3(0.04 * float(index % 2), 0.02 + 0.012 * float(index), 0.05 * float(index - 1))), Vector3(0.24, 0.008, 0.32), Color(0.95, 0.93, 0.86), false)
			mb.add_box(&"st_wood", Transform3D(Basis(Vector3.UP, 0.3), Vector3(0.0, 0.09, 0.0)), Vector3(0.2, 0.03, 0.28), Color(0.35, 0.3, 0.3), false)
		&"bag":
			mb.add_box(&"st_rubber", Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.0, 0.13, 0.0)), Vector3(0.5, 0.26, 0.26), Color(0.55, 0.6, 0.7), false)
			mb.add_box(&"st_bars", Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.0, 0.29, 0.0)), Vector3(0.2, 0.08, 0.03), Color.WHITE, false)
		_:
			mb.add_box(&"st_box", Transform3D(Basis(Vector3.UP, 0.35), Vector3(0.0, 0.2, 0.0)), Vector3(0.56, 0.4, 0.42), Color.WHITE, false)
			mb.add_box(&"st_box", Transform3D(Basis(Vector3.UP, -0.2), Vector3(0.1, 0.49, 0.02)), Vector3(0.36, 0.2, 0.3), Color(0.85, 0.85, 0.85), false)
			mb.add_box(&"st_yellow", Transform3D(Basis(Vector3.UP, 0.35), Vector3(0.0, 0.2, 0.0)), Vector3(0.57, 0.05, 0.43), Color.WHITE, false)
	return StationMaterials.commit(mb, "Box", false).mesh as ArrayMesh
