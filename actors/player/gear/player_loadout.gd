class_name PlayerLoadout
extends Node
## What the officer carries (partE §7.1-7.3, CLAUDE.md §7.4-7.5). An item is his when the rank allows it and it was
## handed out (EconomySystem "given" + its mission) or bought; a mission may lend one for its own time. The belt has
## 4 places (pistol, taser, spray, cuffs), the hands 2 (long gun, shield, ram); vests 2 and 3 add a place. Every
## magazine is kept by itself, also a half empty one. Refills: the armory (paid from the station fund), the boot of
## a police car (small stock), a partner's ammunition box. Saved in GameState flag "player_loadout".
##
## Missions:   player.loadout.grant_temporary(&"stun_grenade", 2)      # taken back when the mission ends
##             player.loadout.set_weapons_allowed(false)               # hands only
##             player.loadout.set_undercover(true)                     # nothing a civilian would notice

signal changed
signal current_changed(item_id: StringName)
signal ammo_changed(item_id: StringName)
## A short line for the HUD (tr key).
signal note(text_key: String)
signal weapons_allowed_changed(allowed: bool)
signal undercover_changed(on: bool)

const FLAG: StringName = &"player_loadout"
const BELT_SLOTS: int = 4
const HAND_SLOTS: int = 2
## Taken by himself, in this order, while a place is free.
const AUTO_BELT: Array[StringName] = [GearCatalog.HANDCUFFS, GearCatalog.TASER, GearCatalog.PISTOL, GearCatalog.SPRAY]
const AUTO_HAND: Array[StringName] = [GearCatalog.RUBBER_RIFLE, GearCatalog.SHOTGUN, GearCatalog.RIFLE, GearCatalog.SHIELD, GearCatalog.RAM]
const ALWAYS: Array[StringName] = [GearCatalog.HANDS, GearCatalog.FIRST_AID]
const PARTNER_GIVES_TIES_M: float = 40.0
const STATE_VERSION: int = 1

var belt: Array[StringName] = []
var hand: Array[StringName] = []
var vest: StringName = &""
var vest_condition: float = 0.0
## What he holds now.
var current: StringName = GearCatalog.HANDS
var previous: StringName = GearCatalog.HANDS
## Rounds in the weapon, the other magazines (each by itself), loose rounds for tubes.
var loaded: Dictionary = {}
var spare: Dictionary = {}
var loose: Dictionary = {}
## Uses left of consumables.
var uses: Dictionary = {}
## Chosen mode / ammunition of a weapon (GearItemData.MODE_*).
var modes: Dictionary = {}
var temporary: Dictionary = {}
var weapons_allowed: bool = true
var undercover: bool = false
## Items the player put back in the locker on purpose (not taken again by themselves).
var left_in_locker: Array[StringName] = []
## Off in tests that use their own list.
var auto_save: bool = true

var _issued: Dictionary = {}
var _owner: Node3D = null
var _before_undercover: StringName = GearCatalog.HANDS


func _ready() -> void:
	_owner = get_parent() as Node3D
	if is_instance_valid(RankSystem):
		RankSystem.rank_up.connect(_on_rank_up)
	if is_instance_valid(EconomySystem):
		EconomySystem.purchase_made.connect(_on_purchase)
	if is_instance_valid(MissionManager):
		MissionManager.mission_completed.connect(_on_mission_completed)
		MissionManager.mission_failed.connect(_on_mission_failed)
	load_state()
	refresh()


# --- what he may have ------------------------------------------------------------------------------------

## True when he may carry [param id] now: lent by a mission, or rank + handed out / bought.
func is_unlocked(id: StringName) -> bool:
	if ALWAYS.has(id) or temporary.has(id):
		return true
	if id == GearCatalog.OLD_BINOCULARS:
		return false
	var item: GearItemData = GearCatalog.get_item(id)
	if item == null:
		return false
	var row: ShopItemData = EconomySystem.get_item(id)
	if row == null:
		return true
	if row.required_mission != &"" and not MissionManager.is_completed(row.required_mission):
		return false
	if RankSystem.rank < row.rank_required:
		return false
	return row.given or EconomySystem.owns(id)


## True when he has it on him (or it needs no place) and may use it.
func has_item(id: StringName) -> bool:
	if temporary.has(id):
		return true
	var item: GearItemData = GearCatalog.get_item(id)
	if item == null or not is_unlocked(id):
		return false
	match item.slot:
		GearItemData.SLOT_BELT:
			return belt.has(id)
		GearItemData.SLOT_HAND:
			return hand.has(id)
		GearItemData.SLOT_VEST:
			return vest == id
	if item.kind == GearItemData.KIND_GRENADE or id == GearCatalog.SPIKES:
		return get_uses(id) > 0
	return true


## The forensic kit he uses (advanced when he has it), or &"".
func get_forensic_kit() -> StringName:
	for id: StringName in [GearCatalog.FORENSIC_ADVANCED, GearCatalog.FORENSIC_BASIC]:
		if has_item(id):
			return id
	return &""


func get_binoculars() -> StringName:
	for id: StringName in [GearCatalog.BINOCULARS, GearCatalog.OLD_BINOCULARS]:
		if has_item(id):
			return id
	return &""


func get_belt_slots() -> int:
	var data: GearItemData = GearCatalog.get_item(vest) if vest != &"" else null
	return BELT_SLOTS + (data.extra_belt_slots if data != null else 0)


func get_hand_slots() -> int:
	return HAND_SLOTS


## Puts [param id] on (from the locker or the boot). False when there is no place or no right to it.
func take(id: StringName) -> bool:
	var item: GearItemData = GearCatalog.get_item(id)
	if item == null or not is_unlocked(id):
		return false
	match item.slot:
		GearItemData.SLOT_BELT:
			if belt.has(id):
				return true
			if belt.size() >= get_belt_slots():
				return false
			belt.append(id)
		GearItemData.SLOT_HAND:
			if hand.has(id):
				return true
			if hand.size() >= get_hand_slots():
				return false
			hand.append(id)
		GearItemData.SLOT_VEST:
			vest = id
			vest_condition = item.vest_capacity
	left_in_locker.erase(id)
	_first_issue(item)
	_after_change()
	return true


## Leaves [param id] in the locker.
func put_back(id: StringName) -> void:
	belt.erase(id)
	hand.erase(id)
	if vest == id:
		vest = &""
		vest_condition = 0.0
		while belt.size() > get_belt_slots():
			belt.remove_at(belt.size() - 1)
	if not left_in_locker.has(id):
		left_in_locker.append(id)
	if current == id:
		equip(GearCatalog.HANDS)
	_after_change()


## Hands out what is new (rank, purchase, mission): given and bought things go on while a place is free.
func refresh() -> void:
	for id: StringName in GearCatalog.VESTS:
		if is_unlocked(id) and not left_in_locker.has(id):
			if vest != id:
				vest = id
				vest_condition = GearCatalog.get_item(id).vest_capacity
			break
	for id: StringName in AUTO_BELT:
		if is_unlocked(id) and not belt.has(id) and not left_in_locker.has(id) and belt.size() < get_belt_slots():
			belt.append(id)
	for id: StringName in AUTO_HAND:
		if is_unlocked(id) and not hand.has(id) and not left_in_locker.has(id) and hand.size() < get_hand_slots():
			hand.append(id)
	for id: StringName in GearCatalog.IDS:
		if is_unlocked(id):
			_first_issue(GearCatalog.get_item(id))
	for slot_list: Array[StringName] in [belt, hand]:
		for id: StringName in slot_list.duplicate():
			if not is_unlocked(id):
				slot_list.erase(id)
	if not has_item(current):
		equip(GearCatalog.HANDS)
	_after_change()


# --- missions -------------------------------------------------------------------------------------------------

## Lends [param id] for the running mission (before its rank, canon §3). [param amount] = magazines or uses
## (-1 = the usual full amount). Taken back by itself when the mission ends.
func grant_temporary(id: StringName, amount: int = -1) -> bool:
	var item: GearItemData = GearCatalog.get_item(id)
	if item == null:
		push_warning("PlayerLoadout: unknown gear %s" % id)
		return false
	temporary[id] = true
	if item.uses_max > 0:
		uses[id] = maxi(get_uses(id), amount if amount >= 0 else item.uses_max)
	elif item.uses_tube():
		loaded[id] = item.magazine_size
		loose[id] = maxi(int(loose.get(id, 0)), (amount if amount >= 0 else item.rounds_max) - item.magazine_size)
	elif item.magazine_size > 0:
		_fill_magazines(item, amount if amount >= 0 else get_magazine_limit(id))
	if item.slot == GearItemData.SLOT_VEST:
		vest = id
		vest_condition = item.vest_capacity
	changed.emit()
	return true


func revoke_temporary(id: StringName) -> void:
	if not temporary.has(id):
		return
	temporary.erase(id)
	if not is_unlocked(id):
		uses.erase(id)
		if vest == id:
			vest = &""
	if current == id and not has_item(id):
		equip(GearCatalog.HANDS)
	refresh()


func clear_temporary() -> void:
	for id: Variant in temporary.keys():
		revoke_temporary(id as StringName)


## False = hands only (a talk, a ceremony, a place without weapons). Everything else is hidden from the wheel.
func set_weapons_allowed(allowed: bool) -> void:
	if weapons_allowed == allowed:
		return
	weapons_allowed = allowed
	if not allowed and _is_weapon(current):
		equip(GearCatalog.HANDS)
	weapons_allowed_changed.emit(allowed)


## Civilian clothes: no visible weapon; drawing one is possible only in danger and ends the disguise.
func set_undercover(on: bool) -> void:
	if undercover == on:
		return
	undercover = on
	if on:
		_before_undercover = current
		if _is_visible_weapon(current):
			equip(GearCatalog.HANDS)
	undercover_changed.emit(on)
	changed.emit()


# --- holding ------------------------------------------------------------------------------------------------

## Takes [param id] in the hand. False (with a HUD note) when he may not.
func equip(id: StringName) -> bool:
	if id != GearCatalog.HANDS:
		if not has_item(id):
			return false
		if not weapons_allowed and _is_weapon(id):
			note.emit("COMBAT_NOTE_NOT_ALLOWED")
			return false
		if undercover and _is_visible_weapon(id):
			var at: Vector3 = _owner.global_position if _owner != null and _owner.is_inside_tree() else Vector3.ZERO
			if not CombatState.is_in_danger(at):
				note.emit("COMBAT_NOTE_UNDERCOVER")
				return false
			set_undercover(false)
	if id == current:
		return true
	previous = current
	current = id
	current_changed.emit(id)
	CombatBus.get_bus().gear_changed.emit(id)
	return true


## Next / previous of hands, baton, taser, pistol (mouse wheel, d-pad right).
func cycle(direction: int) -> StringName:
	var quick: Array[StringName] = []
	for id: StringName in GearCatalog.IDS:
		var item: GearItemData = GearCatalog.get_item(id)
		if item.quick_slot > 0 and has_item(id) and (weapons_allowed or not _is_weapon(id)):
			quick.append(id)
	quick.sort_custom(func(a: StringName, b: StringName) -> bool: return GearCatalog.get_item(a).quick_slot < GearCatalog.get_item(b).quick_slot)
	if quick.is_empty():
		return current
	var index: int = quick.find(current)
	index = 0 if index < 0 else posmod(index + direction, quick.size())
	equip(quick[index])
	return current


## Everything for the gear wheel, non-lethal first.
func get_wheel_items() -> Array[GearItemData]:
	var out: Array[GearItemData] = []
	for item: GearItemData in GearCatalog.get_all():
		if item.wheel_order < 0 or not has_item(item.item_id):
			continue
		if _is_weapon(item.item_id) and not weapons_allowed:
			continue
		out.append(item)
	out.sort_custom(func(a: GearItemData, b: GearItemData) -> bool: return a.wheel_order < b.wheel_order)
	return out


func get_current_item() -> GearItemData:
	return GearCatalog.get_item(current)


# --- ammunition ----------------------------------------------------------------------------------------------

func get_loaded(id: StringName) -> int:
	return int(loaded.get(id, 0))


func get_magazine_size(id: StringName) -> int:
	var item: GearItemData = GearCatalog.get_item(id)
	if item == null:
		return 0
	if id == GearCatalog.PISTOL and is_unlocked(GearCatalog.EXTENDED_MAGAZINE):
		return GearCatalog.get_item(GearCatalog.EXTENDED_MAGAZINE).magazine_size
	return item.magazine_size


## Magazines he can carry (3, with vest 2 / 3 one more; taser and rifle as in the table).
func get_magazine_limit(id: StringName) -> int:
	var item: GearItemData = GearCatalog.get_item(id)
	if item == null:
		return 0
	var extra: int = 0
	if id == GearCatalog.PISTOL and vest != &"":
		extra = GearCatalog.get_item(vest).extra_magazines
	return item.magazines_max + extra


## The other magazines, fullest first.
func get_spares(id: StringName) -> Array:
	return spare.get(id, []) as Array


## Rounds he has besides the ones in the weapon.
func get_reserve(id: StringName) -> int:
	var item: GearItemData = GearCatalog.get_item(id)
	if item == null:
		return 0
	if item.uses_tube():
		return int(loose.get(id, 0))
	var total: int = 0
	for count: Variant in get_spares(id):
		total += int(count)
	return total


func has_ammo(id: StringName) -> bool:
	var item: GearItemData = GearCatalog.get_item(id)
	if item == null:
		return false
	if item.magazine_size > 0:
		return get_loaded(id) > 0
	if item.uses_max > 0:
		return get_uses(id) > 0
	return true


## Fires [param rounds] from the weapon; returns how many there were.
func consume_round(id: StringName, rounds: int = 1) -> int:
	var item: GearItemData = GearCatalog.get_item(id)
	if item == null:
		return 0
	if item.magazine_size <= 0:
		return 1 if item.uses_max <= 0 or consume_use(id) else 0
	var have: int = mini(get_loaded(id), rounds)
	loaded[id] = get_loaded(id) - have
	ammo_changed.emit(id)
	_store()
	return have


## Puts the fullest magazine in. [param drop_partial] = quick reload: the old one falls (returned: its rounds).
func swap_magazine(id: StringName, drop_partial: bool) -> int:
	var magazines: Array = get_spares(id)
	if magazines.is_empty():
		return -1
	magazines.sort()
	var best: int = int(magazines.pop_back())
	var old: int = get_loaded(id)
	if not drop_partial and old > 0:
		magazines.append(old)
	loaded[id] = best
	spare[id] = magazines
	ammo_changed.emit(id)
	_store()
	return old if drop_partial else 0


## One round into the tube. False when the tube is full or nothing is left.
func load_round(id: StringName) -> bool:
	var left: int = int(loose.get(id, 0))
	if left <= 0 or get_loaded(id) >= get_magazine_size(id):
		return false
	loose[id] = left - 1
	loaded[id] = get_loaded(id) + 1
	ammo_changed.emit(id)
	_store()
	return true


## A magazine picked up again (E on a dropped one).
func add_magazine(id: StringName, rounds: int) -> bool:
	var magazines: Array = get_spares(id)
	if rounds <= 0 or magazines.size() + 1 >= get_magazine_limit(id):
		return false
	magazines.append(mini(rounds, get_magazine_size(id)))
	spare[id] = magazines
	ammo_changed.emit(id)
	_store()
	return true


func get_uses(id: StringName) -> int:
	return int(uses.get(id, 0))


func consume_use(id: StringName) -> bool:
	if get_uses(id) <= 0:
		return false
	uses[id] = get_uses(id) - 1
	ammo_changed.emit(id)
	_store()
	return true


func add_uses(id: StringName, amount: int) -> void:
	var item: GearItemData = GearCatalog.get_item(id)
	if item == null:
		return
	uses[id] = mini(get_uses(id) + amount, maxi(item.uses_max, get_uses(id)))
	ammo_changed.emit(id)
	_store()


func use_forensic_kit() -> bool:
	var kit: StringName = get_forensic_kit()
	return kit != &"" and consume_use(kit)


## The mode a weapon is in (rifle: single / burst; shotgun: shells / rubber).
func get_mode(id: StringName) -> StringName:
	var item: GearItemData = GearCatalog.get_item(id)
	if item == null or item.modes.is_empty():
		return &""
	return modes.get(id, item.modes[0]) as StringName


## Next mode (choosing the weapon he already holds in the gear wheel).
func toggle_mode(id: StringName) -> StringName:
	var item: GearItemData = GearCatalog.get_item(id)
	if item == null or item.modes.size() < 2:
		return get_mode(id)
	var index: int = item.modes.find(get_mode(id))
	modes[id] = item.modes[(index + 1) % item.modes.size()]
	note.emit("GEAR_MODE_" + String(modes[id]).to_upper())
	changed.emit()
	return modes[id]


# --- cuffs -----------------------------------------------------------------------------------------------------

## True when he can cuff somebody now: steel cuffs (rank 2, no limit), a plastic tie, or a partner close by who
## hands him one (Rafi carries the ties in chapter 0).
func has_restraint() -> bool:
	return has_item(GearCatalog.HANDCUFFS) or get_uses(GearCatalog.PLASTIC_CUFFS) > 0 or _partner_near()


## Takes the restraint for one arrest; returns the item used (&"" = none).
func use_restraint() -> StringName:
	if has_item(GearCatalog.HANDCUFFS):
		return GearCatalog.HANDCUFFS
	if consume_use(GearCatalog.PLASTIC_CUFFS):
		return GearCatalog.PLASTIC_CUFFS
	return GearCatalog.PLASTIC_CUFFS if _partner_near() else &""


# --- refilling ------------------------------------------------------------------------------------------------

## Dollars a full refill from the armory costs now.
func get_refill_cost() -> int:
	var cost: int = 0
	for id: StringName in _carried_firearms():
		cost += _packs_missing(id) * maxi(EconomySystem.get_price(GearCatalog.get_item(id).ammo_item), 0)
	return cost


## Fills magazines, kits and the vest at the armory; ammunition is paid from the station fund (as far as the
## money goes). Returns the dollars paid.
func refill_at_armory() -> int:
	var paid: int = 0
	for id: StringName in _carried_firearms():
		var item: GearItemData = GearCatalog.get_item(id)
		var price: int = maxi(EconomySystem.get_price(item.ammo_item), 0)
		while _packs_missing(id) > 0:
			if price > 0 and not EconomySystem.pay_expense(EconomySystem.WALLET_STATION, price, &"ammunition"):
				note.emit("COMBAT_NOTE_NO_MONEY")
				break
			paid += price
			_add_pack(id)
	refill_free()
	CombatBus.get_bus().gear_refilled.emit(&"armory")
	return paid


## What costs nothing: taser cartridges, spray, kits, first aid, ties, a fresh vest.
func refill_free() -> void:
	for id: StringName in GearCatalog.IDS:
		var item: GearItemData = GearCatalog.get_item(id)
		if not is_unlocked(id) or item.kind == GearItemData.KIND_GRENADE or id == GearCatalog.SPIKES:
			continue
		if item.uses_max > 0:
			uses[id] = maxi(get_uses(id), item.uses_max)
		if item.kind == GearItemData.KIND_TASER:
			_fill_magazines(item, item.magazines_max)
	for id: StringName in [GearCatalog.SMOKE, GearCatalog.STUN, GearCatalog.SPIKES]:
		if is_unlocked(id):
			uses[id] = maxi(get_uses(id), mini(EconomySystem.get_owned_count(id) if id != GearCatalog.SPIKES else 2, GearCatalog.get_item(id).uses_max))
	if vest != &"":
		vest_condition = GearCatalog.get_item(vest).vest_capacity
	_after_change()


## Takes [param share] of the spare rounds away (hospital on hard: half of what he fired is not given back).
func lose_ammo(share: float) -> void:
	for id: StringName in _carried_firearms():
		if loose.has(id):
			loose[id] = int(float(int(loose[id])) * (1.0 - share))
		var counts: Array = get_spares(id).duplicate()
		var keep: int = ceili(float(counts.size()) * (1.0 - share))
		while counts.size() > keep:
			counts.remove_at(counts.size() - 1)
		if spare.has(id):
			spare[id] = counts
	_after_change()


## Something that costs nothing is not full (taser cartridges, spray, kits, vest).
func needs_free_refill() -> bool:
	for id: StringName in GearCatalog.IDS:
		var item: GearItemData = GearCatalog.get_item(id)
		if not is_unlocked(id) or item.kind == GearItemData.KIND_GRENADE:
			continue
		if item.uses_max > 0 and id != GearCatalog.SPIKES and get_uses(id) < item.uses_max:
			return true
		if item.kind == GearItemData.KIND_TASER and get_loaded(id) + get_spares(id).size() < item.magazines_max:
			return true
	return vest != &"" and vest_condition < GearCatalog.get_item(vest).vest_capacity - 0.5


## Grenades are used up: takes one from what the station owns.
func spend_owned(id: StringName) -> void:
	var owned: int = EconomySystem.get_owned_count(id)
	if owned > 0 and not temporary.has(id):
		EconomySystem.owned_items[String(id)] = owned - 1


## A partner's ammunition box in a raid: up to two loads for every firearm he carries. False = he had everything.
func take_ammo_box() -> bool:
	var took: bool = false
	for id: StringName in _carried_firearms():
		for i: int in 2:
			if _packs_missing(id) > 0:
				_add_pack(id)
				took = true
	if took:
		note.emit("COMBAT_NOTE_AMMO_BOX")
		_after_change()
	return took


# --- vest ------------------------------------------------------------------------------------------------------

func get_vest_reduction() -> float:
	return GearCatalog.get_item(vest).damage_reduction if vest != &"" else 0.0


func get_vest_ratio() -> float:
	if vest == &"":
		return 0.0
	return clampf(vest_condition / maxf(GearCatalog.get_item(vest).vest_capacity, 1.0), 0.0, 1.0)


## Speed factor of what he wears and holds (shield -30 %, vest 3 -5 %, ram -10 %).
func get_speed_factor() -> float:
	var factor: float = GearCatalog.get_item(vest).speed_mult if vest != &"" else 1.0
	var item: GearItemData = get_current_item()
	if item != null:
		factor *= item.speed_mult
	return factor


# --- saving ---------------------------------------------------------------------------------------------------

func to_state() -> Dictionary:
	var spares: Dictionary = {}
	for id: Variant in spare.keys():
		spares[str(id)] = (spare[id] as Array).duplicate()
	return {"version": STATE_VERSION, "belt": _strings(belt), "hand": _strings(hand), "vest": String(vest),
		"vest_condition": vest_condition, "loaded": _plain(loaded), "spare": spares, "loose": _plain(loose),
		"uses": _plain(uses), "modes": _plain(modes), "left": _strings(left_in_locker), "issued": _strings(_issued.keys())}


func apply_state(state: Dictionary) -> void:
	belt = _names(state.get("belt", []))
	hand = _names(state.get("hand", []))
	vest = StringName(str(state.get("vest", "")))
	vest_condition = float(state.get("vest_condition", 0.0))
	loaded = _counts(state.get("loaded", {}))
	loose = _counts(state.get("loose", {}))
	uses = _counts(state.get("uses", {}))
	spare.clear()
	var spares: Variant = state.get("spare", {})
	if spares is Dictionary:
		for id: Variant in (spares as Dictionary).keys():
			var counts: Array = []
			for count: Variant in (spares as Dictionary)[id] as Array:
				counts.append(int(count))
			spare[StringName(str(id))] = counts
	modes.clear()
	var saved_modes: Variant = state.get("modes", {})
	if saved_modes is Dictionary:
		for id: Variant in (saved_modes as Dictionary).keys():
			modes[StringName(str(id))] = StringName(str((saved_modes as Dictionary)[id]))
	left_in_locker = _names(state.get("left", []))
	_issued.clear()
	for id: StringName in _names(state.get("issued", [])):
		_issued[id] = true


func load_state() -> void:
	# The one plastic tie of mission 0.1 is on the belt from the first minute (canon §3).
	uses[GearCatalog.PLASTIC_CUFFS] = maxi(get_uses(GearCatalog.PLASTIC_CUFFS), 1)
	if not is_instance_valid(GameState):
		return
	var saved: Variant = GameState.flags.get(FLAG, null)
	if saved is Dictionary and not (saved as Dictionary).is_empty():
		apply_state(saved as Dictionary)


## Shows a HUD line (doors, traces and other gear nodes call it).
func notify(text_key: String) -> void:
	note.emit(text_key)


# --- internals ------------------------------------------------------------------------------------------------

func _first_issue(item: GearItemData) -> void:
	if item == null or _issued.has(item.item_id):
		return
	_issued[item.item_id] = true
	if item.kind == GearItemData.KIND_GRENADE:
		uses[item.item_id] = mini(EconomySystem.get_owned_count(item.item_id), item.uses_max)
	elif item.uses_max > 0:
		uses[item.item_id] = maxi(get_uses(item.item_id), item.uses_max)
	elif item.uses_tube():
		loaded[item.item_id] = item.magazine_size
		loose[item.item_id] = item.rounds_max - item.magazine_size
	elif item.magazine_size > 0:
		_fill_magazines(item, get_magazine_limit(item.item_id))


func _fill_magazines(item: GearItemData, count: int) -> void:
	var size: int = get_magazine_size(item.item_id)
	loaded[item.item_id] = size
	var others: Array = []
	for i: int in maxi(count - 1, 0):
		others.append(size)
	spare[item.item_id] = others


func _carried_firearms() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in GearCatalog.IDS:
		var item: GearItemData = GearCatalog.get_item(id)
		if item.kind == GearItemData.KIND_FIREARM and has_item(id):
			out.append(id)
	return out


## Paid packs (magazines / boxes) missing to be full.
func _packs_missing(id: StringName) -> int:
	var item: GearItemData = GearCatalog.get_item(id)
	if item.uses_tube():
		var missing: int = item.rounds_max - get_loaded(id) - int(loose.get(id, 0))
		return ceili(float(maxi(missing, 0)) / float(maxi(item.ammo_pack, 1)))
	var size: int = get_magazine_size(id)
	var have: int = get_loaded(id)
	for count: Variant in get_spares(id):
		have += int(count)
	var wanted: int = get_magazine_limit(id) * size
	return ceili(float(maxi(wanted - have, 0)) / float(maxi(size, 1)))


func _add_pack(id: StringName) -> void:
	var item: GearItemData = GearCatalog.get_item(id)
	if item.uses_tube():
		var rounds: int = item.ammo_pack
		var into_tube: int = mini(rounds, item.magazine_size - get_loaded(id))
		loaded[id] = get_loaded(id) + into_tube
		loose[id] = mini(int(loose.get(id, 0)) + rounds - into_tube, item.rounds_max - get_loaded(id))
	else:
		# A new magazine: the emptiest one is topped up (or a missing one replaced).
		var size: int = get_magazine_size(id)
		var rounds_left: int = size
		var magazines: Array = get_spares(id)
		if get_loaded(id) < size:
			var fill: int = mini(rounds_left, size - get_loaded(id))
			loaded[id] = get_loaded(id) + fill
			rounds_left -= fill
		magazines.sort()
		for i: int in magazines.size():
			var add: int = mini(rounds_left, size - int(magazines[i]))
			magazines[i] = int(magazines[i]) + add
			rounds_left -= add
		if rounds_left > 0 and magazines.size() + 1 < get_magazine_limit(id):
			magazines.append(rounds_left)
		spare[id] = magazines
	ammo_changed.emit(id)


func _is_weapon(id: StringName) -> bool:
	var item: GearItemData = GearCatalog.get_item(id)
	return item != null and (item.visible_weapon or item.kind in [GearItemData.KIND_SPRAY, GearItemData.KIND_GRENADE,
			GearItemData.KIND_SHIELD] or id == GearCatalog.RAM)


func _is_visible_weapon(id: StringName) -> bool:
	var item: GearItemData = GearCatalog.get_item(id)
	return item != null and (item.visible_weapon or item.kind == GearItemData.KIND_SHIELD or id == GearCatalog.RAM)


func _partner_near() -> bool:
	if _owner == null or not _owner.is_inside_tree():
		return false
	for group: StringName in [&"partners", &"station_people"]:
		for node: Node in get_tree().get_nodes_in_group(group):
			var partner: Node3D = node as Node3D
			if partner != null and partner.global_position.distance_to(_owner.global_position) <= PARTNER_GIVES_TIES_M:
				return true
	return false


func _after_change() -> void:
	changed.emit()
	ammo_changed.emit(current)
	_store()


func _store() -> void:
	if auto_save and is_instance_valid(GameState) and is_inside_tree():
		GameState.flags[FLAG] = to_state()


func _on_rank_up(_rank: int) -> void:
	refresh()


func _on_purchase(item_id: StringName, _cost: int) -> void:
	var item: GearItemData = GearCatalog.get_item(item_id)
	if item == null:
		return
	left_in_locker.erase(item_id)
	if item.kind == GearItemData.KIND_GRENADE and _issued.has(item_id):
		uses[item_id] = mini(get_uses(item_id) + 1, item.uses_max)
	refresh()


func _on_mission_completed(_mission_id: StringName) -> void:
	clear_temporary()
	set_weapons_allowed(true)
	set_undercover(false)
	refresh()


func _on_mission_failed(_mission_id: StringName, _reason: String) -> void:
	set_weapons_allowed(true)


static func _strings(list: Array) -> Array:
	var out: Array = []
	for id: Variant in list:
		out.append(str(id))
	return out


static func _plain(source: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key: Variant in source.keys():
		out[str(key)] = str(source[key]) if source[key] is StringName else source[key]
	return out


static func _names(value: Variant) -> Array[StringName]:
	var out: Array[StringName] = []
	if value is Array:
		for id: Variant in value as Array:
			out.append(StringName(str(id)))
	return out


static func _counts(value: Variant) -> Dictionary:
	var out: Dictionary = {}
	if value is Dictionary:
		for key: Variant in (value as Dictionary).keys():
			out[StringName(str(key))] = int((value as Dictionary)[key])
	return out
