class_name MissionCatalog
extends RefCounted
## Finds the mission scripts in res://missions/story/ and turns their file names into ids, kinds and order without
## loading them: m_<chapter>_<n> (story), s_<district>_<n> (side), spy_<n>, p_<partner>_<n>.

const SCRIPT_DIR: String = "res://missions/story/"
const SCRIPT_EXT: String = ".gd"
const KIND_STORY: StringName = &"story"
const KIND_SIDE: StringName = &"side"
const KIND_SPY: StringName = &"spy"
const KIND_PARTNER: StringName = &"partner"
## Side mission ids by district index (Constants / CrimeSystem order).
const DISTRICT_SLUGS: Array[String] = ["south", "market", "industrial", "harbor", "downtown", "hill", "outskirts"]
## Missions of a story chapter: chapter 0 has 4, the others 10.
const CHAPTER_0_COUNT: int = 4
const CHAPTER_COUNT: int = 10
const LAST_CHAPTER: int = 5

## Script ids found on disk.
var script_ids: Array[StringName] = []


func _init() -> void:
	refresh()


## Lists the folder again (works in an exported game too).
func refresh() -> void:
	script_ids.clear()
	for file_name: String in ResourceLoader.list_directory(SCRIPT_DIR):
		if file_name.ends_with(SCRIPT_EXT):
			var id: StringName = StringName(file_name.trim_suffix(SCRIPT_EXT))
			if not parse_id(id).is_empty():
				script_ids.append(id)


## Path of a mission's script ("" when it has none).
func get_script_path(mission_id: StringName) -> String:
	return SCRIPT_DIR + String(mission_id) + SCRIPT_EXT if script_ids.has(mission_id) else ""


## Ids of one kind in playing order.
func get_ids(kind: StringName) -> Array[StringName]:
	var result: Array[StringName] = []
	for id: StringName in script_ids:
		if parse_id(id)["kind"] == kind:
			result.append(id)
	result.sort_custom(is_before)
	return result


## { "kind", "chapter", "order", "group" } of an id, {} when the name fits no mission.
static func parse_id(mission_id: StringName) -> Dictionary:
	var parts: PackedStringArray = String(mission_id).split("_")
	if parts.size() == 3 and parts[0] == "m" and parts[1].is_valid_int() and parts[2].is_valid_int():
		return {"kind": KIND_STORY, "chapter": parts[1].to_int(), "order": parts[2].to_int(), "group": ""}
	if parts.size() == 3 and parts[0] == "s" and DISTRICT_SLUGS.has(parts[1]) and parts[2].is_valid_int():
		return {"kind": KIND_SIDE, "chapter": -1, "order": parts[2].to_int(), "group": parts[1]}
	if parts.size() == 2 and parts[0] == "spy" and parts[1].is_valid_int():
		return {"kind": KIND_SPY, "chapter": -1, "order": parts[1].to_int(), "group": ""}
	if parts.size() == 3 and parts[0] == "p" and parts[2].is_valid_int():
		return {"kind": KIND_PARTNER, "chapter": -1, "order": parts[2].to_int(), "group": parts[1]}
	return {}


## Playing order of two ids of the same kind.
static func is_before(a: StringName, b: StringName) -> bool:
	var pa: Dictionary = parse_id(a)
	var pb: Dictionary = parse_id(b)
	if pa.is_empty() or pb.is_empty():
		return String(a) < String(b)
	if int(pa["chapter"]) != int(pb["chapter"]):
		return int(pa["chapter"]) < int(pb["chapter"])
	if pa["group"] != pb["group"]:
		return DISTRICT_SLUGS.find(pa["group"]) < DISTRICT_SLUGS.find(pb["group"])
	return int(pa["order"]) < int(pb["order"])


## The story mission after this one (&"" after 5.10), whether its script exists or not.
static func next_story_id(mission_id: StringName) -> StringName:
	var info: Dictionary = parse_id(mission_id)
	if info.is_empty() or info["kind"] != KIND_STORY:
		return &""
	var chapter: int = info["chapter"]
	var order: int = int(info["order"]) + 1
	if order > (CHAPTER_0_COUNT if chapter == 0 else CHAPTER_COUNT):
		chapter += 1
		order = 1
	return StringName("m_%d_%d" % [chapter, order]) if chapter <= LAST_CHAPTER else &""


## Last story mission of the chapter before this one: once it is done the chapter is open.
static func chapter_opener(chapter: int) -> StringName:
	if chapter <= 0:
		return &""
	return StringName("m_%d_%d" % [chapter - 1, CHAPTER_0_COUNT if chapter == 1 else CHAPTER_COUNT])
