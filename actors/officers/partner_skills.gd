class_name PartnerSkills
extends Node
## What makes Rafi and Meir more than two pairs of legs (partB §2), child "Skills" of a Partner: how fast he answers at
## his level of trust, the commands only he knows (Rafi: scan the area, talk to the witness; Meir: send Raam, Raam
## search), cover without a command from trust 60, golden hints from 85, and the small bandage after a hit.
## Trust itself lives in PartnerBond; the dog is a StageDog whose leader is Meir.

signal scan_finished(partner: Partner, found: Array)
signal witness_talked(partner: Partner, helped: bool)
signal dog_sent(partner: Partner, target: Node3D)

const SCAN: StringName = &"scan_area"
const WITNESS: StringName = &"talk_witness"
const SEND_DOG: StringName = &"send_dog"
const DOG_SEARCH: StringName = &"dog_search"
## Never delayed: a warning or a word.
const AT_ONCE: Array[StringName] = [&"hold_fire", &"well_done", &"officer_down"]
## Things Rafi finds and Raam smells: clues, photo and lookout points of missions.
const CLUE_GROUPS: Array[StringName] = [&"evidence", &"stage_photo", &"stage_spot"]
const DOGS_GROUP: StringName = &"police_dogs"

const SCAN_RING_M: float = 4.0
const SCAN_POINTS: int = 4
const SCAN_STOP_S: float = 2.4
const SCAN_FIND_M: float = 30.0
const SCAN_MARKS: int = 2
## A shop camera at the scene shows where he went (80%, partB).
const CAMERA_CHANCE: float = 0.8
const WITNESS_REACH_M: float = 1.9
const WITNESS_S: float = 5.0
const WITNESS_BONUS: float = 0.25
const SCENT_M: float = 300.0
const DOG_NEAR_M: float = 60.0
const HINT_AFTER_S: float = 80.0
const HINT_AGAIN_S: float = 240.0
const TICK_S: float = 0.5
const BAND_UP_M: float = -0.13

var partner: Partner = null
var bond: PartnerBond = null
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## The skill he works on now (&"" = none).
var job: StringName = &""

var _queued: Dictionary = {}
var _points: Array[Vector3] = []
var _left_s: float = 0.0
var _target: Node3D = null
var _spoke: bool = false
var _tick_s: float = 0.0
var _hint_s: float = 0.0
var _hint_step: MissionStep = null
var _hint_pause_s: float = 0.0
var _band: BoneAttachment3D = null


func setup(owner_partner: Partner) -> void:
	partner = owner_partner
	bond = PartnerBond.shared()
	rng.seed = hash(String(partner.partner_id)) + 5
	partner.hit_kneeling.connect(func(_p: Partner) -> void: bond.note_hit(partner.partner_id))


func _process(delta: float) -> void:
	if not _queued.is_empty():
		_queued["left_s"] = float(_queued["left_s"]) - delta
		if float(_queued["left_s"]) <= 0.0:
			_carry_out()
	_tick_s -= delta
	if _tick_s > 0.0:
		return
	_tick_s = TICK_S
	_update_band()
	_update_hint(TICK_S)


# --- orders and trust ----------------------------------------------------------------------------------------------------

## A wheel command came in: carried out after his reaction time (partB: a second and a half when he is cold).
func receive(command_id: StringName, mark_index: int) -> void:
	var wait: float = 0.0 if partner.manual_step or AT_ONCE.has(command_id) else bond.reaction_time(partner.partner_id)
	if wait <= 0.0:
		partner.handle_command(command_id, mark_index)
		return
	# The mark may be moved while he thinks: keep it.
	_queued = {"command": command_id, "mark": mark_index, "left_s": wait}


func _carry_out() -> void:
	var command: StringName = _queued["command"] as StringName
	var mark: int = int(_queued["mark"])
	_queued = {}
	partner.handle_command(command, mark)


## From trust 60 he keeps the other side's heads down without being told.
func covers_by_himself() -> bool:
	return bond != null and bond.covers_by_himself(partner.partner_id)


## Aim factor of his trust (1.0 or 1.1).
func get_aim_factor() -> float:
	return 1.0 + (bond.accuracy_bonus(partner.partner_id) if bond != null else 0.0)


## True when he knows this command.
func knows(command_id: StringName) -> bool:
	if partner.partner_id == PartnerProfile.RAFI:
		return command_id == SCAN or command_id == WITNESS
	return partner.partner_id == PartnerProfile.MEIR and (command_id == SEND_DOG or command_id == DOG_SEARCH)


## Starts a skill. False when it is not his.
func start(command_id: StringName, at: Vector3, target: Node3D) -> bool:
	if not knows(command_id):
		return false
	match command_id:
		SEND_DOG:
			send_dog(target)
			return true
		DOG_SEARCH:
			dog_search()
			return true
	job = command_id
	_target = target
	_spoke = false
	_left_s = 0.0
	_points.clear()
	if command_id == SCAN:
		var center: Vector3 = partner.global_position
		for i: int in SCAN_POINTS:
			_points.append(center + Vector3(SCAN_RING_M, 0.0, 0.0).rotated(Vector3.UP, TAU * float(i) / float(SCAN_POINTS) + 0.6))
	elif target == null:
		_target = _nearest_talker(at)
	return true


func stop() -> void:
	job = &""
	_points.clear()
	_target = null


## One think of the running skill; false when there is none (the brain goes on with the orders).
func work(delta: float) -> bool:
	match job:
		SCAN:
			_scan(delta)
		WITNESS:
			_talk(delta)
		_:
			return false
	return job != &""


# --- Rafi: scan the area -----------------------------------------------------------------------------------------------

func _scan(delta: float) -> void:
	if _points.is_empty():
		stop()
		return
	if Partner._flat_distance(_points[0], partner.global_position) > 1.1 and _left_s < 4.0 and not _spoke:
		_left_s += delta
		partner._walk_to(_points[0], partner.profile.walk_speed * 1.2, delta, false)
		return
	if not _spoke:
		_spoke = true
		_left_s = 0.0
		partner.model.set_pose(HumanModel.Pose.KNEEL_WORK)
	partner._stop()
	_left_s += delta
	if _left_s < SCAN_STOP_S:
		return
	_spoke = false
	_left_s = 0.0
	_points.remove_at(0)
	partner.model.set_pose(HumanModel.Pose.LOCOMOTION)
	if _points.is_empty():
		finish_scan()


## What he found: hidden men and clues near him are marked for the player; at a running call a shop camera may show where
## the one who ran went.
func finish_scan() -> Array:
	stop()
	var found: Array = _find_hidden(SCAN_FIND_M)
	for clue: Node3D in _find_clues(SCAN_FIND_M):
		if not found.has(clue):
			found.append(clue)
	var on_camera: Node3D = _runner_on_camera()
	if found.is_empty() and on_camera != null:
		found.append(on_camera)
		RadioSystem.place_mark(on_camera.global_position, partner_target_id(on_camera), &"person")
		partner.report("OFF_RAFI_CAMERA", {"dir": tr(UnitWork.direction_key(on_camera.global_position - partner.global_position))})
	elif found.is_empty():
		partner.report("OFF_RAFI_SCAN_NOTHING")
	else:
		for i: int in mini(found.size(), SCAN_MARKS):
			var thing: Node3D = found[i] as Node3D
			RadioSystem.place_mark(thing.global_position, partner_target_id(thing), &"person" if thing is Suspect else &"ground")
			if thing.has_method(&"on_scanned"):
				thing.call(&"on_scanned", partner)
		partner.report("OFF_RAFI_SCAN_FOUND" if found.size() > 1 else "OFF_RAFI_SCAN_ONE", {"n": found.size()})
	scan_finished.emit(partner, found)
	return found


static func partner_target_id(node: Node3D) -> StringName:
	return (node as Suspect).suspect_id if node is Suspect else StringName(node.name)


func _find_hidden(radius: float) -> Array:
	var out: Array = []
	for node: Node in partner.get_tree().get_nodes_in_group(Suspect.GROUP):
		var man: Suspect = node as Suspect
		if man != null and man.is_at_large() and man.mode == Suspect.Mode.HIDE and man.global_position.distance_to(partner.global_position) < radius:
			out.append(man)
	return out


func _find_clues(radius: float) -> Array:
	var out: Array = []
	for group: StringName in CLUE_GROUPS:
		for node: Node in partner.get_tree().get_nodes_in_group(group):
			if node is Node3D and (node as Node3D).global_position.distance_to(partner.global_position) < radius:
				out.append(node)
	for node: Node in partner.get_tree().get_nodes_in_group(Interactable.GROUP):
		var point: Interactable = node as Interactable
		if point != null and point.enabled and point.kind == Interactable.KIND_SEARCH and not (point.target is Suspect) \
				and point.global_position.distance_to(partner.global_position) < radius:
			out.append(point)
	return out


func _runner_on_camera() -> Node3D:
	var calls: DispatchDirector = partner.get_tree().get_first_node_in_group(DispatchDirector.GROUP) as DispatchDirector
	if calls == null or calls.active_call == null or rng.randf() > CAMERA_CHANCE:
		return null
	for node: Node3D in calls.get_active_suspects():
		if node is Suspect and (node as Suspect).is_at_large():
			return node
	return null


# --- Rafi: the witness ----------------------------------------------------------------------------------------------------

func _talk(delta: float) -> void:
	if _target == null or not is_instance_valid(_target):
		partner.report("OFF_RAFI_NO_WITNESS")
		stop()
		return
	if Partner._flat_distance(_target.global_position, partner.global_position) > WITNESS_REACH_M and _left_s <= 0.0:
		partner._walk_to(_target.global_position, partner.profile.walk_speed * 1.6, delta, false)
		return
	partner._stop()
	partner._face(_target.global_position - partner.global_position)
	partner.model.set_pose(HumanModel.Pose.TALK)
	_left_s += delta
	if _left_s < WITNESS_S:
		return
	partner.model.set_pose(HumanModel.Pose.LOCOMOTION)
	finish_talk()


## A quarter more people talk to Rafi than to the player (partB); how many at all follows the district's trust. A witness
## with something to say has give_statement(by, chance); anybody else may know about a thief at work near here.
func finish_talk() -> bool:
	var who: Node3D = _target
	stop()
	var calls: DispatchDirector = partner.get_tree().get_first_node_in_group(DispatchDirector.GROUP) as DispatchDirector
	var district: int = calls.get_player_district() if calls != null else 0
	var chance: float = CrimeSystem.get_trust(maxi(district, 0)) / 100.0 + WITNESS_BONUS
	var helped: bool = false
	if who != null and who.has_method(&"give_statement"):
		helped = bool(who.call(&"give_statement", partner, chance))
	elif rng.randf() < chance and calls != null:
		var thief: Node3D = calls.start_street_crime() if calls.active_call == null and not MissionManager.has_active_mission() else null
		if thief != null:
			RadioSystem.place_mark(thief.global_position, partner_target_id(thief), &"person")
			partner.report("OFF_RAFI_WITNESS_TIP")
			helped = true
	if not helped:
		partner.report("OFF_RAFI_WITNESS_NOTHING")
	witness_talked.emit(partner, helped)
	return helped


func _nearest_talker(at: Vector3) -> Node3D:
	var best: Node3D = null
	var best_m: float = 14.0
	for node: Node in partner.get_tree().get_nodes_in_group(&"human_models"):
		var man: Node3D = node.get_parent() as Node3D
		if man == null or man == partner or man is Partner or man is Suspect or node.is_in_group(&"kids") or man.is_in_group(&"player"):
			continue
		var distance: float = man.global_position.distance_to(at)
		if distance < best_m:
			best_m = distance
			best = man
	return best


# --- Meir: Raam -----------------------------------------------------------------------------------------------------------------

## Raam, when he is with Meir.
func get_dog() -> StageDog:
	for node: Node in partner.get_tree().get_nodes_in_group(DOGS_GROUP):
		var dog: StageDog = node as StageDog
		if dog != null and dog.leader == partner:
			return dog
	return null


## "Send Raam": he brings a runner down by the sleeve. Never at a boy, never at a man with a gun in his hand.
func send_dog(target: Node3D) -> bool:
	var dog: StageDog = get_dog()
	var man: Suspect = target as Suspect
	if man == null:
		man = _nearest_runner()
	if dog == null or not dog.visible:
		partner.report("OFF_MEIR_NO_DOG")
		return false
	if man == null or not man.is_at_large():
		partner.report("OFF_MEIR_NOBODY")
		return false
	if not dog.take_down(man):
		partner.report("OFF_MEIR_NOT_ARMED")
		return false
	dog_sent.emit(partner, man)
	# Meir comes after him with the cuffs.
	partner.give_order(Partner.ORDER_ARREST, man.global_position, man)
	return true


## "Raam, search": the nearest hidden man or hidden goods within his nose's reach (300 m).
func dog_search() -> bool:
	var dog: StageDog = get_dog()
	if dog == null or not dog.visible:
		partner.report("OFF_MEIR_NO_DOG")
		return false
	var finds: Array = _find_hidden(SCENT_M)
	finds.append_array(_find_clues(DOG_NEAR_M))
	if finds.is_empty():
		partner.report("OFF_MEIR_NO_SCENT")
		return false
	finds.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(dog.global_position) < b.global_position.distance_squared_to(dog.global_position))
	var target: Node3D = finds[0] as Node3D
	dog.track(target)
	if not dog.found.is_connected(_on_dog_found):
		dog.found.connect(_on_dog_found)
	partner.report("OFF_MEIR_SCENT", {"dir": tr(UnitWork.direction_key(target.global_position - dog.global_position))})
	dog_sent.emit(partner, target)
	return true


func _on_dog_found(target: Node3D) -> void:
	RadioSystem.place_mark(target.global_position, partner_target_id(target), &"person" if target is Suspect else &"ground")
	partner.report("OFF_MEIR_FOUND")
	if target.has_method(&"on_scanned"):
		target.call(&"on_scanned", partner)


func _nearest_runner() -> Suspect:
	return partner._nearest_suspect_in_modes([Suspect.Mode.FLEE_FOOT], StageDog.CHASE_RADIUS_M * 1.5)


# --- golden hint -------------------------------------------------------------------------------------------------------------------

## From trust 85: when the player is stuck in a mission step for a while, the partner says what he would do and shows where.
func _update_hint(delta: float) -> void:
	_hint_pause_s = maxf(0.0, _hint_pause_s - delta)
	var step: MissionStep = MissionManager.get_current_step() if MissionManager.has_active_mission() else null
	if step == null or step != _hint_step:
		_hint_step = step
		_hint_s = 0.0
		return
	_hint_s += delta
	if _hint_s < HINT_AFTER_S or _hint_pause_s > 0.0 or not bond.gives_golden_hints(partner.partner_id) or not partner.visible:
		return
	# Only one of the two speaks: Rafi unless he is not there.
	if partner.partner_id == PartnerProfile.MEIR and bond.gives_golden_hints(PartnerProfile.RAFI) and bond.comes_along(PartnerProfile.RAFI):
		return
	_hint_pause_s = HINT_AGAIN_S
	give_hint(step)


func give_hint(step: MissionStep) -> void:
	if step.location_id != &"" and MissionManager.has_location(step.location_id):
		RadioSystem.place_mark(MissionManager.get_location_position(step.location_id))
	partner.report("OFF_HINT_%s" % String(partner.partner_id).to_upper(), {"what": tr(step.hint_key) if not step.hint_key.is_empty() else ""})


# --- bandage -----------------------------------------------------------------------------------------------------------------------------

## The small bandage on the upper arm until the morning (Dr. Levi's; no blood).
func _update_band() -> void:
	var wears: bool = bond.wears_bandage(partner.partner_id)
	if wears == (_band != null) or partner.model == null or partner.model.skeleton == null:
		return
	if not wears:
		_band.queue_free()
		_band = null
		return
	_band = BoneAttachment3D.new()
	_band.name = "Bandage"
	_band.bone_name = HumanMeshBuilder.BONE_NAMES[HumanMeshBuilder.Bone.UPPER_ARM_L]
	partner.model.skeleton.add_child(_band)
	var ring: MeshInstance3D = MeshInstance3D.new()
	var tube: CylinderMesh = CylinderMesh.new()
	tube.top_radius = 0.071
	tube.bottom_radius = 0.069
	tube.height = 0.085
	tube.radial_segments = 14
	tube.rings = 1
	var cloth: StandardMaterial3D = StandardMaterial3D.new()
	cloth.albedo_color = Color(0.93, 0.92, 0.88)
	cloth.roughness = 0.95
	tube.material = cloth
	ring.mesh = tube
	ring.position = Vector3(0.0, BAND_UP_M, 0.0)
	ring.visibility_range_end = 40.0
	_band.add_child(ring)
