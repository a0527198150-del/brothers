class_name CharacterCatalog
extends RefCounted
## Every person of the missions by id: name (strings.csv key), subtitle colour kind, voice pitch and look. Read from all
## *.json files of res://data/characters/ (people.json; an area may add its own file). An entry with "base" is a type
## (guard, resident, snake_man ...): every person made from it looks different, by the seed of his cast id.
## Men and boys only; age "boy" makes him a kid everywhere (never a target, only by day).

const DIR: String = "res://data/characters/"
const BASE_BOY: String = "boy"

static var _entries: Dictionary = {}


## True when the id is known.
static func has(character_id: StringName) -> bool:
	return get_entry(character_id).size() > 0


## All ids.
static func get_ids() -> Array[StringName]:
	_load()
	var ids: Array[StringName] = []
	ids.assign(_entries.keys())
	return ids


## Raw entry, {} when unknown.
static func get_entry(character_id: StringName) -> Dictionary:
	_load()
	return _entries.get(character_id, {}) as Dictionary


## Name key ("" when unknown).
static func get_name_key(character_id: StringName) -> String:
	return str(get_entry(character_id).get("name_key", ""))


## True for boys.
static func is_boy(character_id: StringName) -> bool:
	var entry: Dictionary = get_entry(character_id)
	return str(entry.get("base", "")) == BASE_BOY or str((entry.get("look", {}) as Dictionary).get("age", "")) == BASE_BOY


## The look. seed_text makes people of the same type different (use the cast id).
static func make_look(character_id: StringName, seed_text: String = "") -> HumanLook:
	match character_id:
		&"rafi":
			return HumanLook.partner_rafi()
		&"meir":
			return HumanLook.partner_meir()
	var entry: Dictionary = get_entry(character_id)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(String(character_id) + "|" + seed_text)
	var look: HumanLook = null
	match str(entry.get("base", "")):
		"boy":
			look = HumanLook.random_boy(rng)
		"suspect":
			look = HumanLook.random_suspect(rng)
		"police":
			look = HumanLook.police_officer(rng)
		"civilian":
			look = HumanLook.random_civilian(rng)
		_:
			look = HumanLook.police_officer() if str((entry.get("look", {}) as Dictionary).get("outfit", "")) == "police" \
					else _plain_look()
	_apply(look, entry.get("look", {}) as Dictionary)
	return look


## A plain man; a named character's own fields come on top.
static func _plain_look() -> HumanLook:
	var look: HumanLook = HumanLook.new()
	look.shoes_color = Color(0.12, 0.1, 0.09)
	return look


static func _apply(look: HumanLook, fields: Dictionary) -> void:
	for key: Variant in fields.keys():
		var value: Variant = fields[key]
		match str(key):
			"age":
				look.age = HumanLook.Age.BOY if str(value) == BASE_BOY else HumanLook.Age.ADULT
			"height":
				look.height_m = float(value)
			"build":
				look.build = float(value)
			"skin":
				look.skin_tone = HumanLook.SKIN_TONES[clampi(int(value), 0, HumanLook.SKIN_TONES.size() - 1)]
			"hair":
				look.hair_style = (["short", "buzz", "curly", "bald"].find(str(value))) as HumanLook.Hair
			"hair_color":
				look.hair_color = Color.html(str(value))
			"beard":
				look.beard = (["none", "stubble", "short", "mustache"].find(str(value))) as HumanLook.Beard
			"shirt":
				look.shirt_color = Color.html(str(value))
			"pants":
				look.pants_color = Color.html(str(value))
			"shoes":
				look.shoes_color = Color.html(str(value))
			"long_sleeves":
				look.long_sleeves = bool(value)
			"jacket":
				look.has_jacket = not str(value).is_empty()
				if look.has_jacket:
					look.jacket_color = Color.html(str(value))
			"hat":
				look.hat = (["none", "police_cap", "flat_cap", "knit_cap", "ball_cap"].find(str(value))) as HumanLook.Hat
			"hat_color":
				look.hat_color = Color.html(str(value))


## Adds every person who is not a radio unit yet to RadioSystem's speakers (name and colour of the subtitles).
static func add_speakers(unit_info: Dictionary) -> void:
	_load()
	for character_id: StringName in _entries.keys():
		if unit_info.has(character_id):
			continue
		var entry: Dictionary = _entries[character_id]
		unit_info[character_id] = {"call_sign_key": "", "name_key": str(entry["name_key"]),
			"kind": StringName(str(entry.get("kind", "civilian"))), "pitch": float(entry.get("pitch", 1.0)), "radio_unit": false}


static func _load() -> void:
	if not _entries.is_empty():
		return
	for file_name: String in ResourceLoader.list_directory(DIR):
		if not file_name.ends_with(".json"):
			continue
		var json: JSON = load(DIR + file_name) as JSON
		if json == null or not (json.data is Dictionary):
			push_error("CharacterCatalog: cannot read %s" % file_name)
			continue
		var table: Dictionary = (json.data as Dictionary).get("characters", {}) as Dictionary
		for key: Variant in table.keys():
			_entries[StringName(str(key))] = table[key]
