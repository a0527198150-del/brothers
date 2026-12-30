class_name GearCatalog
extends RefCounted
## Every GearItemData by id (loaded once, on first use). The id list is explicit, so it also works in an
## exported game (no folder listing).

const DIR: String = "res://data/weapons/"
const HANDS: StringName = &"hands"
const PLASTIC_CUFFS: StringName = &"plastic_cuffs"
const HANDCUFFS: StringName = &"handcuffs"
const BATON: StringName = &"baton"
const SPRAY: StringName = &"pepper_spray"
const TASER: StringName = &"taser"
const PISTOL: StringName = &"service_pistol"
const RUBBER_RIFLE: StringName = &"rubber_rifle"
const SHOTGUN: StringName = &"shotgun"
const RIFLE: StringName = &"special_rifle"
const SMOKE: StringName = &"smoke_grenade"
const STUN: StringName = &"stun_grenade"
const SPIKES: StringName = &"spike_strip"
const BINOCULARS: StringName = &"binoculars"
const OLD_BINOCULARS: StringName = &"old_binoculars"
const CAMERA: StringName = &"evidence_camera"
const FORENSIC_BASIC: StringName = &"forensic_kit_basic"
const FORENSIC_ADVANCED: StringName = &"forensic_kit_advanced"
const FLASHLIGHT: StringName = &"flashlight"
const SHIELD: StringName = &"riot_shield"
const RAM: StringName = &"battering_ram"
const LOCKPICK: StringName = &"lockpick_kit"
const DRONE: StringName = &"drone"
const VEST_1: StringName = &"vest_1"
const VEST_2: StringName = &"vest_2"
const VEST_3: StringName = &"vest_3_helmet"
const RADIO_UPGRADE: StringName = &"radio_upgrade"
const FIRST_AID: StringName = &"first_aid_kit"
const WEAPON_LIGHT: StringName = &"weapon_light"
const RED_DOT: StringName = &"red_dot_sight"
const EXTENDED_MAGAZINE: StringName = &"extended_magazine"

const IDS: Array[StringName] = [
	HANDS, PLASTIC_CUFFS, HANDCUFFS, BATON, FLASHLIGHT, SPRAY, TASER, PISTOL, RUBBER_RIFLE, SHOTGUN, RIFLE,
	SMOKE, STUN, SPIKES, BINOCULARS, OLD_BINOCULARS, CAMERA, FORENSIC_BASIC, FORENSIC_ADVANCED, SHIELD, RAM,
	LOCKPICK, DRONE, VEST_1, VEST_2, VEST_3, RADIO_UPGRADE, FIRST_AID, WEAPON_LIGHT, RED_DOT, EXTENDED_MAGAZINE,
]
const VESTS: Array[StringName] = [VEST_3, VEST_2, VEST_1]

static var _items: Dictionary = {}


## The item with [param id], or null.
static func get_item(id: StringName) -> GearItemData:
	if not _items.has(id):
		if not IDS.has(id):
			return null
		_items[id] = load(DIR + String(id) + ".tres") as GearItemData
	return _items[id] as GearItemData


## All items in table order.
static func get_all() -> Array[GearItemData]:
	var out: Array[GearItemData] = []
	for id: StringName in IDS:
		var item: GearItemData = get_item(id)
		if item != null:
			out.append(item)
	return out
