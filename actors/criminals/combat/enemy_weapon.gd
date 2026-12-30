class_name EnemyWeapon
extends RefCounted
## Weapons of suspects as numbers (partE §1.6): model in the hand, damage, rhythm, magazine. One static table, the
## suspect only keeps an id. Suspects never carry police gear home: what they drop becomes evidence.

const PISTOL: StringName = &"pistol"
const SHOTGUN: StringName = &"shotgun"
const RIFLE: StringName = &"rifle"
const CLUB: StringName = &"club"
const NONE: StringName = &""

const TABLE: Dictionary = {
	PISTOL: {"model": &"pistol", "sound": &"pistol", "damage": 16.0, "range_m": 30.0, "interval_s": 0.42, "burst": 2,
			"magazine": 12, "spare": 2, "reload_s": 2.4, "reload_sound": &"reload_pistol", "long": false, "flash": 1.0},
	SHOTGUN: {"model": &"shotgun", "sound": &"shotgun", "damage": 30.0, "range_m": 16.0, "interval_s": 1.1, "burst": 1,
			"magazine": 5, "spare": 2, "reload_s": 3.4, "reload_sound": &"shell_in", "long": true, "flash": 1.7},
	RIFLE: {"model": &"rifle", "sound": &"rifle", "damage": 13.0, "range_m": 45.0, "interval_s": 0.13, "burst": 3,
			"magazine": 24, "spare": 2, "reload_s": 2.8, "reload_sound": &"reload_rifle", "long": true, "flash": 1.2},
}


static func has_gun(id: StringName) -> bool:
	return TABLE.has(id)


static func get_number(id: StringName, key: String, fallback: float = 0.0) -> float:
	return float((TABLE.get(id, {}) as Dictionary).get(key, fallback))


static func get_name_of(id: StringName, key: String) -> StringName:
	return (TABLE.get(id, {}) as Dictionary).get(key, &"") as StringName


static func is_long(id: StringName) -> bool:
	return bool((TABLE.get(id, {}) as Dictionary).get("long", false))
