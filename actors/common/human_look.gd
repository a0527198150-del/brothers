class_name HumanLook
extends Resource
## Parameters of one procedural person (men and boys only – content rule).
## Presets: police_officer(), cadet(), partner_rafi(), partner_meir(), random_civilian(), random_suspect(),
## random_boy(). Colours are visual data, not gameplay numbers.

enum Age { ADULT, BOY }
enum Outfit { POLICE, CADET, CIVILIAN, DETECTIVE, LEATHER_COAT }
enum Hat { NONE, POLICE_CAP, FLAT_CAP, KNIT_CAP, BALL_CAP }
enum Hair { SHORT, BUZZ, CURLY, BALD }
enum Beard { NONE, STUBBLE, SHORT, MUSTACHE }

const ADULT_HEIGHT_MIN_M: float = 1.66
const ADULT_HEIGHT_MAX_M: float = 1.92
const BOY_HEIGHT_MIN_M: float = 1.36
const BOY_HEIGHT_MAX_M: float = 1.58

const POLICE_NAVY: Color = Color(0.13, 0.2, 0.42)
const POLICE_TROUSERS: Color = Color(0.09, 0.12, 0.26)
const CADET_SHIRT: Color = Color(0.62, 0.74, 0.88)
const SHOE_BLACK: Color = Color(0.05, 0.05, 0.055)
const DETECTIVE_GREY: Color = Color(0.42, 0.43, 0.45)
const LEATHER_BLACK: Color = Color(0.09, 0.08, 0.075)

const SKIN_TONES: Array[Color] = [Color(0.96, 0.80, 0.67), Color(0.90, 0.72, 0.58), Color(0.82, 0.63, 0.48),
		Color(0.70, 0.52, 0.38), Color(0.55, 0.39, 0.27), Color(0.42, 0.29, 0.20)]
const HAIR_COLORS: Array[Color] = [Color(0.07, 0.06, 0.05), Color(0.16, 0.11, 0.07), Color(0.30, 0.20, 0.11),
		Color(0.48, 0.33, 0.18), Color(0.55, 0.53, 0.50), Color(0.78, 0.62, 0.38)]
const SHIRT_COLORS: Array[Color] = [Color(0.85, 0.86, 0.88), Color(0.30, 0.45, 0.62), Color(0.55, 0.20, 0.18),
		Color(0.22, 0.40, 0.25), Color(0.75, 0.62, 0.35), Color(0.35, 0.35, 0.38), Color(0.92, 0.90, 0.82),
		Color(0.20, 0.27, 0.45)]
const PANTS_COLORS: Array[Color] = [Color(0.16, 0.22, 0.36), Color(0.12, 0.12, 0.13), Color(0.45, 0.40, 0.30),
		Color(0.30, 0.30, 0.32), Color(0.24, 0.20, 0.16)]
const SUSPECT_COLORS: Array[Color] = [Color(0.16, 0.16, 0.18), Color(0.28, 0.24, 0.20), Color(0.22, 0.26, 0.24),
		Color(0.35, 0.12, 0.10)]
const JACKET_COLORS: Array[Color] = [Color(0.18, 0.18, 0.20), Color(0.30, 0.26, 0.20), Color(0.20, 0.26, 0.20)]

@export var age: Age = Age.ADULT
@export_range(1.2, 2.05) var height_m: float = 1.78
## 0 = thin, 1 = heavy.
@export_range(0.0, 1.0) var build: float = 0.5
@export var skin_tone: Color = Color(0.90, 0.72, 0.58)
@export var hair_style: Hair = Hair.SHORT
@export var hair_color: Color = Color(0.1, 0.07, 0.05)
@export var beard: Beard = Beard.NONE
@export var outfit: Outfit = Outfit.CIVILIAN
@export var shirt_color: Color = Color(0.85, 0.86, 0.88)
@export var long_sleeves: bool = true
@export var pants_color: Color = Color(0.16, 0.22, 0.36)
@export var jacket_color: Color = Color(0.18, 0.18, 0.2)
@export var has_jacket: bool = false
@export var shoes_color: Color = SHOE_BLACK
@export var hat: Hat = Hat.NONE
@export var hat_color: Color = Color(0.2, 0.2, 0.22)
## Silver stripes on the shoulder boards (police ranks 2–4: one to three).
@export_range(0, 3) var rank_stripes: int = 1
## Rank whose insignia the shoulder boards show (0 = the plain [member rank_stripes] of other officers).
@export_range(0, 20) var insignia_rank: int = 0
## The jacket reaches the knees (raincoat, winter coat, commander's coat).
@export var long_coat: bool = false
## Gold cuffs and buttons (dress uniform), a gold band and peak on the cap, reflective stripes (night patrol).
@export var gold_trim: bool = false
@export var gold_hat: bool = false
@export var reflective: bool = false
## Colour of the glasses' frame and of the watch (transparent = none); sunglasses have dark lenses.
@export var glasses_color: Color = Color.TRANSPARENT
@export var sunglasses: bool = false
@export var watch_color: Color = Color.TRANSPARENT
## Colours of the medals on the right chest.
@export var medals: PackedColorArray = PackedColorArray()


## True for the police uniform family (badge, belt, shoulder patches).
func is_police() -> bool:
	return outfit == Outfit.POLICE or outfit == Outfit.CADET or outfit == Outfit.DETECTIVE \
			or outfit == Outfit.LEATHER_COAT


## Text key that is the same for two looks that make the same mesh (used to share meshes).
func get_signature() -> String:
	var extras: String = "%d%d%d%d%d%d|%s|%s|%s" % [insignia_rank, int(long_coat), int(gold_trim), int(gold_hat), int(reflective), int(sunglasses),
			glasses_color.to_html(), watch_color.to_html(), str(medals)]
	return extras + "|%d|%.2f|%.2f|%s|%d|%s|%d|%d|%s|%s|%s|%s|%s|%s|%s|%d|%s|%d|%d" % [age, height_m, build,
			skin_tone.to_html(false), hair_style, hair_color.to_html(false), beard, outfit,
			shirt_color.to_html(false), str(long_sleeves), pants_color.to_html(false),
			jacket_color.to_html(false), str(has_jacket), shoes_color.to_html(false), str(hat), rank_stripes,
			hat_color.to_html(false), 0, 0]


## A patrol officer: dark blue uniform, peaked cap, silver badge, shoulder patches.
static func police_officer(rng: RandomNumberGenerator = null) -> HumanLook:
	var look: HumanLook = HumanLook.new()
	look.outfit = Outfit.POLICE
	look.shirt_color = POLICE_NAVY
	look.pants_color = POLICE_TROUSERS
	look.hat = Hat.POLICE_CAP
	look.hat_color = POLICE_NAVY
	look.long_sleeves = true
	look.height_m = 1.8
	look.build = 0.5
	look.skin_tone = SKIN_TONES[1]
	look.hair_color = HAIR_COLORS[1]
	if rng != null:
		look.height_m = rng.randf_range(1.72, 1.88)
		look.build = rng.randf_range(0.35, 0.7)
		look.skin_tone = SKIN_TONES[rng.randi_range(0, SKIN_TONES.size() - 1)]
		look.hair_color = HAIR_COLORS[rng.randi_range(0, 3)]
		look.beard = rng.randi_range(0, Beard.size() - 1) as Beard
	return look


## Rank 1 (cadet): light blue shirt, blue trousers, no cap (partB uniform table).
static func cadet() -> HumanLook:
	var look: HumanLook = police_officer()
	look.outfit = Outfit.CADET
	look.shirt_color = CADET_SHIRT
	look.hat = Hat.NONE
	look.rank_stripes = 0
	return look


## Partner Rafi (detective): grey jacket over the uniform, no cap.
static func partner_rafi() -> HumanLook:
	var look: HumanLook = police_officer()
	look.outfit = Outfit.DETECTIVE
	look.jacket_color = DETECTIVE_GREY
	look.has_jacket = true
	look.hat = Hat.NONE
	look.height_m = 1.76
	look.build = 0.35
	look.skin_tone = SKIN_TONES[2]
	look.hair_color = HAIR_COLORS[0]
	look.hair_style = Hair.CURLY
	look.beard = Beard.STUBBLE
	return look


## Partner Meir ("the tank"): black leather coat over the uniform, big build.
static func partner_meir() -> HumanLook:
	var look: HumanLook = police_officer()
	look.outfit = Outfit.LEATHER_COAT
	look.jacket_color = LEATHER_BLACK
	look.has_jacket = true
	look.hat = Hat.NONE
	look.height_m = 1.88
	look.build = 0.95
	look.skin_tone = SKIN_TONES[1]
	look.hair_style = Hair.BUZZ
	look.hair_color = HAIR_COLORS[2]
	look.beard = Beard.SHORT
	return look


## An adult man in everyday clothes.
static func random_civilian(rng: RandomNumberGenerator) -> HumanLook:
	var look: HumanLook = HumanLook.new()
	look.outfit = Outfit.CIVILIAN
	look.height_m = rng.randf_range(ADULT_HEIGHT_MIN_M, ADULT_HEIGHT_MAX_M)
	look.build = rng.randf_range(0.15, 0.95)
	look.skin_tone = SKIN_TONES[rng.randi_range(0, SKIN_TONES.size() - 1)]
	look.hair_style = rng.randi_range(0, Hair.size() - 1) as Hair
	look.hair_color = HAIR_COLORS[rng.randi_range(0, HAIR_COLORS.size() - 1)]
	look.beard = rng.randi_range(0, Beard.size() - 1) as Beard
	look.shirt_color = SHIRT_COLORS[rng.randi_range(0, SHIRT_COLORS.size() - 1)]
	look.long_sleeves = rng.randf() < 0.5
	look.pants_color = PANTS_COLORS[rng.randi_range(0, PANTS_COLORS.size() - 1)]
	look.has_jacket = rng.randf() < 0.3
	look.jacket_color = JACKET_COLORS[rng.randi_range(0, JACKET_COLORS.size() - 1)]
	look.shoes_color = Color(0.12, 0.1, 0.09) if rng.randf() < 0.6 else Color(0.8, 0.8, 0.82)
	var hat_roll: float = rng.randf()
	look.hat = Hat.NONE if hat_roll < 0.6 else (Hat.FLAT_CAP if hat_roll < 0.8 else Hat.BALL_CAP)
	look.hat_color = PANTS_COLORS[rng.randi_range(0, PANTS_COLORS.size() - 1)]
	return look


## A suspect: darker everyday clothes, often a knit cap or a ball cap.
static func random_suspect(rng: RandomNumberGenerator) -> HumanLook:
	var look: HumanLook = random_civilian(rng)
	look.shirt_color = SUSPECT_COLORS[rng.randi_range(0, SUSPECT_COLORS.size() - 1)]
	look.pants_color = PANTS_COLORS[rng.randi_range(0, 1)]
	look.long_sleeves = true
	look.hat = Hat.KNIT_CAP if rng.randf() < 0.5 else Hat.BALL_CAP
	look.hat_color = Color(0.12, 0.12, 0.13)
	return look


## A boy of 10–13 (never a target of force – content rule).
static func random_boy(rng: RandomNumberGenerator) -> HumanLook:
	var look: HumanLook = random_civilian(rng)
	look.age = Age.BOY
	look.height_m = rng.randf_range(BOY_HEIGHT_MIN_M, BOY_HEIGHT_MAX_M)
	look.build = rng.randf_range(0.15, 0.5)
	look.beard = Beard.NONE
	look.hair_style = Hair.SHORT if rng.randf() < 0.6 else Hair.CURLY
	look.hair_color = HAIR_COLORS[rng.randi_range(0, 3)]
	look.has_jacket = false
	look.hat = Hat.NONE if rng.randf() < 0.7 else Hat.BALL_CAP
	return look
