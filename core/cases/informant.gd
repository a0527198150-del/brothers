class_name Informant
extends RefCounted
## Jimmy "the Rat" (partB §4): sells what he hears for $100-$1,000 of the player's own money, at night, never in
## the rain. 80% of it is true; once he is caught lying the money comes back and he owes one.

signal tip_bought(tip: Dictionary)
signal lie_found(tip: Dictionary)

## Offer id -> price and what it gives.
const OFFERS: Dictionary = {&"small": 100, &"medium": 400, &"big": 1000}
const TRUE_CHANCE: float = 0.8
const FROM_HOUR: float = 20.0
const TO_HOUR: float = 4.0
const TIPS_PER_NIGHT: int = 2

## Bought tips, newest first: {"offer", "true", "spot", "plate", "case", "day", "checked"}.
var tips: Array[Dictionary] = []
var owes_favour: bool = false
var known: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


func set_seed(value: int) -> void:
	_rng.seed = value


## He is at his corner: dark, dry.
func is_there() -> bool:
	return (TimeWeather.hour >= FROM_HOUR or TimeWeather.hour < TO_HOUR) and not TimeWeather.rain_enabled


## Price of an offer now (0 when he owes a favour).
func get_price(offer: StringName) -> int:
	return 0 if owes_favour else StationData.i(OFFERS.get(offer, 0))


## Why he does not sell now (&"" = he does): &"not_there", &"nothing", &"not_enough_money".
func get_block(offer: StringName) -> StringName:
	if not is_there():
		return &"not_there"
	var tonight: int = 0
	for tip: Dictionary in tips:
		if StationData.i(tip["day"]) == TimeWeather.day:
			tonight += 1
	if tonight >= TIPS_PER_NIGHT:
		return &"nothing"
	return &"not_enough_money" if EconomySystem.personal_funds < get_price(offer) else &""


## Buys a tip about [param district]. Returns it ({} = refused).
func buy(offer: StringName, district: int) -> Dictionary:
	if get_block(offer) != &"":
		return {}
	var price: int = get_price(offer)
	var spots: Array[StringName] = StationOps.city.get_active_spots(district)
	var tip: Dictionary = {"offer": String(offer), "true": owes_favour or _rng.randf() < TRUE_CHANCE, "spot": "", "plate": "", "case": "", "price": price, "day": TimeWeather.day, "checked": false}
	if not spots.is_empty():
		tip["spot"] = String(spots[_rng.randi_range(0, spots.size() - 1)])
	if offer == &"medium":
		tip["plate"] = PlateRegistry.make_plate(_rng)
	if offer == &"big":
		tip["case"] = String(CaseFiles.board.get_case_of_district(district))
	if price > 0:
		EconomySystem.pay_expense(EconomySystem.WALLET_PERSONAL, price, &"informant")
	owes_favour = false
	tips.push_front(tip)
	if tips.size() > 20:
		tips.resize(20)
	tip_bought.emit(tip)
	return tip


## The player looked and there was nothing: the money comes back and the next tip is free (and true).
func check_tip(tip: Dictionary) -> bool:
	if StationData.b(tip["checked"]):
		return StationData.b(tip["true"])
	tip["checked"] = true
	if not StationData.b(tip["true"]):
		owes_favour = true
		if StationData.i(tip["price"]) > 0:
			EconomySystem.add_income(EconomySystem.WALLET_PERSONAL, StationData.i(tip["price"]), &"informant_refund")
		lie_found.emit(tip)
	return StationData.b(tip["true"])


## The tip that points at [param spot_id] and was not looked at yet ({} = none).
func find_tip(spot_id: StringName) -> Dictionary:
	for tip: Dictionary in tips:
		if str(tip["spot"]) == String(spot_id) and not StationData.b(tip["checked"]):
			return tip
	return {}


func get_state() -> Dictionary:
	return {"tips": tips.duplicate(true), "owes": owes_favour, "known": known}


func apply_state(state: Dictionary) -> void:
	tips.clear()
	for row: Variant in StationData.list(state.get("tips", [])):
		tips.append(StationData.dict(row).duplicate())
	owes_favour = StationData.b(state.get("owes", false))
	known = StationData.b(state.get("known", false))
