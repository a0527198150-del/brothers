class_name PeopleLooks
extends RefCounted
## Looks of the men the station knows by name and who are not on the street: Mayor Franklin, Commander Graves,
## prosecutor Davies, father Shimon, Buddy, Shalom, Jimmy, coach Gavriel (partB §1).


static func mayor() -> HumanLook:
	var look: HumanLook = _suit(Color(0.13, 0.16, 0.26), 1.74, 0.75)
	look.hair_color = Color(0.72, 0.72, 0.72)
	look.hair_style = HumanLook.Hair.SHORT
	look.beard = HumanLook.Beard.MUSTACHE
	look.skin_tone = HumanLook.SKIN_TONES[3]
	return look


static func graves() -> HumanLook:
	var look: HumanLook = HumanLook.police_officer()
	look.height_m = 1.86
	look.build = 0.45
	look.hair_color = Color(0.62, 0.63, 0.66)
	look.beard = HumanLook.Beard.NONE
	look.insignia_rank = 17
	look.rank_stripes = 0
	look.gold_trim = true
	look.gold_hat = true
	look.medals = PackedColorArray([Color(0.6, 0.1, 0.12), Color(0.15, 0.3, 0.62), Color(0.85, 0.7, 0.2), Color(0.2, 0.5, 0.3)])
	return look


static func davies() -> HumanLook:
	var look: HumanLook = _suit(Color(0.24, 0.24, 0.27), 1.79, 0.3)
	look.hair_style = HumanLook.Hair.BALD
	look.beard = HumanLook.Beard.STUBBLE
	look.glasses_color = Color(0.12, 0.12, 0.14)
	return look


static func father() -> HumanLook:
	var look: HumanLook = HumanLook.new()
	look.outfit = HumanLook.Outfit.CIVILIAN
	look.height_m = 1.77
	look.build = 0.55
	look.hair_color = Color(0.78, 0.78, 0.77)
	look.beard = HumanLook.Beard.SHORT
	look.shirt_color = Color(0.84, 0.86, 0.9)
	look.has_jacket = true
	look.jacket_color = Color(0.32, 0.25, 0.19)
	look.pants_color = Color(0.22, 0.22, 0.24)
	look.hat = HumanLook.Hat.FLAT_CAP
	look.hat_color = Color(0.3, 0.27, 0.23)
	return look


static func buddy() -> HumanLook:
	var look: HumanLook = HumanLook.new()
	look.outfit = HumanLook.Outfit.CIVILIAN
	look.height_m = 1.72
	look.build = 0.85
	look.shirt_color = Color(0.2, 0.32, 0.5)
	look.pants_color = Color(0.17, 0.26, 0.42)
	look.hat = HumanLook.Hat.BALL_CAP
	look.hat_color = Color(0.65, 0.14, 0.12)
	look.beard = HumanLook.Beard.MUSTACHE
	return look


static func shalom() -> HumanLook:
	var look: HumanLook = HumanLook.police_officer()
	look.hat = HumanLook.Hat.NONE
	look.build = 0.6
	look.beard = HumanLook.Beard.SHORT
	look.glasses_color = Color(0.2, 0.2, 0.22)
	return look


static func jimmy() -> HumanLook:
	var look: HumanLook = HumanLook.new()
	look.outfit = HumanLook.Outfit.CIVILIAN
	look.height_m = 1.66
	look.build = 0.2
	look.has_jacket = true
	look.long_coat = true
	look.jacket_color = Color(0.3, 0.28, 0.24)
	look.shirt_color = Color(0.36, 0.37, 0.34)
	look.pants_color = Color(0.2, 0.19, 0.18)
	look.hat = HumanLook.Hat.FLAT_CAP
	look.hat_color = Color(0.24, 0.22, 0.2)
	look.beard = HumanLook.Beard.STUBBLE
	return look


static func gavriel() -> HumanLook:
	var look: HumanLook = HumanLook.new()
	look.outfit = HumanLook.Outfit.CIVILIAN
	look.height_m = 1.9
	look.build = 0.6
	look.has_jacket = true
	look.jacket_color = Color(0.12, 0.3, 0.55)
	look.shirt_color = Color(0.93, 0.93, 0.93)
	look.pants_color = Color(0.12, 0.13, 0.17)
	look.shoes_color = Color(0.9, 0.9, 0.92)
	look.hat = HumanLook.Hat.BALL_CAP
	look.hat_color = Color(0.12, 0.3, 0.55)
	return look


## Hair colours of the named table: black, brown, blond, grey, white, red.
const HAIR: Dictionary = {"k": Color(0.06, 0.05, 0.05), "b": Color(0.26, 0.16, 0.09), "y": Color(0.72, 0.55, 0.3), "g": Color(0.5, 0.5, 0.51), "w": Color(0.86, 0.86, 0.84), "r": Color(0.5, 0.21, 0.09)}
## Men of the cases (partB §2 and §5): height, build, skin 0-5, hair colour, hair style, beard, shirt, jacket ("" = none),
## trousers, hat, glasses.
const NAMED: Dictionary = {
	&"snake": [1.79, 0.35, 1, "k", "SHORT", "STUBBLE", "#1d1f24", "#23412e", "#1b1c20", "NONE", false], &"baron": [1.75, 0.95, 0, "w", "SHORT", "MUSTACHE", "#f0eee8", "#5b5f66", "#4b4f56", "NONE", true],
	&"captain": [1.86, 0.8, 1, "g", "SHORT", "SHORT", "#e9edf2", "#16294d", "#141c2e", "NONE", false], &"fox": [1.83, 0.3, 0, "g", "SHORT", "NONE", "#f4f3f1", "#7d2f22", "#2a2a30", "NONE", false],
	&"eddie": [1.68, 0.75, 0, "r", "CURLY", "NONE", "#b98f2b", "", "#33415c", "BALL_CAP", false], &"marcus": [1.84, 0.55, 2, "k", "BUZZ", "SHORT", "#e4e1da", "#3b2a22", "#1f2126", "NONE", false],
	&"franco": [1.72, 1.0, 1, "k", "BALD", "MUSTACHE", "#8c2f3d", "#6b5a3e", "#2f2a26", "NONE", true], &"kobalsky": [1.9, 0.95, 0, "b", "BUZZ", "SHORT", "#c8643a", "", "#3a4350", "KNIT_CAP", false],
	&"brenner": [1.7, 0.4, 0, "g", "BALD", "NONE", "#b9c4cf", "#47525c", "#33383f", "NONE", true], &"finch": [1.71, 0.2, 0, "b", "SHORT", "NONE", "#f2f2ef", "#4a4d57", "#35373e", "NONE", true],
	&"dan": [1.77, 0.8, 1, "r", "SHORT", "SHORT", "#d9cdb4", "#33505a", "#2b2e33", "FLAT_CAP", false], &"wells": [1.75, 0.3, 1, "b", "SHORT", "NONE", "#e8eef4", "#2f5a4a", "#2c3036", "NONE", true],
	&"holm": [1.88, 0.6, 0, "y", "SHORT", "SHORT", "#dfe5ea", "#22365a", "#1c2230", "NONE", false], &"malone": [1.95, 1.0, 1, "k", "BUZZ", "STUBBLE", "#54707e", "", "#2d3338", "KNIT_CAP", false],
	&"kruger": [1.8, 0.35, 0, "g", "SHORT", "NONE", "#f3f3f0", "#2b2d33", "#25272c", "NONE", false], &"coleman": [1.82, 0.7, 1, "b", "SHORT", "NONE", "#f1f4ef", "#2e6b4a", "#23362c", "NONE", false],
	&"reed": [1.76, 0.25, 2, "k", "CURLY", "NONE", "#2f6fa8", "#1f2126", "#26282e", "NONE", false], &"stone": [1.73, 0.65, 0, "w", "BALD", "NONE", "#eef0f3", "#3c4250", "#31353f", "NONE", true],
	&"hale": [1.81, 0.3, 0, "k", "SHORT", "NONE", "#f5f5f3", "#1d1f27", "#1a1b21", "NONE", true], &"turbo": [1.78, 0.35, 2, "y", "CURLY", "STUBBLE", "#e2e2e2", "#b3261e", "#22242a", "NONE", false],
	&"green": [1.69, 0.2, 0, "r", "CURLY", "NONE", "#7fae4d", "#5c6166", "#39414f", "NONE", true], &"price": [1.79, 0.4, 1, "b", "SHORT", "NONE", "#24304f", "", "#1b2030", "NONE", false],
}


## The look of a man of the case files (interrogations, board photos). Unknown ids get a man drawn from the id.
static func named(id: StringName) -> HumanLook:
	if id in [&"shadow", &"graves"]:
		return graves()
	if not NAMED.has(id):
		return BookingLooks.get_look_for_seed(absi(hash(String(id))) % 100000)
	var row: Array = NAMED[id]
	var look: HumanLook = HumanLook.new()
	look.outfit = HumanLook.Outfit.CIVILIAN
	look.height_m = row[0]
	look.build = row[1]
	look.skin_tone = HumanLook.SKIN_TONES[clampi(row[2], 0, HumanLook.SKIN_TONES.size() - 1)]
	look.hair_color = HAIR[row[3]]
	look.hair_style = HumanLook.Hair[row[4]]
	look.beard = HumanLook.Beard[row[5]]
	look.shirt_color = Color(str(row[6]))
	look.has_jacket = str(row[7]) != ""
	if look.has_jacket:
		look.jacket_color = Color(str(row[7]))
	look.pants_color = Color(str(row[8]))
	look.hat = HumanLook.Hat[row[9]]
	look.hat_color = Color(str(row[8])).lightened(0.12)
	if row[10]:
		look.glasses_color = Color(0.13, 0.13, 0.15)
	if id == &"price":
		look.outfit = HumanLook.Outfit.POLICE
		look.insignia_rank = 12
		look.rank_stripes = 0
	return look


static func _suit(color: Color, height: float, build: float) -> HumanLook:
	var look: HumanLook = HumanLook.new()
	look.outfit = HumanLook.Outfit.CIVILIAN
	look.height_m = height
	look.build = build
	look.has_jacket = true
	look.jacket_color = color
	look.pants_color = color.darkened(0.12)
	look.shirt_color = Color(0.94, 0.94, 0.95)
	return look


## Look of a message sender (tablet), or null when he has none.
static func for_sender(sender: StringName) -> HumanLook:
	match sender:
		&"mayor", &"city":
			return mayor()
		&"graves":
			return graves()
		&"davies":
			return davies()
		&"father":
			return father()
		&"buddy":
			return buddy()
		&"shalom", &"watch":
			return shalom()
		&"jimmy":
			return jimmy()
		&"gavriel":
			return gavriel()
		&"rafi":
			return HumanLook.partner_rafi()
		&"meir":
			return HumanLook.partner_meir()
	return null
