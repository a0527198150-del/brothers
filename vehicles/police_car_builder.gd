class_name PoliceCarBuilder
extends RefCounted
## Procedural look of the black-and-white American police sedan (partA: black-and-white cruisers).
## Car faces +Z, +X is the driver's (left) side, origin = ground under the middle of the car.
## Rounded body panels (CarShapeBuilder): black hood, fenders and trunk; white doors and roof; tinted glass;
## push bar; roof light bar (red on the driver side, blue on the passenger side); the silver police badge
## (drawn into a texture) on both front doors and on the trunk; steel wheels with chrome hubcaps.
## The body mesh is cached and shared; every car gets its own materials (lights animate per car).

const BODY_LENGTH_M: float = 5.3
const BODY_HALF_WIDTH_BOTTOM: float = 0.98
const BODY_HALF_WIDTH_TOP: float = 0.93
const BODY_Y_MIN: float = 0.34
const BODY_Y_MAX: float = 0.99
const GLASS_HALF_WIDTH_BOTTOM: float = 0.9
const GLASS_HALF_WIDTH_TOP: float = 0.74
const WHEEL_X: float = 0.8
const WHEEL_FRONT_Z: float = 1.45
const WHEEL_REAR_Z: float = -1.48
const WHEEL_REST_Y: float = 0.36
## Segments around the police car wheel (tire and hubcap).
const WHEEL_SEGMENTS: int = 16
const ARCH_RADIUS: float = 0.44
const ARCH_STEPS: int = 9
const WHEEL_WIDTH_M: float = 0.25
const HUBCAP_RADIUS_M: float = 0.235
const DOOR_FRONT_Z: Vector2 = Vector2(0.97, -0.16)
const DOOR_REAR_Z: Vector2 = Vector2(-0.18, -1.0)
const DOOR_Y: Vector2 = Vector2(0.42, 0.915)
const LIGHT_BAR_Y: float = 1.5
const LIGHT_BAR_Z: float = -0.32
const BAR_MODULE_X: Array[float] = [0.565, 0.345, 0.125, -0.125, -0.345, -0.565]
const BAR_MODULE_IDS: Array[StringName] = [&"bar_red_a", &"bar_red_b", &"bar_red_a", &"bar_blue_a", &"bar_blue_b", &"bar_blue_a"]
const HEADLIGHT_POS: Vector3 = Vector3(0.62, 0.7, 2.655)
const TAILLIGHT_POS: Vector3 = Vector3(0.6, 0.8, -2.655)
const BADGE_SIZE_PX: int = 128
const BADGE_SIZE_M: float = 0.36
const BADGE_POS: Vector3 = Vector3(0.0, 0.74, 0.5)
## Trunk badge: centred on the rear panel between the tail lamps, facing back.
const TRUNK_BADGE_SIZE_M: float = 0.2
const TRUNK_BADGE_POS: Vector3 = Vector3(0.0, 0.815, -2.672)
const BODY_EDGE_RADIUS: float = 0.075
const GLASS_EDGE_RADIUS: float = 0.05
const ROOF_EDGE_RADIUS: float = 0.04
## The wheel arch dips a little below the axle so the sill sits lower than the wheel centre.
const ARCH_EXTRA_RAD: float = 0.2
const DOOR_TEXT_Y: float = 0.54
## Door text centre z per side, chosen so the door seam falls between the two words (the right-to-left
## text runs front-to-back on one side and back-to-front on the other).
const DOOR_TEXT_Z_LEFT: float = -0.141
const DOOR_TEXT_Z_RIGHT: float = -0.194
const DOOR_TEXT_FONT_SIZE: int = 48
const DOOR_TEXT_PIXEL_SIZE: float = 0.0021
const DOOR_TEXT_COLOR: Color = Color(0.05, 0.07, 0.14)
const COLOR_BLACK_PAINT: Color = Color(0.025, 0.026, 0.03)
const COLOR_WHITE_PAINT: Color = Color(0.92, 0.93, 0.94)
const COLOR_GLASS: Color = Color(0.035, 0.05, 0.07)
const COLOR_TRIM: Color = Color(0.018, 0.018, 0.02)
const COLOR_CHROME: Color = Color(0.78, 0.79, 0.81)
const COLOR_HEAD: Color = Color(1.0, 0.96, 0.86)
const COLOR_TAIL: Color = Color(0.85, 0.02, 0.02)
const COLOR_REVERSE: Color = Color(0.95, 0.95, 0.95)
const COLOR_BAR_RED: Color = Color(1.0, 0.04, 0.03)
const COLOR_BAR_BLUE: Color = Color(0.12, 0.34, 1.0)
const COLOR_LENS_RED_OFF: Color = Color(0.32, 0.02, 0.02)
const COLOR_LENS_BLUE_OFF: Color = Color(0.03, 0.07, 0.34)

## Material id -> surface id list of the body mesh. Light ids are animated by PoliceCar.
const LIGHT_IDS: Array[StringName] = [&"head", &"tail", &"reverse", &"bar_red_a", &"bar_red_b", &"bar_blue_a", &"bar_blue_b"]

const CACHE_BODY: StringName = &"police_body_mesh"
const CACHE_BODY_IDS: StringName = &"police_body_ids"
const CACHE_WHEEL: StringName = &"police_wheel_mesh"
const CACHE_BADGE: StringName = &"police_badge_texture"


## Side x of the lower body at height [param y] (follows the tumblehome).
static func side_x(y: float) -> float:
	var t: float = clampf((y - BODY_Y_MIN) / (BODY_Y_MAX - BODY_Y_MIN), 0.0, 1.0)
	return lerpf(BODY_HALF_WIDTH_BOTTOM, BODY_HALF_WIDTH_TOP, t)


## Tilt (radians, about Z) of the lower body side.
static func side_tilt() -> float:
	return atan((BODY_HALF_WIDTH_BOTTOM - BODY_HALF_WIDTH_TOP) / (BODY_Y_MAX - BODY_Y_MIN))


## New per-car materials, id -> StandardMaterial3D.
static func make_materials() -> Dictionary[StringName, StandardMaterial3D]:
	var mats: Dictionary[StringName, StandardMaterial3D] = {}
	mats[&"black"] = _paint(COLOR_BLACK_PAINT, 0.35, 0.22)
	mats[&"white"] = _paint(COLOR_WHITE_PAINT, 0.05, 0.3)
	# Dielectric tinted glass: strong Fresnel reflections of the sky at grazing angles.
	mats[&"glass"] = _paint(COLOR_GLASS, 0.0, 0.05)
	mats[&"glass"].metallic_specular = 1.0
	mats[&"trim"] = _paint(COLOR_TRIM, 0.0, 0.7)
	mats[&"chrome"] = _paint(COLOR_CHROME, 0.9, 0.18)
	mats[&"head"] = _light(COLOR_HEAD, COLOR_HEAD)
	mats[&"tail"] = _light(COLOR_TAIL * 0.5, COLOR_TAIL)
	mats[&"reverse"] = _light(COLOR_REVERSE * 0.5, COLOR_REVERSE)
	mats[&"bar_red_a"] = _light(COLOR_LENS_RED_OFF, COLOR_BAR_RED)
	mats[&"bar_red_b"] = _light(COLOR_LENS_RED_OFF, COLOR_BAR_RED)
	mats[&"bar_blue_a"] = _light(COLOR_LENS_BLUE_OFF, COLOR_BAR_BLUE)
	mats[&"bar_blue_b"] = _light(COLOR_LENS_BLUE_OFF, COLOR_BAR_BLUE)
	var badge: StandardMaterial3D = StandardMaterial3D.new()
	badge.albedo_texture = get_badge_texture()
	badge.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	badge.alpha_scissor_threshold = 0.5
	badge.metallic = 0.5
	badge.roughness = 0.35
	mats[&"badge"] = badge
	return mats


## Shared body mesh (built once). [param surface_ids] receives the material id of every surface.
static func get_body_mesh(surface_ids: Array[StringName]) -> ArrayMesh:
	var mesh: ArrayMesh = VehicleCache.get_value(CACHE_BODY)
	if mesh == null:
		var ids: Array[StringName] = []
		mesh = CarShapeBuilder.with_lods(_build_body(ids))
		VehicleCache.set_value(CACHE_BODY, mesh)
		VehicleCache.set_value(CACHE_BODY_IDS, ids)
		surface_ids.assign(ids)
		return mesh
	var cached_ids: Array = VehicleCache.get_value(CACHE_BODY_IDS)
	surface_ids.assign(cached_ids)
	return mesh


## Shared wheel mesh (rounded tire + chrome hubcap on both faces), axis along X, centred on the wheel.
## Surface 0 = tire (trim), surface 1 = hubcap (chrome).
static func get_wheel_mesh() -> ArrayMesh:
	var cached: ArrayMesh = VehicleCache.get_value(CACHE_WHEEL)
	if cached != null:
		return cached
	var kit: VehicleMeshKit = VehicleMeshKit.new()
	CarShapeBuilder.add_wheel(kit, &"trim", &"chrome", Vector3.ZERO, 1.0, WHEEL_REST_Y, WHEEL_WIDTH_M,
			HUBCAP_RADIUS_M / WHEEL_REST_Y, CarShapeBuilder.RimStyle.HUBCAP, true, WHEEL_SEGMENTS)
	var ids: Array[StringName] = []
	var mesh: ArrayMesh = CarShapeBuilder.with_lods(kit.build({}, ids))
	VehicleCache.set_value(CACHE_WHEEL, mesh)
	return mesh


## Applies [param mats] to every surface of [param mesh_instance] by surface id.
static func apply_materials(mesh_instance: MeshInstance3D, ids: Array[StringName], mats: Dictionary[StringName, StandardMaterial3D]) -> void:
	for i: int in ids.size():
		if mats.has(ids[i]):
			mesh_instance.set_surface_override_material(i, mats[ids[i]])


## Door text labels (one per side). Text = tr(key); font from UIManager (Label3D ignores the Theme).
static func make_door_labels(text: String, font: Font) -> Array[Label3D]:
	var labels: Array[Label3D] = []
	for side: float in [1.0, -1.0]:
		var label: Label3D = Label3D.new()
		label.text = text
		if font != null:
			label.font = font
		label.font_size = DOOR_TEXT_FONT_SIZE
		label.pixel_size = DOOR_TEXT_PIXEL_SIZE
		label.modulate = DOOR_TEXT_COLOR
		label.outline_size = 0
		label.double_sided = false
		label.shaded = true
		label.alpha_cut = Label3D.ALPHA_CUT_DISCARD
		var y: float = DOOR_TEXT_Y
		var basis: Basis = Basis(Vector3.BACK, side_tilt() * side) * Basis(Vector3.UP, PI * 0.5 * side)
		var z: float = DOOR_TEXT_Z_LEFT if side > 0.0 else DOOR_TEXT_Z_RIGHT
		label.transform = Transform3D(basis, Vector3((side_x(y) + 0.018) * side, y, z))
		label.name = "DoorText%s" % ("Left" if side > 0.0 else "Right")
		labels.append(label)
	return labels


## Silver police badge with a police cap on top and crossed pistol and rifle (drawn once, cached).
static func get_badge_texture() -> ImageTexture:
	var cached: ImageTexture = VehicleCache.get_value(CACHE_BADGE)
	if cached != null:
		return cached
	var size: int = BADGE_SIZE_PX
	var img: Image = Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var shield: PackedVector2Array = PackedVector2Array([
		Vector2(22, 40), Vector2(42, 34), Vector2(64, 42), Vector2(86, 34), Vector2(106, 40),
		Vector2(104, 78), Vector2(94, 100), Vector2(64, 124), Vector2(34, 100), Vector2(24, 78)])
	var inner: PackedVector2Array = PackedVector2Array()
	var centre: Vector2 = Vector2(64, 78)
	for p: Vector2 in shield:
		inner.append(centre + (p - centre) * 0.88)
	var silver: Color = Color(0.8, 0.82, 0.85)
	var rim: Color = Color(0.52, 0.55, 0.6)
	var navy: Color = Color(0.06, 0.09, 0.2)
	var visor: Color = Color(0.02, 0.02, 0.03)
	var steel: Color = Color(0.2, 0.21, 0.23)
	var wood: Color = Color(0.45, 0.25, 0.1)
	var grip: Color = Color(0.08, 0.08, 0.08)
	for y: int in size:
		for x: int in size:
			var p: Vector2 = Vector2(x + 0.5, y + 0.5)
			var c: Color = Color(0, 0, 0, 0)
			if Geometry2D.is_point_in_polygon(p, shield):
				c = rim
				if Geometry2D.is_point_in_polygon(p, inner):
					var shade: float = 1.0 + 0.18 * (1.0 - (p.x + p.y) / float(size))
					c = Color(silver.r * shade, silver.g * shade, silver.b * shade)
			# Police cap: crown, band, visor and a small cap badge.
			if _in_ellipse(p, Vector2(64, 24), Vector2(28, 14)) and p.y <= 30.0:
				c = navy
			if p.y > 26.0 and p.y <= 33.0 and absf(p.x - 64.0) < 27.0:
				c = visor
			if _in_ellipse(p, Vector2(64, 35), Vector2(32, 5)) and p.y >= 33.0:
				c = visor
			if _in_ellipse(p, Vector2(64, 21), Vector2(5, 5)):
				c = silver
			# Crossed rifle (barrel steel, stock wood) and pistol (steel slide, dark grip).
			var r: Vector2 = (p - centre).rotated(deg_to_rad(-35.0))
			if absf(r.y) < 3.0 and r.x > -34.0 and r.x < 10.0:
				c = steel
			if absf(r.y + 0.5) < 5.0 and r.x >= 10.0 and r.x < 32.0:
				c = wood
			var q: Vector2 = (p - centre).rotated(deg_to_rad(35.0))
			if absf(q.y) < 3.5 and q.x > -20.0 and q.x < 12.0:
				c = steel
			if q.x >= 6.0 and q.x < 13.0 and q.y > 0.0 and q.y < 15.0:
				c = grip
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	var texture: ImageTexture = ImageTexture.create_from_image(img)
	VehicleCache.set_value(CACHE_BADGE, texture)
	return texture


static func _in_ellipse(p: Vector2, c: Vector2, r: Vector2) -> bool:
	var d: Vector2 = (p - c) / r
	return d.length_squared() <= 1.0


static func _paint(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m


static func _light(lens: Color, glow: Color) -> StandardMaterial3D:
	var m: StandardMaterial3D = StandardMaterial3D.new()
	m.albedo_color = lens
	m.roughness = 0.25
	m.emission_enabled = true
	m.emission = glow
	m.emission_energy_multiplier = 0.0
	return m


static func _arch(points: PackedVector2Array, centre_z: float) -> void:
	for i: int in ARCH_STEPS + 1:
		var a: float = PI + ARCH_EXTRA_RAD - (PI + 2.0 * ARCH_EXTRA_RAD) * float(i) / float(ARCH_STEPS)
		points.append(Vector2(centre_z + ARCH_RADIUS * cos(a), WHEEL_REST_Y + ARCH_RADIUS * sin(a)))


static func _build_body(surface_ids: Array[StringName]) -> ArrayMesh:
	var kit: VehicleMeshKit = VehicleMeshKit.new()
	# Lower body (black): side profile (z, y), front bumper -> hood -> trunk -> rear -> underside.
	var lower: PackedVector2Array = PackedVector2Array([
		Vector2(2.58, 0.34), Vector2(2.66, 0.46), Vector2(2.67, 0.66), Vector2(2.62, 0.8),
		Vector2(2.5, 0.87), Vector2(1.8, 0.93), Vector2(1.05, 0.985), Vector2(-1.5, 0.99),
		Vector2(-2.3, 0.975), Vector2(-2.58, 0.94), Vector2(-2.66, 0.8), Vector2(-2.67, 0.55),
		Vector2(-2.6, 0.36)])
	_arch(lower, WHEEL_REAR_Z)
	_arch(lower, WHEEL_FRONT_Z)
	var liner: ArrayMesh = CarShapeBuilder.arch_liner(ARCH_RADIUS - 0.02, BODY_HALF_WIDTH_BOTTOM - 0.06)
	for z: float in [WHEEL_FRONT_Z, WHEEL_REAR_Z]:
		kit.append_mesh(&"trim", liner, Transform3D(Basis.IDENTITY, Vector3(0.0, WHEEL_REST_Y, z)))
	kit.append_mesh(&"black", CarShapeBuilder.rounded_extrusion(lower, BODY_HALF_WIDTH_BOTTOM, BODY_HALF_WIDTH_TOP,
			BODY_EDGE_RADIUS), Transform3D.IDENTITY)
	# Greenhouse (tinted glass) and the white roof on top of it.
	var glass: PackedVector2Array = PackedVector2Array([
		Vector2(1.1, 0.93), Vector2(0.22, 1.4), Vector2(-0.95, 1.42), Vector2(-1.6, 0.93)])
	kit.append_mesh(&"glass", CarShapeBuilder.rounded_extrusion(glass, GLASS_HALF_WIDTH_BOTTOM, GLASS_HALF_WIDTH_TOP,
			GLASS_EDGE_RADIUS, 3, 1), Transform3D.IDENTITY)
	var roof: PackedVector2Array = PackedVector2Array([
		Vector2(0.3, 1.375), Vector2(0.2, 1.45), Vector2(-0.97, 1.465), Vector2(-1.08, 1.4)])
	kit.append_mesh(&"white", CarShapeBuilder.rounded_extrusion(roof, 0.775, 0.745, ROOF_EDGE_RADIUS, 2, 1),
			Transform3D.IDENTITY)
	var tilt: float = side_tilt()
	var glass_tilt: float = atan((GLASS_HALF_WIDTH_BOTTOM - GLASS_HALF_WIDTH_TOP) / (1.42 - 0.97))
	for side: float in [1.0, -1.0]:
		var side_basis: Basis = Basis(Vector3.BACK, tilt * side)
		var mid_y: float = (DOOR_Y.x + DOOR_Y.y) * 0.5
		var door_h: float = DOOR_Y.y - DOOR_Y.x
		var x: float = (side_x(mid_y) + 0.006) * side
		for door: Vector2 in [DOOR_FRONT_Z, DOOR_REAR_Z]:
			var length: float = door.x - door.y
			kit.add_box(&"white", Vector3(0.012, door_h, length),
				Transform3D(side_basis, Vector3(x, mid_y, (door.x + door.y) * 0.5)))
		var seam_x: float = (side_x(mid_y) + 0.013) * side
		for seam_z: float in [DOOR_FRONT_Z.x, -0.17, DOOR_REAR_Z.y]:
			kit.add_box(&"trim", Vector3(0.01, door_h, 0.012), Transform3D(side_basis, Vector3(seam_x, mid_y, seam_z)))
		for handle_z: float in [-0.04, -0.88]:
			kit.add_box(&"chrome", Vector3(0.025, 0.03, 0.15),
				Transform3D(side_basis, Vector3((side_x(0.86) + 0.02) * side, 0.86, handle_z)))
		# Black rocker strip under the doors, B-pillar, mirror and window frame line.
		kit.add_box(&"trim", Vector3(0.02, 0.05, 2.05), Transform3D(side_basis, Vector3((side_x(0.39) + 0.012) * side, 0.385, -0.02)))
		var glass_basis: Basis = Basis(Vector3.BACK, glass_tilt * side)
		kit.add_box(&"trim", Vector3(0.02, 0.46, 0.1),
			Transform3D(glass_basis, Vector3((GLASS_HALF_WIDTH_BOTTOM + GLASS_HALF_WIDTH_TOP) * 0.5 * side + 0.012 * side, 1.19, -0.17)))
		kit.append_mesh(&"trim", CarShapeBuilder.rounded_box(Vector3(0.07, 0.12, 0.2), 0.035),
				Transform3D(Basis.IDENTITY, Vector3(1.0 * side, 1.07, 0.9)))
		kit.add_box(&"trim", Vector3(0.12, 0.04, 0.06), Transform3D(Basis.IDENTITY, Vector3(0.93 * side, 1.03, 0.92)))
		# Lights: head (front), tail and reverse (rear), with chrome bezels.
		var lamp_round: float = 0.03
		kit.append_mesh(&"head", CarShapeBuilder.rounded_box(Vector3(0.42, 0.14, 0.06), lamp_round),
				Transform3D(Basis.IDENTITY, Vector3(HEADLIGHT_POS.x * side, HEADLIGHT_POS.y, HEADLIGHT_POS.z)))
		kit.append_mesh(&"chrome", CarShapeBuilder.rounded_box(Vector3(0.45, 0.17, 0.04), lamp_round),
				Transform3D(Basis.IDENTITY, Vector3(HEADLIGHT_POS.x * side, HEADLIGHT_POS.y, HEADLIGHT_POS.z - 0.02)))
		kit.append_mesh(&"tail", CarShapeBuilder.rounded_box(Vector3(0.5, 0.17, 0.06), lamp_round),
				Transform3D(Basis.IDENTITY, Vector3(TAILLIGHT_POS.x * side, TAILLIGHT_POS.y, TAILLIGHT_POS.z)))
		kit.append_mesh(&"reverse", CarShapeBuilder.rounded_box(Vector3(0.12, 0.08, 0.05), 0.02),
				Transform3D(Basis.IDENTITY, Vector3(0.25 * side, 0.8, -2.655)))
		# Push bar uprights and their mounts.
		kit.add_box(&"trim", Vector3(0.07, 0.6, 0.07), Transform3D(Basis.IDENTITY, Vector3(0.36 * side, 0.63, 2.8)))
		kit.add_box(&"trim", Vector3(0.06, 0.06, 0.16), Transform3D(Basis.IDENTITY, Vector3(0.36 * side, 0.45, 2.73)))
	# Bumpers, grille, plates, push-bar crossbars.
	var bumper: ArrayMesh = CarShapeBuilder.rounded_box(Vector3(1.94, 0.21, 0.16), 0.06)
	kit.append_mesh(&"trim", bumper, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.46, 2.66)))
	kit.append_mesh(&"trim", bumper, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.46, -2.66)))
	kit.append_mesh(&"trim", CarShapeBuilder.rounded_box(Vector3(0.66, 0.15, 0.05), 0.02),
			Transform3D(Basis.IDENTITY, Vector3(0.0, 0.7, 2.66)))
	kit.add_box(&"chrome", Vector3(0.7, 0.02, 0.045), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.785, 2.655)))
	kit.add_box(&"white", Vector3(0.5, 0.11, 0.015), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.45, 2.725)))
	kit.add_box(&"white", Vector3(0.5, 0.12, 0.015), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.64, -2.675)))
	kit.add_box(&"trim", Vector3(0.86, 0.06, 0.06), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.57, 2.82)))
	kit.add_box(&"trim", Vector3(0.86, 0.06, 0.06), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.9, 2.8)))
	# A-pillar spotlight on the driver side, antenna on the trunk.
	kit.add_cylinder(&"trim", 0.065, 0.17, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.97, 1.1, 0.98)), 10)
	kit.add_cylinder(&"chrome", 0.055, 0.02, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.97, 1.1, 1.07)), 10)
	kit.add_cylinder(&"trim", 0.006, 0.7, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.32, -2.1)), 4)
	# Roof light bar: rounded black base on two feet, chrome end caps, red modules on the driver side and
	# blue on the passenger side.
	kit.append_mesh(&"trim", CarShapeBuilder.rounded_box(Vector3(1.4, 0.07, 0.31), 0.03),
			Transform3D(Basis.IDENTITY, Vector3(0.0, LIGHT_BAR_Y, LIGHT_BAR_Z)))
	for side: float in [1.0, -1.0]:
		kit.add_box(&"trim", Vector3(0.06, 0.06, 0.24), Transform3D(Basis.IDENTITY,
				Vector3(0.62 * side, LIGHT_BAR_Y - 0.055, LIGHT_BAR_Z)))
		kit.append_mesh(&"chrome", CarShapeBuilder.rounded_box(Vector3(0.05, 0.11, 0.28), 0.025),
				Transform3D(Basis.IDENTITY, Vector3(0.69 * side, LIGHT_BAR_Y + 0.085, LIGHT_BAR_Z)))
	var module: ArrayMesh = CarShapeBuilder.rounded_box(Vector3(0.205, 0.1, 0.27), 0.03)
	for i: int in BAR_MODULE_X.size():
		kit.append_mesh(BAR_MODULE_IDS[i], module,
			Transform3D(Basis.IDENTITY, Vector3(BAR_MODULE_X[i], LIGHT_BAR_Y + 0.085, LIGHT_BAR_Z)))
	# Badges: one quad per front door and one on the trunk's rear panel.
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(BADGE_SIZE_M, BADGE_SIZE_M)
	for side: float in [1.0, -1.0]:
		var basis: Basis = Basis(Vector3.BACK, tilt * side) * Basis(Vector3.UP, PI * 0.5 * side)
		kit.append_mesh(&"badge", quad, Transform3D(basis, Vector3((side_x(BADGE_POS.y) + 0.016) * side, BADGE_POS.y, BADGE_POS.z)))
	var trunk_quad: QuadMesh = QuadMesh.new()
	trunk_quad.size = Vector2(TRUNK_BADGE_SIZE_M, TRUNK_BADGE_SIZE_M)
	kit.append_mesh(&"badge", trunk_quad, Transform3D(Basis(Vector3.UP, PI), TRUNK_BADGE_POS))
	return kit.build({}, surface_ids)
