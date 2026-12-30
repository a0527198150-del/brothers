class_name PoliceBadge
extends RefCounted
## The police emblem on the boat and the helicopter: the real picture (assets/emblem/emblem_1024.png) once it is there,
## until then a drawn one: silver badge, cap on top, crossed pistol and rifle.

const EMBLEM_PATH: String = "res://assets/emblem/emblem_1024.png"
const SIZE_PX: int = 128
const CACHE: StringName = &"special_badge"


static func get_texture() -> Texture2D:
	var cached: Variant = VehicleCache.get_value(CACHE)
	if cached is Texture2D:
		return cached
	if ResourceLoader.exists(EMBLEM_PATH):
		var emblem: Texture2D = load(EMBLEM_PATH) as Texture2D
		VehicleCache.set_value(CACHE, emblem)
		return emblem
	var size: int = SIZE_PX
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
	VehicleCache.set_value(CACHE, texture)
	return texture


static func _in_ellipse(p: Vector2, c: Vector2, r: Vector2) -> bool:
	var d: Vector2 = (p - c) / r
	return d.length_squared() <= 1.0
