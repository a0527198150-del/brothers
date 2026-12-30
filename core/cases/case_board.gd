class_name CaseBoard
extends RefCounted
## The cork board (partE §5.4-5.5): one case for every mafia head, cards that appear with the story, red threads
## between them, and the strength of the case 0-100 that prosecutor Davies reads.

signal card_appeared(case_id: StringName, card_id: StringName)
signal link_made(case_id: StringName, index: int)
signal link_failed(case_id: StringName, card_id: StringName, hint: bool)
signal strength_changed(case_id: StringName, value: int)
## A threshold was reached: &"phone" (30), &"search" (50), &"arrest" (80), &"sealed" (100).
signal warrant_granted(case_id: StringName, warrant: StringName)

const DATA_PATH: String = "res://data/cases/boards.json"
const CASES: Array[StringName] = [&"snake", &"baron", &"captain", &"fox", &"shadow"]
const WARRANTS: Array[StringName] = [&"phone", &"search", &"arrest", &"sealed"]
const RESULT_LINKED: StringName = &"linked"
const RESULT_WRONG: StringName = &"wrong"
const RESULT_NO_LINK: StringName = &"no_link"
const RESULT_DONE: StringName = &"done"

var store: EvidenceStore = null
## Solved links: "case:index".
var solved: Array[String] = []
## Wrong tries per card: "case:card" -> count.
var wrong_tries: Dictionary = {}
## Extra points: case -> points (confessions, cooperation).
var extra: Dictionary = {}
## Warrants already given: "case:warrant".
var warrants: Array[String] = []
## Cards already seen ("case:card"), for the "new" mark.
var seen_cards: Array[String] = []

var _data: Dictionary = {}
var _last_strength: Dictionary = {}


func _init(evidence_store: EvidenceStore) -> void:
	store = evidence_store
	_data = StationData.read(DATA_PATH)


func get_boss(case_id: StringName) -> Dictionary:
	return StationData.dict(StationData.dict(_data["bosses"]).get(String(case_id), {}))


## The case of a district (&"" when there is none).
func get_case_of_district(district: int) -> StringName:
	for case_id: StringName in CASES:
		for d: Variant in StationData.list(get_boss(case_id).get("districts", [])):
			if StationData.i(d) == district:
				return case_id
	return &""


## The case the story is at now: the first head who is still free.
func get_current_case() -> StringName:
	for case_id: StringName in CASES:
		if not StationData.is_boss_arrested(case_id):
			return case_id
	return CASES[CASES.size() - 1]


## True once the story reached the case's chapter.
func is_open(case_id: StringName) -> bool:
	return case_id == CASES[0] or GameState.chapter >= StationData.i(get_boss(case_id).get("chapter", 1)) or not get_cards(case_id).size() <= 1


## Cards that are on the board now: rows of boards.json.
func get_cards(case_id: StringName) -> Array[Dictionary]:
	var cards: Array[Dictionary] = []
	for row: Variant in StationData.list(_board(case_id).get("cards", [])):
		var card: Dictionary = row
		if _is_card_out(case_id, card):
			cards.append(card)
	return cards


func get_card(case_id: StringName, card_id: StringName) -> Dictionary:
	for row: Variant in StationData.list(_board(case_id).get("cards", [])):
		if str((row as Dictionary)["id"]) == String(card_id):
			return row
	return {}


## Links of the board whose two cards are out: {"index", "a", "b", "solved", "options", "answer", "rafi_key", ...}.
func get_links(case_id: StringName) -> Array[Dictionary]:
	var out: Array[String] = []
	for card: Dictionary in get_cards(case_id):
		out.append(str(card["id"]))
	var links: Array[Dictionary] = []
	var index: int = 0
	for row: Variant in StationData.list(_board(case_id).get("links", [])):
		var link: Dictionary = (row as Dictionary).duplicate()
		if out.has(str(link["a"])) and out.has(str(link["b"])):
			link["index"] = index
			link["solved"] = is_solved(case_id, index)
			links.append(link)
		index += 1
	return links


func is_solved(case_id: StringName, index: int) -> bool:
	return solved.has("%s:%d" % [case_id, index])


## The link between two cards, in any direction ({} = these two do not connect).
func find_link(case_id: StringName, card_a: StringName, card_b: StringName) -> Dictionary:
	for link: Dictionary in get_links(case_id):
		var pair: Array[String] = [str(link["a"]), str(link["b"])]
		if pair.has(String(card_a)) and pair.has(String(card_b)) and card_a != card_b:
			return link
	return {}


## Pulls a thread: [param relation] is the player's answer to "what is the connection?".
## Returns {"result": RESULT_*, "text_key", "lead_key", "spot", "hint": bool}.
func try_link(case_id: StringName, card_a: StringName, card_b: StringName, relation: StringName) -> Dictionary:
	var link: Dictionary = find_link(case_id, card_a, card_b)
	if link.is_empty():
		return {"result": RESULT_NO_LINK, "text_key": "BOARD_NO_LINK", "hint": _note_wrong(case_id, card_a)}
	if StationData.b(link["solved"]):
		return {"result": RESULT_DONE, "text_key": str(link["rafi_key"]), "hint": false}
	if str(link["answer"]) != String(relation):
		return {"result": RESULT_WRONG, "text_key": "BOARD_WRONG", "hint": _note_wrong(case_id, card_a)}
	var index: int = StationData.i(link["index"])
	solved.append("%s:%d" % [case_id, index])
	link_made.emit(case_id, index)
	refresh_strength(case_id)
	return {"result": RESULT_LINKED, "text_key": str(link["rafi_key"]), "lead_key": str(link["lead_key"]), "spot": StringName(str(link["lead_spot"])), "hint": false}


## A hint for a card after three wrong tries: the card it connects to ({} = none).
func get_hint(case_id: StringName, card_id: StringName) -> Dictionary:
	if StationData.i(wrong_tries.get("%s:%s" % [case_id, card_id], 0)) < StationData.i(_data["hint_after_wrong"]):
		return {}
	for link: Dictionary in get_links(case_id):
		if StationData.b(link["solved"]):
			continue
		if str(link["a"]) == String(card_id):
			return get_card(case_id, StringName(str(link["b"])))
		if str(link["b"]) == String(card_id):
			return get_card(case_id, StringName(str(link["a"])))
	return {}


## Strength of a case 0-100: verified evidence, solved links, confessions. Story evidence alone gives 80.
func get_strength(case_id: StringName) -> int:
	var total: int = StationData.i(extra.get(String(case_id), 0))
	for item: Dictionary in store.find(&"", case_id):
		if EvidenceStore.is_verified(item):
			total += StationData.i(item["points"])
	for entry: String in solved:
		if entry.begins_with(String(case_id) + ":"):
			total += StationData.i(_data["link_points"])
	return clampi(total, 0, 100)


## Points for a confession or a cooperation.
func add_points(case_id: StringName, points: int) -> void:
	if not CASES.has(case_id) or points == 0:
		return
	extra[String(case_id)] = StationData.i(extra.get(String(case_id), 0)) + points
	refresh_strength(case_id)


func get_threshold(warrant: StringName) -> int:
	return StationData.i(StationData.dict(_data["thresholds"]).get(String(warrant), 100))


func has_warrant(case_id: StringName, warrant: StringName) -> bool:
	return warrants.has("%s:%s" % [case_id, warrant])


## Escape routes of the head that are closed in the last mission: one for every 5 points above 80 (0-4).
func get_closed_escapes(case_id: StringName) -> int:
	return maxi(floori(float(get_strength(case_id) - get_threshold(&"arrest")) / StationData.f(_data["escape_step"])), 0)


## Recounts a case; new thresholds give their warrant once.
func refresh_strength(case_id: StringName) -> void:
	var value: int = get_strength(case_id)
	if StationData.i(_last_strength.get(case_id, -1)) != value:
		_last_strength[case_id] = value
		strength_changed.emit(case_id, value)
	for warrant: StringName in WARRANTS:
		if value >= get_threshold(warrant) and not has_warrant(case_id, warrant):
			warrants.append("%s:%s" % [case_id, warrant])
			warrant_granted.emit(case_id, warrant)


## Emits card_appeared for the cards that came out since the last look.
func check_new_cards() -> void:
	for case_id: StringName in CASES:
		for card: Dictionary in get_cards(case_id):
			var entry: String = "%s:%s" % [case_id, card["id"]]
			if not seen_cards.has(entry) and str(card["kind"]) != "boss":
				seen_cards.append(entry)
				card_appeared.emit(case_id, StringName(str(card["id"])))


func get_state() -> Dictionary:
	return {"solved": solved.duplicate(), "wrong": wrong_tries.duplicate(), "extra": extra.duplicate(), "warrants": warrants.duplicate(), "seen": seen_cards.duplicate()}


func apply_state(state: Dictionary) -> void:
	solved = StationData.texts(StationData.list(state.get("solved", [])))
	wrong_tries = StationData.dict(state.get("wrong", {})).duplicate()
	extra = StationData.dict(state.get("extra", {})).duplicate()
	warrants = StationData.texts(StationData.list(state.get("warrants", [])))
	seen_cards = StationData.texts(StationData.list(state.get("seen", [])))
	_last_strength.clear()


func _board(case_id: StringName) -> Dictionary:
	return StationData.dict(StationData.dict(_data["boards"]).get(String(case_id), {}))


func _is_card_out(case_id: StringName, card: Dictionary) -> bool:
	var when: Dictionary = card["when"]
	if when.has("evidence_kinds"):
		var count: int = 0
		for item: Dictionary in store.find(&"", case_id):
			if StationData.list(when["evidence_kinds"]).has(str(item["kind"])) and str(item["id"]).find("story_") < 0:
				count += 1
		return count >= StationData.i(when["count"])
	return StationData.is_met(when)


func _note_wrong(case_id: StringName, card_id: StringName) -> bool:
	var entry: String = "%s:%s" % [case_id, card_id]
	wrong_tries[entry] = StationData.i(wrong_tries.get(entry, 0)) + 1
	var hint: bool = StationData.i(wrong_tries[entry]) >= StationData.i(_data["hint_after_wrong"])
	link_failed.emit(case_id, card_id, hint)
	return hint
