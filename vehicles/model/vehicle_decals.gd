class_name VehicleDecals
extends RefCounted
## The one texture of all vehicles (assets/vehicles/vehicle_decals.png, 1024 x 1024): plate digits and letters,
## the police badge, the plate background and every text painted on a car. Drawn by
## vehicles/tools/draw_vehicle_decals.gd from the strings CAR_DECAL_* (real fonts, so the Hebrew is right).
## Text strips are white shapes on transparent; the part's own colour tints them.

const ATLAS_PATH: String = "res://assets/vehicles/vehicle_decals.png"
const SIZE: float = 1024.0
const GLYPH: Vector2 = Vector2(48.0, 96.0)
const GLYPHS_PER_ROW: int = 21
## Digits, hyphen, then the letters used on plates (index in PLATE_LETTERS).
const HYPHEN_INDEX: int = 10
const FIRST_LETTER_INDEX: int = 11
const PLATE_LETTERS: String = "אבגדהוזחטיכלמנסעפצקרשת"
const BADGE_RECT: Rect2 = Rect2(0.0, 192.0, 256.0, 256.0)
const PLATE_RECT: Rect2 = Rect2(256.0, 192.0, 512.0, 128.0)
const STRIP: Vector2 = Vector2(512.0, 64.0)
const STRIPS_Y: float = 448.0
const TEXTS: Array[StringName] = [&"force", &"police", &"city", &"k9", &"pursuit", &"prisoners", &"command", &"hq",
		&"special", &"taxi", &"ambulance", &"fire", &"bus", &"flour", &"fish", &"money", &"tow", &"garbage"]
## More texts in half-width strips on the right of the plate background.
const SMALL_TEXTS: Array[StringName] = [&"parcel", &"cartons", &"guard", &"movers"]
const SMALL_STRIP: Vector2 = Vector2(256.0, 64.0)


## Pixel rectangle of the text [param id].
static func text_pixels(id: StringName) -> Rect2:
	var k: int = TEXTS.find(id)
	if k >= 0:
		return Rect2(Vector2(float(k % 2) * STRIP.x, STRIPS_Y + float(k / 2) * STRIP.y), STRIP)
	k = maxi(SMALL_TEXTS.find(id), 0)
	return Rect2(Vector2(768.0, 192.0 + float(k) * SMALL_STRIP.y), SMALL_STRIP)


## Atlas rectangle (0..1) of a text, the badge (&"badge") or a pixel rectangle.
static func uv(id: StringName) -> Rect2:
	var px: Rect2 = BADGE_RECT if id == &"badge" else text_pixels(id)
	return Rect2(px.position / SIZE, px.size / SIZE)


## Width / height of a text strip.
static func aspect(id: StringName) -> float:
	var px: Rect2 = text_pixels(id)
	return px.size.x / px.size.y


## Letter index of a plate like "482-ק17" (0 when unknown).
static func letter_index(letter: String) -> int:
	return maxi(PLATE_LETTERS.find(letter), 0)


## Shader values of a plate text "482-ק17": (first number, letter index, second number).
static func plate_values(plate: String) -> Vector3:
	var parts: PackedStringArray = plate.split("-")
	if parts.size() != 2 or parts[1].length() < 2:
		return Vector3(float(absi(plate.hash()) % 900 + 100), float(absi(plate.hash() / 7) % PLATE_LETTERS.length()),
				float(absi(plate.hash() / 131) % 90 + 10))
	return Vector3(float(parts[0].to_int()), float(letter_index(parts[1].substr(0, 1))),
			float(parts[1].substr(1).to_int()))


## Letters that cannot be mistaken for a digit on a plate.
const CLEAR_LETTERS: String = "אבגדהחטכלמנסעפצקרשת"


## A plate of the plan's format (three digits, a letter, two digits): "482-ק17".
static func make_plate(rng: RandomNumberGenerator) -> String:
	return "%d-%s%02d" % [rng.randi_range(100, 999), CLEAR_LETTERS[rng.randi_range(0, CLEAR_LETTERS.length() - 1)],
			rng.randi_range(10, 99)]
