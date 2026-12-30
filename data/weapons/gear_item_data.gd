class_name GearItemData
extends Resource
## One piece of police gear or one weapon (docs/plan/partE-systems.md §7.2). Everything about how it behaves
## lives here; the rank, the price and "handed out / bought" live in EconomySystem's equipment table under
## the same [member item_id] (get_rank_required(), get_price()). Files: res://data/weapons/<item_id>.tres,
## made by tools/data/build_gear_data.py (edit the table there or the .tres by hand).

const KIND_HANDS: StringName = &"hands"
const KIND_RESTRAINT: StringName = &"restraint"
const KIND_MELEE: StringName = &"melee"
const KIND_SPRAY: StringName = &"spray"
const KIND_TASER: StringName = &"taser"
const KIND_FIREARM: StringName = &"firearm"
const KIND_GRENADE: StringName = &"grenade"
const KIND_SHIELD: StringName = &"shield"
const KIND_VEST: StringName = &"vest"
const KIND_TOOL: StringName = &"tool"
const KIND_OBSERVE: StringName = &"observe"
const KIND_EVIDENCE: StringName = &"evidence"
const KIND_MEDICAL: StringName = &"medical"
const KIND_RADIO: StringName = &"radio"
const KIND_UPGRADE: StringName = &"upgrade"

const SLOT_BELT: StringName = &"belt"
const SLOT_HAND: StringName = &"hand"
const SLOT_VEST: StringName = &"vest"
## Always with him (no slot): torch, camera, cuffs on the belt loop, kits, upgrades.
const SLOT_FREE: StringName = &"free"

const MODE_SINGLE: StringName = &"single"
const MODE_BURST: StringName = &"burst"
const MODE_SHELL: StringName = &"shell"
const MODE_RUBBER: StringName = &"rubber"

## Same id as the EconomySystem item (e.g. &"service_pistol").
@export var item_id: StringName = &""
@export var name_key: String = ""
@export var kind: StringName = KIND_TOOL
@export var slot: StringName = SLOT_FREE
## Place in the gear wheel, non-lethal first (partE §7.1); -1 = not in the wheel.
@export var wheel_order: int = -1
## Number key (1 hands, 2 baton, 3 taser, 4 pistol); 0 = none.
@export var quick_slot: int = 0
@export var non_lethal: bool = true
## Model id for GearModelBuilder (&"" = nothing in the hand).
@export var model_id: StringName = &""
## A firearm or weapon civilians would see (undercover clothes hide it, partC 1.6).
@export var visible_weapon: bool = false

@export_group("Ammunition")
@export var magazine_size: int = 0
## Magazines on the belt, the one in the weapon not counted... it is: "3 magazines" = three in all.
@export var magazines_max: int = 0
## Loose rounds carried for a tube (shotgun shells, rubber rounds), the tube included.
@export var rounds_max: int = 0
## Uses of a consumable (spray 5, forensic kit 10, first-aid kit 3); 0 = no limit.
@export var uses_max: int = 0
## EconomySystem item paid when the locker refills it (&"" = refilled for free).
@export var ammo_item: StringName = &""
## Rounds one paid ammo item gives (a magazine = 1 magazine, a box = 6 shells).
@export var ammo_pack: int = 1

@export_group("Shot")
@export var modes: Array[StringName] = []
@export var range_m: float = 0.0
@export var max_range_m: float = 0.0
## Damage multiplier at the muzzle (falls to 1 at range_m) and at max_range_m.
@export var near_mult: float = 1.0
@export var far_mult: float = 1.0
@export var pellets: int = 1
@export var burst_rounds: int = 1
@export var fire_interval_s: float = 0.3
@export var stun_s: float = 0.0
## Suppression added to an enemy a round passes near (partE §1.5).
@export var suppression: float = 18.0
## How far the shot is heard (guards, crowd).
@export var noise_m: float = 60.0

@export_group("Handling")
@export var aim_fov_deg: float = 60.0
@export var recoil_deg: float = 0.0
@export var recoil_recover_s: float = 0.3
@export var sway_mult: float = 1.0
@export var spread_deg: float = 0.25
@export var hold_s: float = 0.0

@export_group("Reload")
@export var reload_tactical_s: float = 0.0
@export var reload_fast_s: float = 0.0
@export var reload_empty_s: float = 0.0
@export var reload_round_s: float = 0.0

@export_group("Effect")
## Vest: share of body damage taken off (0.3 / 0.45 / 0.6).
@export var damage_reduction: float = 0.0
## Vest: damage points it can soak before it must be changed.
@export var vest_capacity: float = 0.0
@export var speed_mult: float = 1.0
@export var extra_belt_slots: int = 0
@export var extra_magazines: int = 0
@export var radius_m: float = 0.0
@export var duration_s: float = 0.0
@export var morale: int = 0
@export var zoom_min: float = 1.0
@export var zoom_max: float = 1.0
## Upgrades: the weapon it fits (&"service_pistol") and its magazine size.
@export var fits_item: StringName = &""

@export_group("Sound")
@export var sound_fire: StringName = &""
@export var sound_reload: StringName = &""


## Lowest rank that may carry it (EconomySystem); 1 for things the shop does not list.
func get_rank_required() -> int:
	var row: ShopItemData = _shop_row()
	return row.rank_required if row != null else 1


## Price in dollars (0 = handed out), -1 when the shop does not list it.
func get_price() -> int:
	var row: ShopItemData = _shop_row()
	return row.price if row != null else -1


## True when it is handed out by rank / mission instead of bought.
func is_given() -> bool:
	var row: ShopItemData = _shop_row()
	return row == null or row.given


func is_firearm() -> bool:
	return kind == KIND_FIREARM


## A real bullet weapon (counts for "shot without danger"); rubber rounds and the taser do not.
func is_lethal_firearm() -> bool:
	return kind == KIND_FIREARM and not non_lethal


## Loaded round by round (shotgun, rubber-round gun).
func uses_tube() -> bool:
	return reload_round_s > 0.0


func _shop_row() -> ShopItemData:
	if not is_instance_valid(EconomySystem):
		return null
	return EconomySystem.get_item(item_id)
