class_name HumanEmblemAtlas
extends RefCounted
## Small texture atlas for the "detail" surface of procedural people, drawn on the CPU in code (works headless,
## no SubViewport): top-left quarter = the police shoulder patch (navy cloth, silver border, the emblem: silver
## badge, police cap on top, crossed pistol and rifle in their own colours, a silver text band), top-right
## quarter = the silver chest / cap badge with the emblem engraved, bottom half = plain white (vertex colour
## decides: silver buckle, stripes, name tag). RGB = colour (sRGB), alpha = metalness (cloth 0, embroidery about
## 0.5, polished metal about 0.95). Drawn once per run and shared.
## The patch is only a few centimetres on screen, so the text band is drawn as embroidered strokes, not letters.

const SIZE_PX: int = 256
const HALF_PX: int = 128
## UV rectangles of the three regions.
const UV_PATCH: Rect2 = Rect2(0.0, 0.0, 0.5, 0.5)
const UV_BADGE: Rect2 = Rect2(0.5, 0.0, 0.5, 0.5)
const UV_PLAIN: Vector2 = Vector2(0.5, 0.78)
## Shapes that have an outline (cards on the mesh are cut to it, so no background ever shows).
enum Region { PATCH, BADGE }
const OUTLINE_POINTS: int = 32
const BADGE_RADIUS: float = 0.42
const OUTLINE_SEARCH_STEPS: int = 24

const NAVY: Color = Color(0.09, 0.14, 0.32)
const NAVY_DARK: Color = Color(0.05, 0.07, 0.16)
const SILVER: Color = Color(0.86, 0.88, 0.92)
const SILVER_DARK: Color = Color(0.52, 0.55, 0.6)
const STEEL: Color = Color(0.25, 0.27, 0.3)
const WOOD: Color = Color(0.45, 0.27, 0.13)
const GRIP: Color = Color(0.12, 0.11, 0.1)
const CAP_NAVY: Color = Color(0.1, 0.13, 0.26)
const VISOR: Color = Color(0.03, 0.03, 0.035)
const METAL_CLOTH: float = 0.0
const METAL_THREAD: float = 0.5
const METAL_POLISHED: float = 0.95
const METAL_PLAIN: float = 0.85

static var _texture: Texture2D = null
static var _outlines: Dictionary = {}


## Outline of the patch or badge shape in card coordinates (x right, y up; -0.5..0.5 = the whole region),
## found on the same distance function that paints the atlas, so the card edge is the painted rim.
static func get_outline(region: Region) -> PackedVector2Array:
	if _outlines.has(region):
		var cached: PackedVector2Array = _outlines[region]
		return cached
	var pts: PackedVector2Array = PackedVector2Array()
	var center: Vector2 = Vector2(0.5, 0.5)
	for i: int in OUTLINE_POINTS:
		var a: float = TAU * float(i) / float(OUTLINE_POINTS)
		var d: Vector2 = Vector2(cos(a), sin(a))
		var lo: float = 0.0
		var hi: float = 0.75
		for step: int in OUTLINE_SEARCH_STEPS:
			var mid: float = (lo + hi) * 0.5
			if _region_sdf(region, center + d * mid) < 0.0:
				lo = mid
			else:
				hi = mid
		var p: Vector2 = center + d * lo
		pts.append(Vector2(p.x - 0.5, 0.5 - p.y))
	_outlines[region] = pts
	return pts


static func _region_sdf(region: Region, p: Vector2) -> float:
	if region == Region.PATCH:
		return _patch_sdf(p)
	return _badge_sdf(p, Vector2(0.5, 0.5), BADGE_RADIUS)


## The shared atlas texture (built on first use).
static func get_texture() -> Texture2D:
	if _texture == null:
		var image: Image = build_image()
		_texture = ImageTexture.create_from_image(image)
	return _texture


## Draws the whole atlas into a new RGBA8 image (with mipmaps).
static func build_image() -> Image:
	var img: Image = Image.create(SIZE_PX, SIZE_PX, false, Image.FORMAT_RGBA8)
	img.fill(Color(1.0, 1.0, 1.0, METAL_PLAIN))
	# Region backgrounds = the colour of each shape's rim (the card edge samples it).
	img.fill_rect(Rect2i(0, 0, HALF_PX, HALF_PX), Color(SILVER.r, SILVER.g, SILVER.b, METAL_THREAD))
	img.fill_rect(Rect2i(HALF_PX, 0, HALF_PX, HALF_PX), Color(SILVER_DARK.r, SILVER_DARK.g, SILVER_DARK.b,
			METAL_POLISHED))
	_draw_patch(img, Vector2(0.0, 0.0))
	_draw_badge(img, Vector2(float(HALF_PX), 0.0))
	img.generate_mipmaps()
	return img


static func _draw_patch(img: Image, origin: Vector2) -> void:
	var s: float = float(HALF_PX)
	# Shield-shaped patch: silver embroidered rim, navy field.
	_shape(img, origin, s, func(p: Vector2) -> float: return _patch_sdf(p), SILVER, METAL_THREAD, Rect2(0.0, 0.0, 1.0, 1.0))
	_shape(img, origin, s, func(p: Vector2) -> float: return _patch_sdf(p) + 0.045, NAVY, METAL_CLOTH, Rect2(0.0, 0.0, 1.0, 1.0))
	# Crossed weapons behind the badge: rifle (steel barrel, wooden stock) and pistol (steel slide, dark grip).
	_capsule(img, origin, s, Vector2(0.28, 0.72), Vector2(0.78, 0.3), 0.022, STEEL, METAL_THREAD)
	_capsule(img, origin, s, Vector2(0.2, 0.8), Vector2(0.34, 0.66), 0.048, WOOD, METAL_CLOTH)
	_capsule(img, origin, s, Vector2(0.72, 0.62), Vector2(0.36, 0.36), 0.03, STEEL, METAL_THREAD)
	_capsule(img, origin, s, Vector2(0.72, 0.62), Vector2(0.8, 0.74), 0.04, GRIP, METAL_CLOTH)
	# The silver badge in the middle and the police cap on top of it.
	_shape(img, origin, s, func(p: Vector2) -> float: return _badge_sdf(p, Vector2(0.5, 0.56), 0.17), SILVER,
			METAL_THREAD, _around(Vector2(0.5, 0.56), Vector2(0.2, 0.2)))
	_shape(img, origin, s, func(p: Vector2) -> float: return _badge_sdf(p, Vector2(0.5, 0.56), 0.17) + 0.03,
			SILVER_DARK, METAL_THREAD, _around(Vector2(0.5, 0.56), Vector2(0.2, 0.2)))
	_shape(img, origin, s, func(p: Vector2) -> float: return _circle_sdf(p, Vector2(0.5, 0.57), 0.045), NAVY,
			METAL_CLOTH, _around(Vector2(0.5, 0.57), Vector2(0.05, 0.05)))
	_shape(img, origin, s, func(p: Vector2) -> float: return _ellipse_sdf(p, Vector2(0.5, 0.3), Vector2(0.16, 0.07)),
			CAP_NAVY, METAL_CLOTH, _around(Vector2(0.5, 0.3), Vector2(0.17, 0.08)))
	_shape(img, origin, s, func(p: Vector2) -> float: return _ellipse_sdf(p, Vector2(0.5, 0.375), Vector2(0.15, 0.03)),
			VISOR, METAL_CLOTH, _around(Vector2(0.5, 0.375), Vector2(0.16, 0.04)))
	_shape(img, origin, s, func(p: Vector2) -> float: return _circle_sdf(p, Vector2(0.5, 0.3), 0.025), SILVER,
			METAL_THREAD, _around(Vector2(0.5, 0.3), Vector2(0.03, 0.03)))
	# Embroidered text band at the bottom (strokes; letters would not be readable at this size).
	for i: int in 7:
		var x: float = 0.3 + 0.067 * float(i)
		_capsule(img, origin, s, Vector2(x, 0.845), Vector2(x + 0.035, 0.845), 0.012, SILVER, METAL_THREAD)


static func _draw_badge(img: Image, origin: Vector2) -> void:
	var s: float = float(HALF_PX)
	_shape(img, origin, s, func(p: Vector2) -> float: return _badge_sdf(p, Vector2(0.5, 0.5), BADGE_RADIUS), SILVER_DARK,
			METAL_POLISHED, Rect2(0.0, 0.0, 1.0, 1.0))
	_shape(img, origin, s, func(p: Vector2) -> float: return _badge_sdf(p, Vector2(0.5, 0.5), BADGE_RADIUS) + 0.04, SILVER,
			METAL_POLISHED, Rect2(0.0, 0.0, 1.0, 1.0))
	_shape(img, origin, s, func(p: Vector2) -> float: return _circle_sdf(p, Vector2(0.5, 0.53), 0.17), NAVY,
			0.2, _around(Vector2(0.5, 0.53), Vector2(0.18, 0.18)))
	_capsule(img, origin, s, Vector2(0.38, 0.64), Vector2(0.62, 0.42), 0.022, SILVER, METAL_POLISHED)
	_capsule(img, origin, s, Vector2(0.62, 0.64), Vector2(0.38, 0.42), 0.022, SILVER, METAL_POLISHED)
	_shape(img, origin, s, func(p: Vector2) -> float: return _ellipse_sdf(p, Vector2(0.5, 0.3), Vector2(0.15, 0.065)),
			CAP_NAVY, 0.2, _around(Vector2(0.5, 0.3), Vector2(0.16, 0.075)))
	_shape(img, origin, s, func(p: Vector2) -> float: return _ellipse_sdf(p, Vector2(0.5, 0.365), Vector2(0.14, 0.028)),
			VISOR, 0.2, _around(Vector2(0.5, 0.365), Vector2(0.15, 0.035)))
	for i: int in 5:
		var x: float = 0.34 + 0.07 * float(i)
		_capsule(img, origin, s, Vector2(x, 0.8), Vector2(x + 0.035, 0.8), 0.014, NAVY_DARK, 0.3)


# --- signed distances (normalized 0..1 region coordinates, y down) -----------------------------------

static func _patch_sdf(p: Vector2) -> float:
	# Rounded top box unioned with a circle at the bottom = police shoulder-patch shield.
	var box: float = _round_box_sdf(p, Vector2(0.5, 0.36), Vector2(0.4, 0.3), 0.12)
	var bottom: float = _circle_sdf(p, Vector2(0.5, 0.56), 0.4)
	return minf(box, bottom)


static func _badge_sdf(p: Vector2, center: Vector2, radius: float) -> float:
	var box: float = _round_box_sdf(p, center + Vector2(0.0, -radius * 0.25), Vector2(radius * 0.92, radius * 0.7),
			radius * 0.25)
	var bottom: float = _circle_sdf(p, center + Vector2(0.0, radius * 0.12), radius * 0.86)
	return minf(box, bottom)


static func _circle_sdf(p: Vector2, center: Vector2, radius: float) -> float:
	return p.distance_to(center) - radius


static func _ellipse_sdf(p: Vector2, center: Vector2, radii: Vector2) -> float:
	var q: Vector2 = (p - center) / radii
	return (q.length() - 1.0) * minf(radii.x, radii.y)


static func _round_box_sdf(p: Vector2, center: Vector2, half: Vector2, radius: float) -> float:
	var q: Vector2 = (p - center).abs() - half + Vector2(radius, radius)
	return Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - radius


static func _segment_sdf(p: Vector2, a: Vector2, b: Vector2, radius: float) -> float:
	var pa: Vector2 = p - a
	var ba: Vector2 = b - a
	var h: float = clampf(pa.dot(ba) / maxf(ba.length_squared(), 0.000001), 0.0, 1.0)
	return (pa - ba * h).length() - radius


static func _capsule(img: Image, origin: Vector2, s: float, a: Vector2, b: Vector2, radius: float, color: Color,
		metal: float) -> void:
	var box: Rect2 = Rect2(a, Vector2.ZERO).expand(b).grow(radius)
	_shape(img, origin, s, func(p: Vector2) -> float: return _segment_sdf(p, a, b, radius), color, metal, box)


## Paints every pixel inside [param box] (normalized region coordinates) whose distance is below zero, with one
## pixel of anti-aliasing.
static func _shape(img: Image, origin: Vector2, s: float, sdf: Callable, color: Color, metal: float,
		box: Rect2) -> void:
	var px: float = 1.0 / s
	var x0: int = clampi(int(floorf((box.position.x - px) * s)), 0, HALF_PX)
	var y0: int = clampi(int(floorf((box.position.y - px) * s)), 0, HALF_PX)
	var x1: int = clampi(int(ceilf((box.end.x + px) * s)), 0, HALF_PX)
	var y1: int = clampi(int(ceilf((box.end.y + px) * s)), 0, HALF_PX)
	for y: int in range(y0, y1):
		for x: int in range(x0, x1):
			var p: Vector2 = Vector2((float(x) + 0.5) * px, (float(y) + 0.5) * px)
			var d: float = sdf.call(p)
			if d > px:
				continue
			var cover: float = clampf(0.5 - d / px, 0.0, 1.0)
			var ix: int = int(origin.x) + x
			var iy: int = int(origin.y) + y
			var old: Color = img.get_pixel(ix, iy)
			img.set_pixel(ix, iy, old.lerp(Color(color.r, color.g, color.b, metal), cover))


static func _around(center: Vector2, half: Vector2) -> Rect2:
	return Rect2(center - half, half * 2.0)
