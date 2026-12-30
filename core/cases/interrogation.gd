class_name Interrogation
extends RefCounted
## One talk in the interrogation room (partE §5.6). Two meters - pressure and trust - and patience in turns. No
## violence and no threats: only evidence, words and silence.

signal changed
## The talk ended: OUTCOME_*.
signal finished(outcome: StringName)

const DATA_PATH: String = "res://data/cases/interrogations.json"
const ACT_FRIENDLY: StringName = &"friendly"
const ACT_PUSH: StringName = &"push"
const ACT_SILENCE: StringName = &"silence"
const ACT_DEAL: StringName = &"deal"
const OUTCOME_CONFESSION: StringName = &"confession"
const OUTCOME_COOPERATION: StringName = &"cooperation"
const OUTCOME_DEAL: StringName = &"deal"
const OUTCOME_LAWYER: StringName = &"lawyer"

var pressure: float = 0.0
var trust: float = 0.0
var patience: int = 0
var outcome: StringName = &""
## Definition row of the suspect.
var suspect: Dictionary = {}
var suspect_id: StringName = &""
var name_text: String = ""
var role_text: String = ""
## Statements: {"id", "text_key", "against", "broken": bool}.
var statements: Array[Dictionary] = []
## What was said, oldest first: {"who": &"you" | &"him" | &"rafi", "key", "args"}.
var lines: Array[Dictionary] = []
## Evidence already shown (ids): showing it again counts as unrelated.
var shown: Array[String] = []
## A strong piece of evidence was shown (needed for a confession).
var strong_shown: bool = false
## Davies approved a deal for this case.
var deal_allowed: bool = false
var rules: Dictionary = {}

var _pools: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _silent_in_row: int = 0


## A talk with a named suspect of the table, or (with [param record]) with a man from the cells.
static func create(id: StringName, record: Dictionary = {}) -> Interrogation:
	var data: Dictionary = StationData.read(DATA_PATH)
	var talk: Interrogation = Interrogation.new()
	talk.rules = data["rules"]
	talk.suspect_id = id
	talk.suspect = StationData.dict(StationData.dict(data["suspects"]).get(String(id), {}))
	if talk.suspect.is_empty():
		talk.suspect = StationData.dict(StationData.dict(data["generic"]).get(String(id), {}))
	if talk.suspect.is_empty():
		push_warning("Interrogation: unknown suspect %s" % id)
		return null
	return talk._setup(data, record)


## A talk whose data the mission brings: the fields of a row in data/cases/interrogations.json
## ("temper", "pressure", "trust", "hello_key", "statements", "confess_key", "coop_key", "lead_key", ...).
static func from_data(id: StringName, row: Dictionary) -> Interrogation:
	var data: Dictionary = StationData.read(DATA_PATH)
	var talk: Interrogation = Interrogation.new()
	talk.rules = data["rules"]
	talk.suspect_id = id
	talk.suspect = row
	return talk._setup(data, {})


func _setup(data: Dictionary, record: Dictionary) -> Interrogation:
	_pools = StationData.dict(StationData.dict(data["pools"]).get(str(suspect.get("temper", "tough")), {}))
	_rng.seed = hash(String(suspect_id)) + StationData.i(record.get("look_seed", 0)) + TimeWeather.day
	pressure = StationData.f(suspect.get("pressure", 20.0))
	trust = StationData.f(suspect.get("trust", 20.0))
	patience = StationData.i(rules["patience"]) + (StationData.i(rules["patience_bonus"]) if RankSystem.rank >= StationData.i(rules["patience_rank"]) else 0)
	name_text = StationData.text(str(suspect["name_key"])) if suspect.has("name_key") else StationOps.booking.get_display_name(record) if not record.is_empty() else ""
	role_text = StationData.text(str(suspect["role_key"])) if suspect.has("role_key") else ""
	for row: Variant in StationData.list(suspect.get("statements", [])):
		var statement: Dictionary = (row as Dictionary).duplicate(true)
		statement["broken"] = false
		statements.append(statement)
	_say(&"him", str(suspect.get("hello_key", "")))
	return self


func is_over() -> bool:
	return outcome != &""


## Pressure a piece of evidence puts on him (15-30, by its points).
func get_evidence_pressure(item: Dictionary) -> float:
	var range_value: Array = rules["evidence_pressure"]
	return lerpf(StationData.f(range_value[0]), StationData.f(range_value[1]), clampf((StationData.f(item["points"]) - 2.0) / 10.0, 0.0, 1.0))


## True when the item has to do with this man: his case, his record, or a statement of his.
func is_related(item: Dictionary) -> bool:
	if shown.has(str(item["id"])):
		return false
	if str(suspect.get("case", "")) != "" and str(item["case"]) == str(suspect["case"]):
		return true
	for statement: Dictionary in statements:
		if _contradicts(item, statement):
			return true
	return false


## Puts a piece of evidence on the table. One turn.
func show_evidence(item: Dictionary) -> void:
	if is_over() or item.is_empty():
		return
	_say(&"you", "INT_YOU_EVIDENCE", {"item_key": str(item["name_key"])})
	if is_related(item):
		pressure += get_evidence_pressure(item)
		strong_shown = strong_shown or (EvidenceStore.is_verified(item) and StationData.i(item["points"]) >= StationData.i(rules["strong_evidence_points"]))
		_answer("evidence")
	else:
		pressure += StationData.f(rules["unrelated_pressure"])
		trust += StationData.f(rules["unrelated_trust"])
		_answer("unrelated")
	shown.append(str(item["id"]))
	_end_turn()


## Puts a piece of evidence against one of his statements. One turn. True when it breaks it.
func contradict(statement_id: String, item: Dictionary) -> bool:
	if is_over() or item.is_empty():
		return false
	for statement: Dictionary in statements:
		if str(statement["id"]) != statement_id or StationData.b(statement["broken"]):
			continue
		_say(&"you", "INT_YOU_CONTRADICT", {"item_key": str(item["name_key"])})
		var hit: bool = _contradicts(item, statement)
		if hit:
			statement["broken"] = true
			pressure += StationData.f(rules["contradiction_pressure"])
			strong_shown = true
			_answer("caught")
		else:
			trust += StationData.f(rules["wrong_contradiction_trust"])
			_answer("missed")
		if not shown.has(str(item["id"])):
			shown.append(str(item["id"]))
		_end_turn()
		return hit
	return false


## Tea, a word about the neighbourhood, pressure, silence or a deal.
func act(action: StringName) -> void:
	if is_over():
		return
	match action:
		ACT_FRIENDLY:
			_say(&"you", "INT_YOU_FRIENDLY_%d" % _rng.randi_range(1, 3))
			trust += StationData.f(rules["friendly_trust"]) + (StationData.f(rules["friendly_nervous_bonus"]) if str(suspect.get("temper", "")) == "nervous" else 0.0)
			pressure += StationData.f(rules["friendly_pressure"])
			_answer("friendly")
		ACT_PUSH:
			_say(&"you", "INT_YOU_PUSH_%d" % _rng.randi_range(1, 3))
			var factor: float = 1.0 if pressure >= StationData.f(rules["push_good_from"]) else StationData.f(rules["push_low_factor"])
			pressure += StationData.f(rules["push_pressure"]) * factor
			trust += StationData.f(rules["push_trust"])
			_answer("push")
		ACT_SILENCE:
			if not can_be_silent():
				return
			_silent_in_row += 1
			pressure += StationData.f(rules["silence_pressure"])
			_say(&"you", "INT_YOU_SILENCE")
			_answer("silence")
			_clamp_and_check(false)
			return
		ACT_DEAL:
			_say(&"you", "INT_YOU_DEAL")
			if can_deal():
				_answer("deal")
				_say(&"him", str(suspect.get("coop_key", "")))
				_finish(OUTCOME_DEAL)
				return
			_answer("no_deal")
	_end_turn()


## Silence works only twice in a row.
func can_be_silent() -> bool:
	return _silent_in_row < StationData.i(rules["silence_max_in_row"])


## A deal needs his trust and the prosecutor's word.
func can_deal() -> bool:
	return deal_allowed and trust > StationData.f(rules["deal_trust"])


## Rafi's hint from behind the glass: what works on this man now (only in the built room).
func get_rafi_hint() -> String:
	for statement: Dictionary in statements:
		if StationData.b(statement["broken"]):
			continue
		for item: Dictionary in CaseFiles.evidence.items:
			if _contradicts(item, statement):
				return "INT_HINT_CONTRADICT"
	if pressure >= StationData.f(rules["confess_pressure"]) and not strong_shown:
		return "INT_HINT_EVIDENCE"
	if str(suspect.get("temper", "")) in ["nervous", "talker"] and trust < StationData.f(rules["coop_trust"]):
		return "INT_HINT_FRIENDLY"
	return "INT_HINT_PUSH" if pressure >= StationData.f(rules["push_good_from"]) else "INT_HINT_WAIT"


func _contradicts(item: Dictionary, statement: Dictionary) -> bool:
	var against: Array = StationData.list(statement["against"])
	return against.has(str(item["kind"])) or against.has(str(item["id"])) or against.has(str(item["def"]))


func _say(who: StringName, key: String, args: Dictionary = {}) -> void:
	if key != "":
		lines.append({"who": who, "key": key, "args": args})


func _answer(pool: String) -> void:
	var options: Array = StationData.list(_pools.get(pool, []))
	if not options.is_empty():
		_say(&"him", str(options[_rng.randi_range(0, options.size() - 1)]))


func _end_turn() -> void:
	_silent_in_row = 0
	patience -= 1
	_clamp_and_check(true)


func _clamp_and_check(turn_used: bool) -> void:
	pressure = clampf(pressure, 0.0, 100.0)
	trust = clampf(trust, 0.0, 100.0)
	if pressure >= StationData.f(rules["confess_pressure"]) and strong_shown:
		_say(&"him", str(suspect.get("confess_key", "")))
		_finish(OUTCOME_CONFESSION)
	elif trust >= StationData.f(rules["coop_trust"]):
		_say(&"him", str(suspect.get("coop_key", "")))
		_finish(OUTCOME_COOPERATION)
	elif turn_used and patience <= 0:
		_answer("lawyer")
		_finish(OUTCOME_LAWYER)
	else:
		changed.emit()


func _finish(result: StringName) -> void:
	outcome = result
	changed.emit()
	finished.emit(result)
