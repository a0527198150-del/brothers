class_name TrunkStock
extends RefCounted
## What lies in the boot of a police car (partE §7.3): four pistol magazines, two spike strips, one first-aid kit.
## Filled again at the station from the locker ("fill everything": magazines are paid, the rest is free) while the car
## stands near. Kept in GameState flag "trunk_stock" by the car's name.

const FLAG: StringName = &"trunk_stock"
const MAGAZINES: StringName = &"boot_magazines"
const SPIKES: StringName = &"boot_spikes"
const MEDKIT: StringName = &"boot_medkit"
const PARTS: Array[StringName] = [MAGAZINES, SPIKES, MEDKIT]
const FULL: Dictionary = {MAGAZINES: 4, SPIKES: 2, MEDKIT: 1}
const ICONS: Dictionary = {MAGAZINES: &"magazine", SPIKES: &"spikes", MEDKIT: &"medkit"}
const NAME_KEYS: Dictionary = {MAGAZINES: "SHOP_PISTOL_MAGAZINE", SPIKES: "SHOP_SPIKE_STRIP", MEDKIT: "GEAR_FIRST_AID_KIT"}
const STATION_RADIUS_M: float = 60.0

var car_name: String = ""


static func of(car: Node3D) -> TrunkStock:
	var stock: TrunkStock = TrunkStock.new()
	stock.car_name = String(car.name) if car != null else "car"
	return stock


func get_count(part: StringName) -> int:
	return int(_state().get(String(part), int(FULL[part])))


## Moves one [param part] onto the officer. False = none left, or he has no place / no right to it.
func take(part: StringName, loadout: PlayerLoadout) -> bool:
	if get_count(part) <= 0:
		return false
	match part:
		MAGAZINES:
			if not loadout.has_item(GearCatalog.PISTOL) or not loadout.add_magazine(GearCatalog.PISTOL, loadout.get_magazine_size(GearCatalog.PISTOL)):
				return false
		SPIKES:
			var item: GearItemData = GearCatalog.get_item(GearCatalog.SPIKES)
			if not loadout.is_unlocked(GearCatalog.SPIKES) or loadout.get_uses(GearCatalog.SPIKES) >= item.uses_max:
				return false
			loadout.add_uses(GearCatalog.SPIKES, 1)
		MEDKIT:
			if loadout.get_uses(GearCatalog.FIRST_AID) >= GearCatalog.get_item(GearCatalog.FIRST_AID).uses_max:
				return false
			loadout.add_uses(GearCatalog.FIRST_AID, 1)
	set_count(part, get_count(part) - 1)
	CombatBus.get_bus().gear_refilled.emit(&"trunk")
	return true


func missing_magazines() -> int:
	return int(FULL[MAGAZINES]) - get_count(MAGAZINES)


func is_full() -> bool:
	for part: StringName in PARTS:
		if get_count(part) < int(FULL[part]):
			return false
	return true


func _state() -> Dictionary:
	var all: Variant = GameState.flags.get(FLAG, {})
	return (all as Dictionary).get(car_name, {}) as Dictionary if all is Dictionary else {}


## Sets how many [param part] lie there.
func set_count(part: StringName, count: int) -> void:
	var all: Dictionary = (GameState.flags.get(FLAG, {}) as Dictionary).duplicate(true) if GameState.flags.get(FLAG, {}) is Dictionary else {}
	var mine: Dictionary = all.get(car_name, {}) as Dictionary
	mine[String(part)] = count
	all[car_name] = mine
	GameState.set_flag(FLAG, all)


# --- at the station -----------------------------------------------------------------------------------------------

static func _near(player: Node3D) -> Array[TrunkStock]:
	var out: Array[TrunkStock] = []
	for node: Node in player.get_tree().get_nodes_in_group(&"police_vehicle"):
		var car: Node3D = node as Node3D
		if car != null and car.global_position.distance_to(player.global_position) <= STATION_RADIUS_M:
			out.append(of(car))
	return out


static func get_refill_cost_near(player: Node3D) -> int:
	var cost: int = 0
	if player.get("loadout") == null or not (player.get("loadout") as PlayerLoadout).is_unlocked(GearCatalog.PISTOL):
		return 0
	for stock: TrunkStock in _near(player):
		cost += stock.missing_magazines() * maxi(EconomySystem.get_price(GearCatalog.get_item(GearCatalog.PISTOL).ammo_item), 0)
	return cost


static func needs_refill_near(player: Node3D) -> bool:
	for stock: TrunkStock in _near(player):
		if not stock.is_full():
			return true
	return false


## Fills the boots of the cars at the station; returns the dollars paid for magazines.
static func refill_near(player: Node3D, _loadout: PlayerLoadout) -> int:
	var paid: int = 0
	var price: int = maxi(EconomySystem.get_price(GearCatalog.get_item(GearCatalog.PISTOL).ammo_item), 0)
	for stock: TrunkStock in _near(player):
		while stock.missing_magazines() > 0:
			if price > 0 and not EconomySystem.pay_expense(EconomySystem.WALLET_STATION, price, &"ammunition"):
				break
			paid += price
			stock.set_count(MAGAZINES, stock.get_count(MAGAZINES) + 1)
		stock.set_count(SPIKES, int(FULL[SPIKES]))
		stock.set_count(MEDKIT, int(FULL[MEDKIT]))
	return paid
