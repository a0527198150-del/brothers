class_name BandageIcon
extends RefCounted
## The small white bandage icon over a "wounded and out of action" suspect (partE §2.2: white, not red).
## Drawn once in code (an Image) and shared by every suspect.

const SIZE: int = 32
static var _texture: ImageTexture = null


## The shared icon texture (a white rounded plaster on a dark outline).
static func get_texture() -> ImageTexture:
	if _texture != null:
		return _texture
	var image: Image = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var outline: Color = Color(0.15, 0.18, 0.22, 0.85)
	var white: Color = Color(0.97, 0.97, 0.95, 1.0)
	var pad: Color = Color(0.82, 0.84, 0.86, 1.0)
	for y: int in SIZE:
		for x: int in SIZE:
			var p: Vector2 = Vector2(x + 0.5, y + 0.5) - Vector2(SIZE, SIZE) * 0.5
			var r: Vector2 = p.rotated(deg_to_rad(-35.0))
			var inside_band: bool = absf(r.x) <= 13.0 and absf(r.y) <= 5.0
			var inside_outline: bool = absf(r.x) <= 14.5 and absf(r.y) <= 6.5
			if inside_band:
				image.set_pixel(x, y, pad if absf(r.x) <= 4.0 else white)
			elif inside_outline:
				image.set_pixel(x, y, outline)
	_texture = ImageTexture.create_from_image(image)
	return _texture
