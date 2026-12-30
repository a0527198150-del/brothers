class_name PartnerLife
extends Node
## Life with the two partners outside of orders (partB §2): Raam beside Meir, a hand on his head at the station, the talks
## on the road by district, a word after something that mattered (by trust), and what the player does to them: leaving one
## alone in a fight, hitting a man who gave up, not answering their question. Also tells the radio wheel when there is a
## chase or a fight in free patrol, so "cover me" and "go round" are there without a mission.
## Texts: data/officers/partner_talk.json.

signal talk_started(row_id: String)

const TALK_PATH: String = "res://data/officers/partner_talk.json"
const TICK_S: float = 0.5
const ROAD_TALK_AFTER_S: float = 35.0
const ROAD_TALK_AGAIN_S: float = 210.0
const ALONE_M: float = 90.0
const ALONE_AGAIN_S: float = 60.0
const FIGHT_M: float = 40.0
const CHASE_M: float = 90.0
const PET_RANGE_M: float = 1.9
const WORD_AGAIN_S: float = 45.0
const RAAM_NAME: String = "Raam"

var office: OfficerWorld = null
var bond: PartnerBond = null
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## No talks (tests, missions that want silence).
var quiet: bool = false
var raam: StageDog = null

var _rows: Array[Dictionary] = []
var _heard: Dictionary = {}
var _tick_s: float = 0.0
var _drive_s: float = 0.0
var _pause_s: float = 40.0
var _word_s: float = 0.0
var _alone_s: float = 0.0
var _auto_context: StringName = &"normal"
var _watched: Dictionary = {}
var _requests: Dictionary = {}


func setup(officer_world: OfficerWorld) -> void:
	office = officer_world
	bond = office.bond
	rng.randomize()
	_load_talk()
	bond.tier_changed.connect(_on_tier_changed)
	RadioSystem.request_opened.connect(_on_request_opened)
	RadioSystem.request_closed.connect(_on_request_closed)


func _exit_tree() -> void:
	if bond != null and bond.tier_changed.is_connected(_on_tier_changed):
		bond.tier_changed.disconnect(_on_tier_changed)


func _process(delta: float) -> void:
	_tick_s -= delta
	if _tick_s > 0.0:
		return
	_tick_s = TICK_S
	_word_s = maxf(0.0, _word_s - TICK_S)
	_alone_s = maxf(0.0, _alone_s - TICK_S)
	_update_dog()
	_update_context()
	_watch_suspects()
	_update_left_alone()
	_update_road_talk(TICK_S)


# --- Raam ------------------------------------------------------------------------------------------------------------------------

## Raam walks with Meir. A mission stage may bring its own dog: then that one is used.
func _update_dog() -> void:
	if raam != null and is_instance_valid(raam):
		return
	raam = null
	var meir: Partner = office.get_partner(PartnerProfile.MEIR)
	if meir == null:
		return
	for node: Node in get_tree().get_nodes_in_group(StageDog.GROUP):
		if node is StageDog and (node as StageDog).leader == meir:
			raam = node as StageDog
	if raam == null:
		raam = StageDog.new()
		raam.name = RAAM_NAME
		meir.get_parent().add_child(raam)
		raam.leader = meir
		raam.place_at(Transform3D(Basis.IDENTITY, meir.global_position + Vector3(0.9, 0.1, 0.5)))
	_add_pet_point(raam)


## A hand on Raam's head: it gives nothing, it is only nice (partB).
func _add_pet_point(dog: StageDog) -> void:
	if dog.has_node("Pet"):
		return
	var point: Interactable = Interactable.new()
	point.name = "Pet"
	point.kind = Interactable.KIND_USE
	point.prompt_key = "OFF_P_PET"
	point.range_m = PET_RANGE_M
	point.hold_seconds = 0.8
	point.position.y = 0.6
	point.target = dog
	dog.add_child(point)
	point.interaction_completed.connect(func(_by: Node) -> void: pet(dog))


func pet(dog: StageDog) -> void:
	dog.model.pose = DogModel.Pose.SIT
	dog.bark()
	say_word(&"meir", "OFF_MEIR_PET_%d" % rng.randi_range(1, 3), true)


# --- talk on the road --------------------------------------------------------------------------------------------------------------

func _load_talk() -> void:
	var file: FileAccess = FileAccess.open(TALK_PATH, FileAccess.READ)
	if file == null:
		push_warning("PartnerLife: %s is missing" % TALK_PATH)
		return
	var data: Variant = JSON.parse_string(file.get_as_text())
	if data is Dictionary:
		for row: Variant in (data as Dictionary).get("talks", []) as Array:
			_rows.append(row as Dictionary)


## Rows that fit a drive in [param district] now (trust, time of day, chapter), not heard yet first.
func get_rows(district: int) -> Array[Dictionary]:
	var fresh: Array[Dictionary] = []
	var old: Array[Dictionary] = []
	var lowest: int = mini(bond.get_trust(&"rafi"), bond.get_trust(&"meir"))
	for row: Dictionary in _rows:
		if int(row.get("district", -1)) not in [-1, district]:
			continue
		if lowest < int(row.get("min_trust", 0)) or lowest > int(row.get("max_trust", 100)):
			continue
		if row.has("night") and bool(row["night"]) != TimeWeather.is_night:
			continue
		if row.has("rain") and bool(row["rain"]) != TimeWeather.rain_enabled:
			continue
		if row.has("after") and not MissionManager.is_completed(StringName(str(row["after"]))):
			continue
		if row.has("before") and MissionManager.is_completed(StringName(str(row["before"]))):
			continue
		if _heard.has(str(row["id"])):
			old.append(row)
		else:
			fresh.append(row)
	return fresh if not fresh.is_empty() else old


func _update_road_talk(delta: float) -> void:
	_pause_s = maxf(0.0, _pause_s - delta)
	var rafi: Partner = office.get_partner(PartnerProfile.RAFI)
	var meir: Partner = office.get_partner(PartnerProfile.MEIR)
	var together: bool = rafi != null and meir != null and rafi.vehicle != null and meir.vehicle != null
	if not together or quiet:
		_drive_s = 0.0
		return
	_drive_s += delta
	if _drive_s < ROAD_TALK_AFTER_S or _pause_s > 0.0 or RadioSystem.context != &"normal":
		return
	if RadioSystem.has_active_request() or not RadioSystem.current_message.is_empty() or not RadioSystem.message_queue.is_empty() \
			or MissionManager.has_active_mission() or office.sim.calls != null and office.sim.calls.active_call != null:
		return
	var district: int = office.sim.calls.get_player_district() if office.sim.calls != null else 0
	var rows: Array[Dictionary] = get_rows(district)
	if rows.is_empty():
		return
	play_row(rows[rng.randi_range(0, rows.size() - 1)])


## Says the lines of [param row] one after the other (faces to faces, no radio noise).
func play_row(row: Dictionary) -> void:
	_heard[str(row["id"])] = true
	_pause_s = ROAD_TALK_AGAIN_S
	for line: Variant in row["lines"] as Array:
		var parts: Array = line as Array
		RadioSystem.say(StringName(str(parts[0])), str(parts[1]), RadioSystem.PRIORITY_CHATTER, {}, RadioSystem.CHANNEL_VOICE)
	talk_started.emit(str(row["id"]))


# --- words after something happened -----------------------------------------------------------------------------------------------

## A short word of a partner, face to face; not more than one in a while.
func say_word(who: StringName, key: String, at_once: bool = false) -> bool:
	if quiet or (_word_s > 0.0 and not at_once) or office.get_partner(who) == null:
		return false
	_word_s = WORD_AGAIN_S
	RadioSystem.say(who, key, RadioSystem.PRIORITY_CHATTER, {}, RadioSystem.CHANNEL_VOICE)
	return true


## A word that depends on his trust: OFF_WORD_<WHAT>_<RAFI|MEIR>_<tier 0-3>.
func say_by_trust(what: String, who: StringName) -> bool:
	return say_word(who, "OFF_WORD_%s_%s_%d" % [what, String(who).to_upper(), bond.get_tier(who)])


func on_good_arrest() -> void:
	say_by_trust("ARREST", &"rafi" if rng.randf() < 0.5 else &"meir")


func _on_tier_changed(partner_id: StringName, tier: int) -> void:
	say_word(partner_id, "OFF_TIER_%s_%d" % [String(partner_id).to_upper(), tier], true)


# --- what the player does to them ------------------------------------------------------------------------------------------------------

## He drives away while a partner is in a fight: -5 (once in a while).
func _update_left_alone() -> void:
	if _alone_s > 0.0 or not office.world.get(&"driving"):
		return
	var player: Vector3 = office.sim.get_player_position()
	for id: StringName in PartnerBond.PARTNERS:
		var partner: Partner = office.get_partner(id)
		if partner == null or partner.vehicle != null or partner.global_position.distance_to(player) < ALONE_M:
			continue
		if partner._nearest_suspect_in_modes([Suspect.Mode.FIGHT], Partner.COMBAT_NOTICE_M) != null:
			_alone_s = ALONE_AGAIN_S
			bond.add_event(id, &"left_alone")
			say_word(id, "OFF_WORD_ALONE_%s" % String(id).to_upper(), true)


## Watches every suspect: a hit on a man who already gave up costs trust (-8).
func _watch_suspects() -> void:
	for node: Node in get_tree().get_nodes_in_group(Suspect.GROUP):
		var man: Suspect = node as Suspect
		if man == null or _watched.has(man.get_instance_id()) or man.get(&"health") == null:
			continue
		_watched[man.get_instance_id()] = true
		(man.get(&"health") as HealthComponent).damaged.connect(_on_suspect_damaged.bind(man))
	if _watched.size() > 80:
		for id: Variant in _watched.keys():
			if not is_instance_id_valid(int(id)):
				_watched.erase(id)


func _on_suspect_damaged(_amount: float, _health: float, man: Suspect) -> void:
	if not is_instance_valid(man) or man.arrestable == null:
		return
	if man.arrestable.state in [ArrestableComponent.State.SURRENDERED, ArrestableComponent.State.KNEELING, ArrestableComponent.State.CUFFED] \
			and _word_s < WORD_AGAIN_S - 5.0:
		bond.add_event(PartnerBond.ALL_EVENTS_TO, &"hurt_surrendered")
		say_word(&"rafi", "OFF_WORD_SURRENDERED_RAFI", true)


func _on_request_opened(request_id: int) -> void:
	var who: StringName = StringName(str(RadioSystem.active_request.get("unit_id", "")))
	if PartnerBond.PARTNERS.has(who):
		_requests[request_id] = who


## A partner's question without any answer (-3); a clear "no" is an answer.
func _on_request_closed(request_id: int, result: StringName) -> void:
	if not _requests.has(request_id):
		return
	var who: StringName = _requests[request_id] as StringName
	_requests.erase(request_id)
	if result == RadioSystem.RESULT_TIMEOUT:
		bond.add_event(who, &"ignored_help")


# --- the wheel's context in free patrol --------------------------------------------------------------------------------------------------

func _update_context() -> void:
	if MissionManager.has_active_mission():
		_auto_context = &"normal"
		return
	if RadioSystem.context != _auto_context and RadioSystem.context != &"normal":
		return
	var wanted: StringName = &"normal"
	var player: Vector3 = office.sim.get_player_position()
	for node: Node in get_tree().get_nodes_in_group(Suspect.GROUP):
		var man: Suspect = node as Suspect
		if man == null or not man.is_at_large():
			continue
		var distance: float = man.global_position.distance_to(player)
		if man.mode == Suspect.Mode.FIGHT and distance < FIGHT_M:
			wanted = &"combat"
			break
		if man.mode in [Suspect.Mode.FLEE_FOOT, Suspect.Mode.DRIVING, Suspect.Mode.TO_CAR] and distance < CHASE_M:
			wanted = &"chase"
	if wanted != RadioSystem.context:
		RadioSystem.set_context(wanted)
	_auto_context = wanted
