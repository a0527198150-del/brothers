class_name WitnessTalk
extends RefCounted
## Talking to somebody near a scene (partE §5.7): three questions, and how much he says depends on the trust of the
## district. A frightened man names a place and an hour instead.

const DATA_PATH: String = "res://data/cases/witnesses.json"
const TIER_CLOSED: int = 0
const TIER_CAREFUL: int = 1
const TIER_OPEN: int = 2
const TIER_WITH_YOU: int = 3
## Trust from which people talk half a word, freely, and come by themselves (partE §5.7, partA trust meter).
const TIER_FROM: Array[float] = [0.0, 31.0, 61.0, 75.0]

var district: int = 0
var tier: int = 0
var look_seed: int = 0
## He will not talk here: meet him at [member meet_place] at [member meet_h].
var scared: bool = false
var meet_place: Dictionary = {}
var meet_h: float = 0.0
## Facts of what happened (the truth he saw, or thinks he saw): "color", "direction", "vehicle", "plate".
var facts: Dictionary = {}
var asked: Array[StringName] = []
## A useful answer was given: it can become a testimony.
var useful: bool = false
var _data: Dictionary = {}


## [param scene] may carry the real facts: "color", "direction", "vehicle" (list index) and "plate"; what is
## missing is drawn from the seed. [param gang_near] makes him afraid more often. [param force_talk] = he came
## to the meeting, or a mission needs him.
static func create(district_index: int, seed_value: int, scene: Dictionary = {}, gang_near: bool = false, force_talk: bool = false) -> WitnessTalk:
	var talk: WitnessTalk = WitnessTalk.new()
	talk._data = StationData.read(DATA_PATH)
	talk.district = district_index
	talk.look_seed = seed_value
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	var trust: float = CrimeSystem.get_trust(district_index)
	talk.tier = get_tier(trust)
	if rng.randf() > StationData.f(StationData.list(talk._data["talk_chance"])[talk.tier]):
		talk.tier = TIER_CLOSED
	if force_talk:
		talk.tier = maxi(talk.tier, TIER_OPEN)
	elif talk.tier > TIER_CLOSED and talk.tier < TIER_WITH_YOU:
		talk.scared = rng.randf() < StationData.f(talk._data["scared_chance"]) * (2.0 if gang_near else 1.0)
	var lists: Dictionary = talk._data["lists"]
	for field: String in ["color", "direction", "vehicle"]:
		var options: Array = lists[field]
		var index: int = StationData.i(scene.get(field, rng.randi_range(0, options.size() - 1)))
		if field == "color" and rng.randf() < StationData.f(talk._data["conflict_chance"]):
			index = (index + 1) % options.size()
		talk.facts[field] = str(options[index % options.size()])
	talk.facts["plate"] = str(scene.get("plate", PlateRegistry.make_plate(rng)))
	if talk.scared:
		var places: Array = talk._data["meet_places"]
		talk.meet_place = places[rng.randi_range(0, places.size() - 1)]
		talk.meet_h = ceilf(StationData.now_hours() + 1.0)
	return talk


## Willingness tier of a trust value.
static func get_tier(trust: float) -> int:
	var result: int = 0
	for index: int in TIER_FROM.size():
		if trust >= TIER_FROM[index]:
			result = index
	return result


func get_questions() -> Array[StringName]:
	return StationData.names(_data["questions"])


## Asks one of the three questions. Returns his translated answer.
func ask(question: StringName) -> String:
	if not asked.has(question):
		asked.append(question)
	if scared:
		return StationData.text("WITNESS_SCARED").format({"hour": TabletText.ltr(StationData.clock_text(meet_h)), "place": StationData.text(str(meet_place["name_key"]))})
	var options: Array = StationData.dict(StationData.dict(_data["answers"])[str(tier)])[String(question)]
	if tier > TIER_CLOSED:
		useful = true
	var args: Dictionary = {"plate": TabletText.ltr(str(facts["plate"]).left(3) if tier == TIER_OPEN else str(facts["plate"]))}
	for field: String in ["color", "direction", "vehicle"]:
		args[field] = StationData.text(str(facts[field]))
	return StationData.text(str(options[look_seed % options.size()])).format(args)


## True when all three questions were asked.
func is_done() -> bool:
	return scared and not asked.is_empty() or asked.size() >= get_questions().size()


## Points of the testimony (0 = nothing worth writing down): 2 for half a word, 4 for a full story.
func get_points() -> int:
	if not useful:
		return 0
	return 2 if tier == TIER_CAREFUL else 4


## Quality of the testimony, 0-100.
func get_quality() -> int:
	return [0, 45, 75, 95][tier]
