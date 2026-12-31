class_name StageBuilder
extends RefCounted
## Builds the things of the cast (items, use points, props, lamps, barriers, fire ...). People and vehicles are built
## by MissionStage / StageVehicles. What a thing does is its behaviour (default_behaviour()).

const TAKE_RANGE_M: float = 2.2
const USE_RANGE_M: float = 2.4
const LABEL_FONT_SIZE: int = 48
const LABEL_PIXEL: float = 0.005
const LABEL_VISIBLE_M: float = 25.0
const WINDOW_SIZE: Vector2 = Vector2(1.5, 1.9)
const LAMP_COLOR: Color = Color(1.0, 0.86, 0.62)
const FIRE_COLOR: Color = Color(1.0, 0.55, 0.18)
const SMOKE_COLOR: Color = Color(0.32, 0.32, 0.34, 0.45)
const PUFF_TEXTURE_PX: int = 64

static var _puff: ImageTexture = null


## Behaviour of the kinds that need one (&"" = none).
static func default_behaviour(entry: CastEntry) -> StringName:
	match entry.kind:
		CastEntry.GUARD:
			return &"guard"
		CastEntry.SUSPECT:
			return &"run_route"
		CastEntry.AREA:
			return &"area"
		CastEntry.LISTEN:
			return &"listen"
		CastEntry.FIRE:
			return &"fire"
		CastEntry.CLIMB:
			return &"climb"
		CastEntry.CROWD:
			return &"crowd"
	return &""


## The node of a thing (not placed yet).
static func build(entry: CastEntry) -> Node3D:
	var root: Node3D = null
	match entry.kind:
		CastEntry.ITEM:
			root = Node3D.new()
			root.add_child(_model(entry.model))
			_add_use(root, entry, "STAGE_PROMPT_TAKE", TAKE_RANGE_M, minf(StageProps.get_size(entry.model).y + 0.2, 1.2))
		CastEntry.USE:
			root = Node3D.new()
			var shown: StringName = entry.params.get("model", &"none") as StringName
			if shown != &"none":
				root.add_child(_model(shown))
				if bool(entry.params.get("solid", true)):
					root.add_child(_box_body(StageProps.get_size(shown)))
			_add_use(root, entry, "STAGE_PROMPT_USE", USE_RANGE_M, 1.0)
		CastEntry.PROP:
			root = Node3D.new()
			root.add_child(_model(entry.model))
			if bool(entry.params.get("solid", true)) and StageProps.get_size(entry.model).y > 0.3:
				root.add_child(_box_body(StageProps.get_size(entry.model)))
		CastEntry.BARRIER:
			root = Node3D.new()
			root.add_child(_box_body(entry.params["size"] as Vector3))
			var door: StringName = entry.params.get("model", &"none") as StringName
			if door != &"none":
				root.add_child(_model(door))
		CastEntry.LAMP:
			root = _lamp(entry)
		CastEntry.FIRE:
			root = _fire(float(entry.params.get("size", 1.5)))
			_add_use(root, entry, "STAGE_PROMPT_EXTINGUISH", USE_RANGE_M + float(entry.params.get("size", 1.5)) * 0.5, 0.8)
			(root.get_node(^"Use") as Interactable).hold_seconds = float(entry.params.get("hold", 3.0))
		CastEntry.SMOKE:
			root = Node3D.new()
			root.add_child(_smoke(float(entry.params.get("radius", 4.0))))
		CastEntry.PHOTO, CastEntry.SPOT:
			root = Node3D.new()
			root.add_to_group(&"stage_photo" if entry.kind == CastEntry.PHOTO else &"stage_spot")
			root.set_meta(&"size", float(entry.params.get("size", 1.5)))
			root.set_meta(&"cast_id", entry.id)
			var seen: StringName = entry.params.get("model", &"none") as StringName
			if seen != &"none":
				root.add_child(_model(seen))
		_:
			root = Node3D.new()
	root.name = String(entry.id)
	if entry.params.has("scale"):
		_scale(root, entry.params["scale"] as Vector3)
	if entry.params.has("label"):
		root.add_child(_label(str(entry.params["label"]), entry))
	if entry.params.has("color") and entry.kind in [CastEntry.PROP, CastEntry.ITEM]:
		tint(root, entry.params["color"] as Color)
	return root


## The mesh of a prop, its front to where the place looks (like a person and a car there).
static func _model(id: StringName) -> Node3D:
	var mesh: Node3D = StageProps.make(id)
	mesh.rotation.y = PI
	return mesh


static func _add_use(root: Node3D, entry: CastEntry, default_prompt: String, range_m: float, height: float) -> void:
	var use: Interactable = Interactable.new()
	use.name = "Use"
	use.kind = Interactable.KIND_USE
	use.prompt_key = str(entry.params.get("prompt", default_prompt))
	use.hold_seconds = float(entry.params.get("hold", 0.0))
	use.range_m = float(entry.params.get("range", range_m))
	use.position.y = height
	use.enabled = false
	use.target = root
	root.add_child(use)


static func _box_body(size: Vector3) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = Constants.PHYSICS_LAYER_WORLD
	body.collision_mask = 0
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.name = "Shape"
	collision.shape = shape
	collision.position.y = size.y * 0.5
	body.add_child(collision)
	return body


static func _lamp(entry: CastEntry) -> Node3D:
	var root: Node3D = Node3D.new()
	var light: OmniLight3D = OmniLight3D.new()
	light.name = "Light"
	light.omni_range = float(entry.params.get("range", 8.0))
	light.light_energy = float(entry.params.get("energy", 1.6))
	light.light_color = entry.params.get("color", LAMP_COLOR) as Color
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 45.0
	light.distance_fade_length = 15.0
	root.add_child(light)
	var bulb: MeshInstance3D = MeshInstance3D.new()
	bulb.name = "Bulb"
	var shade: CylinderMesh = CylinderMesh.new()
	shade.top_radius = 0.06
	shade.bottom_radius = 0.2
	shade.height = 0.16
	shade.radial_segments = 12
	bulb.mesh = shade
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.albedo_color = Color(0.2, 0.2, 0.2)
	glow.emission_enabled = true
	glow.emission = light.light_color
	glow.emission_energy_multiplier = 1.4
	bulb.material_override = glow
	bulb.position.y = 0.05
	# with({"bulb": false}): only the light, where a lamp of the street or the house already hangs.
	bulb.visible = bool(entry.params.get("bulb", true))
	root.add_child(bulb)
	if entry.params.has("windows"):
		bulb.mesh = _window_mesh(entry.params["windows"] as Array, entry.params.get("window_size", WINDOW_SIZE) as Vector2)
		bulb.position = Vector3.ZERO
		light.position = entry.params.get("light_at", Vector3.ZERO) as Vector3
	set_lamp(root, bool(entry.params.get("on", true)))
	return root


## Lit windows of a house front: quads that look along the place's direction, middle points in windows.
static func _window_mesh(windows: Array, size: Vector2) -> Mesh:
	var tool: SurfaceTool = SurfaceTool.new()
	var quad: QuadMesh = QuadMesh.new()
	quad.size = size
	quad.orientation = PlaneMesh.FACE_Z
	for at: Vector3 in windows:
		tool.append_from(quad, 0, Transform3D(Basis(Vector3.UP, PI), at))
	return tool.commit()


## Switches a cast lamp.
static func set_lamp(lamp: Node3D, on: bool) -> void:
	var light: OmniLight3D = lamp.get_node_or_null(^"Light") as OmniLight3D
	if light != null:
		light.visible = on
	var bulb: MeshInstance3D = lamp.get_node_or_null(^"Bulb") as MeshInstance3D
	if bulb != null:
		(bulb.material_override as StandardMaterial3D).emission_enabled = on


static func _fire(size: float) -> Node3D:
	var root: Node3D = Node3D.new()
	var flames: CPUParticles3D = _puffs(28, 0.8, size * 0.45, FIRE_COLOR, Color(0.9, 0.2, 0.05, 0.0), size * 0.55, 1.8 * size)
	flames.name = "Flames"
	(flames.mesh as QuadMesh).material = _puff_material(true)
	root.add_child(flames)
	var smoke: CPUParticles3D = _puffs(14, 2.4, size * 0.4, SMOKE_COLOR, Color(0.2, 0.2, 0.22, 0.0), size * 1.1, 1.6)
	smoke.name = "Smoke"
	smoke.position.y = size * 0.9
	root.add_child(smoke)
	var light: OmniLight3D = OmniLight3D.new()
	light.name = "Light"
	light.light_color = FIRE_COLOR
	light.omni_range = 4.0 + size * 2.5
	light.light_energy = 1.8
	light.shadow_enabled = false
	light.position.y = 0.8
	root.add_child(light)
	return root


static func _smoke(radius: float) -> CPUParticles3D:
	var smoke: CPUParticles3D = _puffs(26, 4.0, radius * 0.7, SMOKE_COLOR, Color(0.3, 0.3, 0.32, 0.0), radius * 0.8, 0.5)
	smoke.name = "Smoke"
	smoke.position.y = 0.6
	return smoke


static func _puffs(amount: int, life_s: float, spread_m: float, from: Color, to: Color, size: float, rise: float) -> CPUParticles3D:
	var puffs: CPUParticles3D = CPUParticles3D.new()
	puffs.amount = amount
	puffs.lifetime = life_s
	puffs.preprocess = life_s
	puffs.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	puffs.emission_sphere_radius = spread_m
	puffs.direction = Vector3.UP
	puffs.spread = 18.0
	puffs.gravity = Vector3.ZERO
	puffs.initial_velocity_min = rise * 0.6
	puffs.initial_velocity_max = rise
	puffs.scale_amount_min = 0.7
	puffs.scale_amount_max = 1.3
	var ramp: Gradient = Gradient.new()
	ramp.set_color(0, from)
	ramp.set_color(1, to)
	puffs.color_ramp = ramp
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(size, size)
	quad.material = _puff_material(false)
	puffs.mesh = quad
	return puffs


static func _puff_material(additive: bool) -> StandardMaterial3D:
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = _puff_texture()
	return material


static func _puff_texture() -> ImageTexture:
	if _puff != null:
		return _puff
	var image: Image = Image.create_empty(PUFF_TEXTURE_PX, PUFF_TEXTURE_PX, false, Image.FORMAT_RGBA8)
	var half: float = PUFF_TEXTURE_PX * 0.5
	for y: int in PUFF_TEXTURE_PX:
		for x: int in PUFF_TEXTURE_PX:
			var d: float = Vector2(x + 0.5 - half, y + 0.5 - half).length() / half
			var wobble: float = 0.12 * sin(float(x) * 0.5) * cos(float(y) * 0.43)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(1.0 - smoothstep(0.15, 1.0, d + wobble), 0.0, 1.0)))
	_puff = ImageTexture.create_from_image(image)
	return _puff


static func _label(key: String, entry: CastEntry) -> Label3D:
	var label: Label3D = Label3D.new()
	label.name = "Label"
	label.text = TranslationServer.translate(key)
	label.font = UIManager.get_font(&"ui_bold")
	label.font_size = LABEL_FONT_SIZE
	label.pixel_size = LABEL_PIXEL
	label.outline_size = 12
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = StageProps.get_size(entry.model).y + 0.4 if StageProps.has(entry.model) else 2.0
	label.visibility_range_end = LABEL_VISIBLE_M
	return label


## Bigger, longer, lower: the mesh and the box to bump into.
static func _scale(root: Node3D, factor: Vector3) -> void:
	for child: Node in root.get_children():
		if child is MeshInstance3D:
			(child as MeshInstance3D).scale = factor
		elif child is StaticBody3D:
			var collision: CollisionShape3D = child.get_node(^"Shape") as CollisionShape3D
			(collision.shape as BoxShape3D).size *= factor
			collision.position *= factor


## Colours a small model.
static func tint(root: Node3D, color: Color) -> void:
	for child: Node in root.get_children():
		var mesh: MeshInstance3D = child as MeshInstance3D
		if mesh != null:
			var tinted: StandardMaterial3D = StageProps.get_material().duplicate() as StandardMaterial3D
			tinted.albedo_color = color
			mesh.material_override = tinted
