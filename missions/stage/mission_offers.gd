class_name MissionOffers
extends Node
## How the player gets missions in free patrol (MissionData.offer): Rafi (or another partner) tells about the next story
## mission (gold star over his head); residents with a white exclamation mark stand where they live; notes hang on the
## station board; the phone rings or Shalom calls about a camera (Y / N); a little spy waits with his basketball (only by
## day); a partner's own mission has his badge. Taking one plays its offer lines and opens the file (BriefingCard); there
## "start" checks hours, rank and rest and "wait" runs the clock. Everybody goes away while a mission runs.

const CHECK_S: float = 0.5
const NEAR_M: float = 120.0
const GONE_M: float = 170.0
const CALL_FIRST_S: float = 25.0
const CALL_AGAIN_HOURS: float = 1.5
const BOARD_PLACE: StringName = &"loc_station_room_lobby"
const BOARD_OFFSET: Vector3 = Vector3(2.6, 0.0, 0.6)
const HEAD_M: float = 2.35
const SPY_FROM_HOUR: float = 8.0
const SPY_TO_HOUR: float = 19.0
const HINT_AFTER_S: float = 6.0

var stage: MissionStage = null

## mission id -> StagePerson standing there.
var _residents: Dictionary[StringName, StagePerson] = {}
var _board: Node3D = null
var _check_s: float = 0.0
var _call_wait_s: float = CALL_FIRST_S
var _call_again_hour: Dictionary[StringName, float] = {}
var _calling: StringName = &""
var _pending: StringName = &""
var _hint_s: float = -1.0


func setup(owner_stage: MissionStage) -> void:
	stage = owner_stage
	RadioSystem.dialogue_finished.connect(_on_dialogue_finished)
	MissionManager.mission_unlocked.connect(func(_id: StringName) -> void: _hint_s = HINT_AFTER_S)


func _is_free() -> bool:
	return not MissionManager.has_active_mission() and MissionManager.state != &"failed" and stage.world != null


## Rebuilds everything (a mission started, ended, was unlocked).
func refresh() -> void:
	_check_s = 0.0
	if not _is_free():
		_clear()
		return
	_update()


func _clear() -> void:
	for id: StringName in _residents.keys():
		if is_instance_valid(_residents[id]):
			_residents[id].queue_free()
	_residents.clear()
	MissionManager.offer_positions.clear()
	_calling = &""
	_pending = &""
	if _board != null:
		_board.visible = false
		(_board.get_node(^"Use") as Interactable).enabled = false
	if stage.people != null and MissionManager.has_active_mission():
		stage.people.set_all_talk_enabled(false)


func _process(delta: float) -> void:
	if stage == null or stage.world == null or not stage.world.is_ready:
		return
	_check_s -= delta
	if _check_s > 0.0 or not _is_free():
		return
	_check_s = CHECK_S
	_update()
	_update_calls()
	if _hint_s >= 0.0 and not RadioSystem.is_busy():
		_hint_s -= CHECK_S
		if _hint_s < 0.0:
			_show_next_hint()


func _update() -> void:
	MissionManager.offer_positions.clear()
	var wanted: Array[StringName] = []
	var has_note: bool = false
	for id: StringName in MissionManager.get_open_ids():
		var data: MissionData = MissionManager.load_mission(id)
		var kind: StringName = data.offer.get("kind", MissionData.OFFER_PARTNER) as StringName
		match kind:
			MissionData.OFFER_PARTNER, MissionData.OFFER_BADGE, MissionData.OFFER_AUTO:
				var who: Node3D = stage.people.get_person(_partner_of(data))
				if who != null:
					MissionManager.offer_positions[id] = who.global_position
			MissionData.OFFER_NOTE:
				has_note = true
				if _get_board() != null:
					MissionManager.offer_positions[id] = _get_board().global_position
			MissionData.OFFER_RESIDENT, MissionData.OFFER_SPY:
				var at: Variant = _offer_place(data)
				if at == null:
					continue
				if kind == MissionData.OFFER_SPY and (TimeWeather.hour < SPY_FROM_HOUR or TimeWeather.hour >= SPY_TO_HOUR):
					continue
				var spot: Transform3D = at
				MissionManager.offer_positions[id] = spot.origin
				var distance: float = stage.world.get_player_position().distance_to(spot.origin)
				if distance < NEAR_M or (_residents.has(id) and distance < GONE_M):
					wanted.append(id)
					if not _residents.has(id):
						_place_resident(id, data, spot)
	for id: StringName in _residents.keys():
		if not wanted.has(id):
			_residents[id].queue_free()
			_residents.erase(id)
	if _get_board() != null:
		_board.visible = true
		(_board.get_node(^"Use") as Interactable).enabled = has_note
	stage.people.set_all_talk_enabled(true)


func _partner_of(data: MissionData) -> StringName:
	return StringName(str(data.offer.get("who", "rafi")))


func _offer_place(data: MissionData) -> Variant:
	var place_id: StringName = data.offer.get("place", &"") as StringName
	if data.places.has(place_id):
		return (data.places[place_id] as MissionPlace).resolve(func(location_id: StringName) -> Variant:
			return stage.world.get_location(location_id) if stage.world.has_location(location_id) else null)
	return stage.world.get_location(place_id) if stage.world.has_location(place_id) else null


func _place_resident(id: StringName, data: MissionData, spot: Transform3D) -> void:
	var character: StringName = data.offer.get("who", &"resident") as StringName
	var person: StagePerson = StagePerson.new()
	person.setup(StringName("offer_" + String(id)), character)
	person.transform = Transform3D(Basis(Vector3.UP, spot.basis.get_euler().y), spot.origin + Vector3.UP * 0.12)
	stage.add_child(person)
	person.talk_point.enabled = true
	_residents[id] = person


## The board of notes in the lobby.
func _get_board() -> Node3D:
	if _board != null:
		return _board
	if not stage.world.has_location(BOARD_PLACE):
		return null
	var at: Transform3D = stage.world.get_location(BOARD_PLACE)
	_board = Node3D.new()
	_board.name = "NoteBoard"
	_board.add_child(StageProps.make(&"billboard_note"))
	var use: Interactable = Interactable.new()
	use.name = "Use"
	use.prompt_key = "STAGE_PROMPT_NOTE"
	use.range_m = 2.2
	use.position.y = 1.2
	use.enabled = false
	_board.add_child(use)
	stage.add_child(_board)
	_board.global_transform = Transform3D(at.basis, at.origin + at.basis * BOARD_OFFSET)
	use.interaction_completed.connect(func(_who: Node) -> void: _take_first(MissionData.OFFER_NOTE))
	return _board


## Heads with a mark over them: [{ "at": Vector3, "kind": StringName }] (StageHud draws them).
func get_heads() -> Array[Dictionary]:
	var heads: Array[Dictionary] = []
	if not _is_free():
		return heads
	for id: StringName in MissionManager.offer_positions.keys():
		var data: MissionData = MissionManager.load_mission(id)
		var kind: StringName = data.offer.get("kind", MissionData.OFFER_PARTNER) as StringName
		var at: Vector3 = MissionManager.offer_positions[id]
		if _residents.has(id):
			at = _residents[id].global_position
		elif kind in [MissionData.OFFER_RESIDENT, MissionData.OFFER_SPY]:
			continue
		heads.append({"at": at + Vector3.UP * HEAD_M, "kind": kind})
	return heads


# --- Taking a mission -------------------------------------------------------------------------------------------------------------

## The player talked to somebody (MissionStage asks here first). True when it was about a mission or small talk.
func take_talk(person_id: StringName, person: Node3D) -> bool:
	if not _is_free():
		return false
	for id: StringName in _residents.keys():
		if _residents[id] == person:
			_residents[id].face_point(stage.world.player.global_position)
			take(id)
			return true
	for id: StringName in MissionManager.get_open_ids():
		var data: MissionData = MissionManager.load_mission(id)
		var kind: StringName = data.offer.get("kind", MissionData.OFFER_PARTNER) as StringName
		if kind in [MissionData.OFFER_PARTNER, MissionData.OFFER_BADGE, MissionData.OFFER_AUTO] and _partner_of(data) == person_id:
			take(id)
			return true
	if stage.people.get_person(person_id) == person:
		stage.people.chat(person_id)
		return true
	return false


func _take_first(kind: StringName) -> void:
	for id: StringName in MissionManager.get_open_ids():
		if (MissionManager.load_mission(id).offer.get("kind", &"") as StringName) == kind:
			take(id)
			return


## The offer lines, then the file.
func take(id: StringName) -> void:
	var data: MissionData = MissionManager.load_mission(id)
	if data == null or not _is_free() or _pending != &"":
		return
	var lines: StringName = StringName(str(data.offer.get("dialogue", "")))
	if lines == &"" or not RadioSystem.dialogue_db.has_dialogue(lines):
		stage.world.open_briefing(id)
		return
	_pending = id
	RadioSystem.play_dialogue(lines)


func _on_dialogue_finished(dialogue_id: StringName) -> void:
	if _pending == &"":
		return
	var data: MissionData = MissionManager.load_mission(_pending)
	if StringName(str(data.offer.get("dialogue", ""))) != dialogue_id:
		return
	var id: StringName = _pending
	_pending = &""
	if _is_free():
		stage.world.open_briefing(id)


# --- Phone and camera calls ---------------------------------------------------------------------------------------------------------------

func _update_calls() -> void:
	_call_wait_s -= CHECK_S
	if _call_wait_s > 0.0 or _calling != &"" or _pending != &"" or RadioSystem.is_busy() or RadioSystem.has_active_request() \
			or stage.world.briefing.visible:
		return
	var now: float = float(TimeWeather.day) * MissionSchedule.HOURS_PER_DAY + TimeWeather.hour
	for id: StringName in MissionManager.get_open_ids():
		var data: MissionData = MissionManager.load_mission(id)
		var kind: StringName = data.offer.get("kind", &"") as StringName
		if kind != MissionData.OFFER_PHONE and kind != MissionData.OFFER_CAMERA:
			continue
		if now < float(_call_again_hour.get(id, 0.0)) or not MissionManager.get_block_reason(id).is_empty():
			continue
		_calling = id
		_call_again_hour[id] = now + CALL_AGAIN_HOURS
		var who: StringName = data.offer.get("who", &"dispatch") as StringName
		RadioSystem.open_request(who, "STAGE_OFFER_PHONE" if kind == MissionData.OFFER_PHONE else "STAGE_OFFER_CAMERA",
			{"name": RadioSystem.get_speaker_name(who)}, -1.0, _on_call_answered.bind(id), false, false)
		return


func _on_call_answered(_request_id: int, result: StringName, id: StringName) -> void:
	_calling = &""
	_call_wait_s = CALL_FIRST_S
	if result == RadioSystem.RESULT_ACCEPTED:
		take(id)


## After a mission: where the next one waits.
func _show_next_hint() -> void:
	for id: StringName in MissionManager.get_open_ids():
		var data: MissionData = MissionManager.load_mission(id)
		var kind: StringName = data.offer.get("kind", MissionData.OFFER_PARTNER) as StringName
		if kind == MissionData.OFFER_AUTO and MissionManager.get_block_reason(id).is_empty():
			take(id)
			return
		match kind:
			MissionData.OFFER_PARTNER, MissionData.OFFER_AUTO, MissionData.OFFER_BADGE:
				var who: String = RadioSystem.get_speaker_name(_partner_of(data))
				stage.hud.toast(tr("STAGE_NEXT_REST" if MissionManager.is_resting(id) else "STAGE_NEXT_PARTNER").format({"name": who}))
				return
			MissionData.OFFER_NOTE:
				stage.hud.toast(tr("STAGE_NEXT_NOTE"))
				return
			MissionData.OFFER_RESIDENT, MissionData.OFFER_SPY:
				stage.hud.toast(tr("STAGE_NEXT_RESIDENT"))
				return
