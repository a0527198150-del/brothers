class_name PlayerWardrobe
extends RefCounted
## What the player wears and where he lives (partD §8 "כסף אישי"). Clothes come from EconomySystem purchases;
## apply_to_look() turns the choice into the 3D look, with the insignia of the rank.

signal changed

const DATA_PATH: String = "res://data/station/wardrobe.json"
const SLOT_UNIFORM: StringName = &"uniform"
const SLOT_HAT: StringName = &"hat"
const SLOT_GLASSES: StringName = &"glasses"
const SLOT_WATCH: StringName = &"watch"
const SLOTS: Array[StringName] = [SLOT_UNIFORM, SLOT_HAT, SLOT_GLASSES, SLOT_WATCH]
const TABLES: Dictionary = {SLOT_UNIFORM: "uniforms", SLOT_HAT: "hats", SLOT_GLASSES: "glasses", SLOT_WATCH: "watches"}
const NONE: StringName = &""
const DEFAULT_UNIFORM: StringName = &"day_uniform"
const DEFAULT_HOME: StringName = &"field_bed"
const HOME_ORDER: Array[StringName] = [&"field_bed", &"studio_apartment", &"city_apartment", &"hill_house"]

var worn: Dictionary = {SLOT_UNIFORM: DEFAULT_UNIFORM, SLOT_HAT: NONE, SLOT_GLASSES: NONE, SLOT_WATCH: NONE}
var _data: Dictionary = {}


func _init() -> void:
	_data = StationData.read(DATA_PATH)


## Slot of a clothing item (&"" = it is not something to wear).
func get_slot(item_id: StringName) -> StringName:
	for slot: StringName in SLOTS:
		if StationData.dict(_data[TABLES[slot]]).has(String(item_id)):
			return slot
	return NONE


## Everything that can be worn in [param slot], in table order.
func get_items(slot: StringName) -> Array[StringName]:
	return StationData.names(StationData.dict(_data[TABLES[slot]]).keys())


func is_worn(item_id: StringName) -> bool:
	return worn.values().has(item_id)


## True when the item is in the closet (the day uniform always is).
func has_item(item_id: StringName) -> bool:
	return item_id == DEFAULT_UNIFORM or EconomySystem.owns(item_id)


## Puts an owned item on. Hats, glasses and watches come off when chosen again.
func wear(item_id: StringName) -> bool:
	var slot: StringName = get_slot(item_id)
	if slot == NONE or not has_item(item_id):
		return false
	if worn[slot] == item_id:
		if slot == SLOT_UNIFORM:
			return false
		worn[slot] = NONE
	else:
		worn[slot] = item_id
	changed.emit()
	return true


## The best home the player owns.
func get_home() -> StringName:
	var home: StringName = DEFAULT_HOME
	for id: StringName in HOME_ORDER:
		if EconomySystem.owns(id):
			home = id
	return home


## {"energy": how full energy gets after a night, "mood", "cars": parking places}.
func get_home_effects() -> Dictionary:
	return StationData.dict(StationData.dict(_data["housing"]).get(String(get_home()), {}))


## Places for private cars.
func get_private_parking() -> int:
	return StationData.i(get_home_effects().get("cars", 0))


## True while the clothes hide that he is a policeman (casual clothes).
func is_plain_clothes() -> bool:
	return worn[SLOT_UNIFORM] == &"casual_clothes"


## True when rain does not slow the player (raincoat).
func is_rain_proof() -> bool:
	return worn[SLOT_UNIFORM] == &"raincoat"


## True with reflective stripes (drivers see him sooner at a roadblock).
func is_reflective() -> bool:
	return worn[SLOT_UNIFORM] == &"night_patrol_uniform"


## Writes the clothes and the insignia of [param rank] into [param look].
func apply_to_look(look: HumanLook, rank: int) -> void:
	var row: Dictionary = StationData.dict(StationData.dict(_data["uniforms"]).get(String(worn[SLOT_UNIFORM]), {}))
	look.outfit = HumanLook.Outfit.POLICE
	match str(row.get("outfit", "")):
		"civilian":
			look.outfit = HumanLook.Outfit.CIVILIAN
		"leather":
			look.outfit = HumanLook.Outfit.POLICE
	var police: bool = look.outfit == HumanLook.Outfit.POLICE
	# Every colour is set each time: the look keeps nothing of what he wore before.
	var day_shirt: Color = HumanLook.CADET_SHIRT if rank <= 1 else HumanLook.POLICE_NAVY
	look.shirt_color = Color(str(row["shirt"])) if row.has("shirt") else day_shirt
	look.pants_color = Color(str(row["pants"])) if row.has("pants") else HumanLook.POLICE_TROUSERS
	look.hat_color = HumanLook.POLICE_NAVY
	look.has_jacket = StationData.b(row.get("has_jacket", false))
	if row.has("jacket"):
		look.jacket_color = Color(str(row["jacket"]))
	look.long_coat = StationData.b(row.get("coat", false))
	look.gold_trim = StationData.b(row.get("gold_trim", false))
	look.reflective = StationData.b(row.get("reflective", false))
	look.insignia_rank = rank if police else 0
	look.rank_stripes = 0
	look.hat = _hat_of(row, rank)
	if look.hat == HumanLook.Hat.KNIT_CAP:
		look.hat_color = Color(0.09, 0.11, 0.17)
	look.gold_hat = worn[SLOT_HAT] == &"hat_dress" or StationData.b(row.get("gold_trim", false))
	look.glasses_color = Color(str(StationData.dict(_data["glasses"])[String(worn[SLOT_GLASSES])])) if worn[SLOT_GLASSES] != NONE else Color.TRANSPARENT
	look.sunglasses = worn[SLOT_GLASSES] == &"sunglasses"
	look.watch_color = Color(str(StationData.dict(_data["watches"])[String(worn[SLOT_WATCH])])) if worn[SLOT_WATCH] != NONE else Color.TRANSPARENT


func _hat_of(row: Dictionary, _rank: int) -> HumanLook.Hat:
	var kind: String = str(row.get("hat", "police"))
	if worn[SLOT_HAT] != NONE:
		kind = str(StationData.dict(_data["hats"])[String(worn[SLOT_HAT])])
	match kind:
		"none":
			return HumanLook.Hat.NONE
		"knit":
			return HumanLook.Hat.KNIT_CAP
	return HumanLook.Hat.POLICE_CAP


func get_state() -> Dictionary:
	var saved: Dictionary = {}
	for slot: StringName in SLOTS:
		saved[String(slot)] = String(worn[slot])
	return {"worn": saved}


func apply_state(state: Dictionary) -> void:
	var saved: Dictionary = StationData.dict(state.get("worn", {}))
	for slot: StringName in SLOTS:
		var item: StringName = StringName(str(saved.get(String(slot), "")))
		worn[slot] = item if item == NONE or get_slot(item) == slot else NONE
	if worn[SLOT_UNIFORM] == NONE:
		worn[SLOT_UNIFORM] = DEFAULT_UNIFORM
	changed.emit()
