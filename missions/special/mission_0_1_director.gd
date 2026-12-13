class_name Mission01Director
extends Node3D
## Mission 0.1 ("first day"). In the playable world (GameWorld, `setup_district`) it runs in the full South
## Quarter: the tour goes through the rooms of the real station on Street 4, the call sends the officer to
## Shaul's grocery on Street 3 (layout location loc_grocery), and the optional objective fails when the thief
## crosses Street 5. On the old stage-0 street (SliceMain, `setup`) the same mission uses the street's grocery
## and, without a station, marked spots on the north sidewalk. Places what the mission data asks for
## (data/missions/m_0_1.tres): Rafi (follows the player), Meir, Buddy, Shalom, the weapons locker and the
## grocery thief; registers the locations with MissionManager; turns the world events (talk / use with E,
## tackle and cuff with F) into mission events; makes the thief run when the chase step starts. A scripted
## demo (`run_demo`) plays the whole mission for tests and screenshots.

signal demo_finished(completed: bool)
## The player talked to Rafi while mission 0.1 is open but not running (the briefing was put off).
signal briefing_wanted(mission_id: StringName)

const MISSION_ID: StringName = &"m_0_1"
const THIEF_ID: StringName = &"thief"
const LOCKER_ID: StringName = &"weapons_locker"
const META_MISSION_ID: StringName = &"mission_id"
const ARRESTABLE_GROUP: StringName = &"arrestable"
const LOC_STAFF_ROOM: StringName = &"loc_station_staff_room"
const LOC_CELLS: StringName = &"loc_station_cells"
const LOC_GARAGE: StringName = &"loc_station_garage"
const LOC_GROCERY: StringName = &"loc_grocery"
const GROCERY_LOT_ID: StringName = &"lot_grocery"
const STREET_5_ID: StringName = &"street_5"
const EVENT_CROSSED_STREET_5: StringName = &"crossed_street_5"
const THIEF_LOOK_SEED: int = 7311
const BUDDY_LOOK_SEED: int = 5120
const LOCKER_SIZE: Vector3 = Vector3(0.9, 1.9, 0.55)
const LOCKER_COLOR: Color = Color(0.32, 0.36, 0.4)
const MARKER_COLOR: Color = Color(0.36, 0.62, 1.0)
const MARKER_HEIGHT: float = 0.06
const MARKER_FONT_SIZE: int = 64
const MARKER_PIXEL_SIZE: float = 0.013
const MARKER_OUTLINE: int = 16
const BEACON_HEIGHT_M: float = 7.0
const BEACON_RADIUS_M: float = 0.12
const STATION_LABEL_HEIGHT_M: float = 6.5
const STATION_FONT_SIZE: int = 96
const STATION_PIXEL_SIZE: float = 0.02
## Demo: how close the officer gets behind the running thief before the tackle.
const DEMO_TACKLE_DISTANCE_M: float = 1.2
## Demo: how far behind the running thief the officer follows while the tackle is held back.
const DEMO_FOLLOW_DISTANCE_M: float = 3.5
const DEMO_CUFF_STEP_S: float = 1.0 / 30.0

var settings: SliceSettings
## Demo: the scripted officer runs behind the thief but tackles only once the thief is this far from the
## grocery door (m; 0 = at once). GameWorld's "chase" picture sets it, so the run is seen on the sidewalk.
var demo_tackle_after_m: float = 0.0
## The stage-0 street (SliceMain); null in the district.
var street: Stage0Street = null
## The district layout when the mission runs in the full South Quarter (GameWorld); null on the stage-0 street.
var district_layout: DistrictLayout = null
## Unit direction from the grocery's sidewalk point to its shop front (the thief's doorway side).
var grocery_front_dir: Vector3 = Vector3.FORWARD
## The enterable station (station agent). Set before setup(): the tour rooms, the people and the weapons locker
## are then the real rooms of StationBuilding; null = the old marked spots on the north sidewalk.
var station: StationBuilding = null
const SHALOM_NAME_KEY: String = "RADIO_NAME_SHALOM"
var shalom: SlicePartner
var player: PlayerController
var rafi: SlicePartner
var meir: SlicePartner
var buddy: SlicePartner
var thief: TestSuspect
var locker: Interactable
var grocery_point: Vector3 = Vector3.ZERO
var player_start: Transform3D = Transform3D.IDENTITY

## location id -> marker node (ring + label)
var _markers: Dictionary[StringName, Node3D] = {}
## location id -> position
var _locations: Dictionary[StringName, Vector3] = {}
var _demo: bool = false
var _demo_wait_s: float = 0.0
var _chase_started: bool = false
var _street5_reported: bool = false


## Builds the mission props on [param street_node] around [param player_node]. Call once after both are in
## the tree.
func setup(street_node: Stage0Street, player_node: PlayerController, slice_settings: SliceSettings) -> void:
	street = street_node
	_setup_common(player_node, slice_settings)


## Builds the mission in the full district of [param layout] (GameWorld): the grocery is the layout's
## loc_grocery in front of lot_grocery, the tour rooms are those of [member station] (set it first).
func setup_district(layout: DistrictLayout, player_node: PlayerController, slice_settings: SliceSettings) -> void:
	district_layout = layout
	_setup_common(player_node, slice_settings)


func _setup_common(player_node: PlayerController, slice_settings: SliceSettings) -> void:
	player = player_node
	settings = slice_settings
	_compute_places()
	_build_markers()
	_build_people()
	_build_locker()
	_build_thief()
	for location_id: StringName in _locations.keys():
		MissionManager.register_location_position(location_id, _locations[location_id])
	MissionManager.step_started.connect(_on_step_started)
	MissionManager.mission_completed.connect(_on_mission_ended.bind(true))
	MissionManager.mission_failed.connect(_on_mission_failed)
	player.interaction_completed.connect(_on_interaction_completed)
	_show_marker(&"")
	_enable_targets(null)


## Position of a mission location of this mission (Vector3.ZERO when unknown).
func get_location(location_id: StringName) -> Vector3:
	return _locations.get(location_id, Vector3.ZERO)


## The sidewalk spot in front of a building front at [param x] on the north (+1) or south (-1) side.
func sidewalk_point(x: float, side: float) -> Vector3:
	var layout: StreetKit.Layout = street.layout
	return Vector3(x, 0.0, side * (layout.half_road + layout.sidewalk_width * 0.5))


func _compute_places() -> void:
	if district_layout != null:
		_compute_district_places()
		return
	var layout: StreetKit.Layout = street.layout
	var grocery: Node3D = street.get_node_or_null(settings.grocery_building_name) as Node3D
	var grocery_x: float = -24.0
	var front_z: float = -(layout.half_road + layout.sidewalk_width)
	if grocery != null:
		grocery_x = grocery.global_position.x
		front_z = grocery.global_position.z
	grocery_point = Vector3(grocery_x, 0.0, front_z + layout.sidewalk_width * 0.5)
	grocery_front_dir = Vector3.FORWARD
	_locations[LOC_GROCERY] = grocery_point
	if station != null:
		# The real station: start in the lobby facing Rafi; the tour goes through its rooms.
		player_start = station.get_player_start()
		_locations[LOC_STAFF_ROOM] = station.get_room_point(StationBuilding.ROOM_STAFF)
		_locations[LOC_CELLS] = station.get_room_point(StationBuilding.ROOM_CELLS)
		_locations[LOC_GARAGE] = station.get_room_point(StationBuilding.ROOM_GARAGE)
		return
	var start_pos: Vector3 = grocery_point + Vector3(settings.player_start_offset_x, 0.0, 0.0)
	# Face west along the sidewalk, toward the grocery and the station spots.
	player_start = Transform3D(Basis(Vector3.UP, PI * 0.5), start_pos)
	_locations[LOC_STAFF_ROOM] = sidewalk_point(settings.staff_room_x, 1.0)
	_locations[LOC_CELLS] = sidewalk_point(settings.cells_x, 1.0)
	_locations[LOC_GARAGE] = sidewalk_point(settings.garage_x, 1.0)


## District places: Shaul's grocery from the layout (its sidewalk point and the shop front it faces), the
## station rooms for the tour, the start in the lobby facing Rafi.
func _compute_district_places() -> void:
	var loc: Dictionary = district_layout.get_location(LOC_GROCERY)
	grocery_point = loc.get("position", Vector3.ZERO)
	var lot: Dictionary = district_layout.get_lot(GROCERY_LOT_ID)
	if not lot.is_empty():
		var front: Vector3 = DistrictGenerator.lot_transform(lot, Vector3.ZERO).origin - grocery_point
		front.y = 0.0
		if front.length() > 0.01:
			grocery_front_dir = front.normalized()
	_locations[LOC_GROCERY] = grocery_point
	player_start = station.get_player_start()
	_locations[LOC_STAFF_ROOM] = station.get_room_point(StationBuilding.ROOM_STAFF)
	_locations[LOC_CELLS] = station.get_room_point(StationBuilding.ROOM_CELLS)
	_locations[LOC_GARAGE] = station.get_room_point(StationBuilding.ROOM_GARAGE)


## Sidewalk width of the street the grocery stands on.
func _sidewalk_width() -> float:
	return district_layout.sidewalk_width if district_layout != null else street.layout.sidewalk_width


func _build_markers() -> void:
	var names: Dictionary[StringName, String] = {
		LOC_STAFF_ROOM: "SLICE_LOC_STAFF_ROOM",
		LOC_CELLS: "SLICE_LOC_CELLS",
		LOC_GARAGE: "SLICE_LOC_GARAGE",
		LOC_GROCERY: "",
	}
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = MARKER_COLOR
	material.emission_enabled = true
	material.emission = MARKER_COLOR
	material.emission_energy_multiplier = 1.2
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color.a = 0.55
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for location_id: StringName in names.keys():
		var marker: Node3D = Node3D.new()
		marker.name = "Marker_%s" % location_id
		add_child(marker)
		marker.global_position = _locations[location_id]
		var ring: MeshInstance3D = MeshInstance3D.new()
		var cylinder: CylinderMesh = CylinderMesh.new()
		cylinder.top_radius = settings.marker_radius_m
		cylinder.bottom_radius = settings.marker_radius_m
		cylinder.height = MARKER_HEIGHT
		ring.mesh = cylinder
		ring.material_override = material
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position.y = 0.22
		marker.add_child(ring)
		var beacon: MeshInstance3D = MeshInstance3D.new()
		var beam: CylinderMesh = CylinderMesh.new()
		beam.top_radius = BEACON_RADIUS_M * 0.3
		beam.bottom_radius = BEACON_RADIUS_M
		beam.height = BEACON_HEIGHT_M
		beacon.mesh = beam
		beacon.material_override = material
		beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beacon.position.y = BEACON_HEIGHT_M * 0.5
		marker.add_child(beacon)
		var key: String = names[location_id]
		if not key.is_empty():
			var label: Label3D = Label3D.new()
			label.text = tr(key)
			label.font = UIManager.get_font(&"ui_bold")
			label.font_size = MARKER_FONT_SIZE
			label.pixel_size = MARKER_PIXEL_SIZE
			label.outline_size = MARKER_OUTLINE
			label.modulate = Color(0.85, 0.92, 1.0)
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.position.y = settings.marker_label_height_m
			marker.add_child(label)
		_markers[location_id] = marker
	if station == null:
		_build_station_label()


## A big "station" name over the stand-in rooms, so the player finds them from the grocery.
func _build_station_label() -> void:
	var staff: Vector3 = _locations[LOC_STAFF_ROOM]
	var cells: Vector3 = _locations[LOC_CELLS]
	var label: Label3D = Label3D.new()
	label.name = "StationLabel"
	label.text = tr("SLICE_LOC_STATION")
	label.font = UIManager.get_font(&"title_black")
	label.font_size = STATION_FONT_SIZE
	label.pixel_size = STATION_PIXEL_SIZE
	label.outline_size = MARKER_OUTLINE
	label.modulate = Color(0.85, 0.92, 1.0)
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	add_child(label)
	label.global_position = (staff + cells) * 0.5 + Vector3(0.0, STATION_LABEL_HEIGHT_M, street.layout.sidewalk_width)


func _build_people() -> void:
	if station != null:
		_build_station_people()
		return
	rafi = _make_person(&"rafi", HumanLook.partner_rafi(), player_start.origin + settings.partner_start_offset)
	rafi.follow_target = player
	rafi.following = true
	var staff: Vector3 = _locations[LOC_STAFF_ROOM]
	meir = _make_person(&"meir", HumanLook.partner_meir(), staff + Vector3(settings.meir_offset_x, 0.0, 0.0))
	var buddy_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	buddy_rng.seed = BUDDY_LOOK_SEED
	var garage: Vector3 = _locations[LOC_GARAGE]
	buddy = _make_person(&"buddy", HumanLook.random_civilian(buddy_rng), garage + Vector3(settings.buddy_offset_x, 0.0, 0.0))
	meir.face_point(staff + Vector3.BACK * 4.0)
	buddy.face_point(garage + Vector3.BACK * 4.0)


## People in the real station: Rafi in the lobby facing the officer, Meir in the staff room, Buddy in the
## garage, Shalom behind his dispatch desk (no talk point in 0.1; his lines come over the radio).
func _build_station_people() -> void:
	rafi = _make_person(&"rafi", HumanLook.partner_rafi(), station.get_spot(StationBuilding.SPOT_RAFI))
	rafi.face_point(player_start.origin)
	rafi.follow_target = player
	rafi.following = true
	meir = _make_person(&"meir", HumanLook.partner_meir(), station.get_spot(StationBuilding.SPOT_MEIR))
	meir.face_point(station.get_room_point(StationBuilding.ROOM_STAFF))
	var buddy_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	buddy_rng.seed = BUDDY_LOOK_SEED
	buddy = _make_person(&"buddy", HumanLook.random_civilian(buddy_rng), station.get_spot(StationBuilding.SPOT_BUDDY))
	buddy.face_point(station.get_room_point(StationBuilding.ROOM_GARAGE))
	var shalom_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	shalom_rng.seed = BUDDY_LOOK_SEED + 1
	shalom = _make_person(&"shalom", HumanLook.police_officer(shalom_rng), station.get_spot(StationBuilding.SPOT_SHALOM),
			SHALOM_NAME_KEY)
	shalom.face_point(station.get_room_point(StationBuilding.ROOM_LOBBY))
	shalom.talk_point.enabled = false


func _make_person(person_id: StringName, person_look: HumanLook, at: Vector3, label_key: String = "") -> SlicePartner:
	var person: SlicePartner = SlicePartner.new()
	person.name = String(person_id).capitalize()
	person.person_id = person_id
	person.name_key = label_key
	person.look = person_look
	person.settings = settings
	add_child(person)
	person.global_position = at + Vector3.UP * 0.4
	person.talk_point.set_meta(META_MISSION_ID, person_id)
	return person


func _build_locker() -> void:
	if station != null:
		# The empty weapons locker in the station's armory.
		locker = station.weapons_locker
		locker.set_meta(META_MISSION_ID, LOCKER_ID)
		return
	var cells: Vector3 = sidewalk_point(settings.locker_x, 1.0)
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "WeaponsLocker"
	body.collision_layer = Constants.PHYSICS_LAYER_WORLD
	body.collision_mask = 0
	add_child(body)
	body.global_position = cells + Vector3(0.0, 0.0, street.layout.sidewalk_width * 0.5 - LOCKER_SIZE.z)
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = LOCKER_SIZE
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = LOCKER_SIZE.y * 0.5 + 0.15
	body.add_child(collision)
	var mesh: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = LOCKER_SIZE
	mesh.mesh = box
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = LOCKER_COLOR
	material.metallic = 0.6
	material.roughness = 0.45
	mesh.material_override = material
	mesh.position.y = LOCKER_SIZE.y * 0.5 + 0.15
	body.add_child(mesh)
	var label: Label3D = Label3D.new()
	label.text = tr("SLICE_LOC_LOCKER")
	label.font = UIManager.get_font(&"ui_bold")
	label.font_size = MARKER_FONT_SIZE
	label.pixel_size = MARKER_PIXEL_SIZE * 0.8
	label.outline_size = MARKER_OUTLINE
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = LOCKER_SIZE.y + 0.6
	body.add_child(label)
	locker = Interactable.new()
	locker.name = "Use"
	locker.kind = Interactable.KIND_USE
	locker.prompt_key = "SLICE_PROMPT_LOCKER"
	locker.range_m = 2.4
	locker.position = Vector3(0.0, 1.0, 0.0)
	locker.set_meta(META_MISSION_ID, LOCKER_ID)
	body.add_child(locker)


func _build_thief() -> void:
	thief = (load("res://actors/common/test_suspect.tscn") as PackedScene).instantiate() as TestSuspect
	thief.name = "Thief"
	thief.surrender_chance = 0.0
	thief.may_flee_on_approach = false
	thief.flee_speed = settings.thief_flee_speed
	thief.flee_area_radius = settings.thief_flee_radius_m
	thief.look_seed = THIEF_LOOK_SEED
	var door: Vector3 = grocery_point + grocery_front_dir * (_sidewalk_width() * 0.5 - settings.thief_door_offset_m)
	thief.position = door + Vector3.UP * 0.4
	# Back to the shop front, as he steps out of the doorway.
	thief.rotation.y = wrapf(atan2(grocery_front_dir.x, grocery_front_dir.z) + PI, -PI, PI)
	add_child(thief)
	# The test suspect does not report to MissionManager by itself, so the director connects him (once). An AI
	# Suspect (GameWorld.spawn_suspect / ActorFactory) reports by his id himself and must not be connected too.
	MissionManager.connect_arrestable(thief.arrestable, THIEF_ID)
	# The theft happens when the dispatcher's call comes in (the go-to-grocery step): until then the thief
	# is not in the street, so nobody shouts at him or tackles him before the mission wants it.
	set_thief_present(false)


## Puts the thief in the grocery doorway (true) or takes him out of the street (false).
func set_thief_present(present: bool) -> void:
	thief.visible = present
	thief.process_mode = Node.PROCESS_MODE_INHERIT if present else Node.PROCESS_MODE_DISABLED
	thief.collision_layer = Constants.PHYSICS_LAYER_CHARACTERS if present else 0
	if thief.arrestable != null:
		thief.arrestable.process_mode = thief.process_mode
		# Officers find people through this group: a thief who is not there must not be found.
		if present and not thief.arrestable.is_in_group(ARRESTABLE_GROUP):
			thief.arrestable.add_to_group(ARRESTABLE_GROUP)
		elif not present and thief.arrestable.is_in_group(ARRESTABLE_GROUP):
			thief.arrestable.remove_from_group(ARRESTABLE_GROUP)


## Only the person or object the current step waits for answers E (Rafi also when no mission runs).
func _enable_targets(step: MissionStep) -> void:
	var wanted: StringName = &""
	if step != null and (step.step_type == &"talk" or step.step_type == &"interact"):
		wanted = step.target_id
	for person: SlicePartner in [rafi, meir, buddy]:
		person.talk_point.enabled = person.person_id == wanted
	locker.enabled = wanted == LOCKER_ID
	if step == null and not MissionManager.is_completed(MISSION_ID):
		rafi.talk_point.enabled = true


func _show_marker(location_id: StringName) -> void:
	for id: StringName in _markers.keys():
		_markers[id].visible = id == location_id


# --- Mission events ----------------------------------------------------------------------------------------

func _on_step_started(mission_id: StringName, _index: int, _hint: String) -> void:
	if mission_id != MISSION_ID:
		return
	var step: MissionStep = MissionManager.get_current_step()
	if step == null:
		return
	_demo_wait_s = settings.demo_action_delay_s
	_show_marker(step.location_id if step.step_type == &"go_to" else &"")
	_enable_targets(step)
	if step.location_id == LOC_GROCERY or step.step_type == &"chase_foot":
		if not thief.visible and not thief.arrestable.is_arrested():
			set_thief_present(true)
	if step.step_type == &"chase_foot" and not _chase_started:
		start_chase()


## The thief sees the officer and runs (start of the chase step).
func start_chase() -> void:
	_chase_started = true
	if thief.arrestable.state == ArrestableComponent.State.FREE:
		thief.arrestable.receive_shout(player.global_position, false)
	if thief.arrestable.state != ArrestableComponent.State.FLEEING:
		thief.arrestable.force_state(ArrestableComponent.State.FLEEING)


func _on_interaction_completed(interactable: Interactable) -> void:
	if not interactable.has_meta(META_MISSION_ID):
		return
	var target_id: StringName = StringName(str(interactable.get_meta(META_MISSION_ID)))
	if not MissionManager.has_active_mission():
		if target_id == &"rafi" and not MissionManager.is_completed(MISSION_ID):
			briefing_wanted.emit(MISSION_ID)
		return
	MissionManager.report_event(&"interacted", target_id)


func _on_mission_ended(_mission_id: StringName, completed: bool) -> void:
	_show_marker(&"")
	_enable_targets.call_deferred(null)
	if _demo:
		_demo = false
		demo_finished.emit(completed)


func _on_mission_failed(_mission_id: StringName, _reason_key: String) -> void:
	_on_mission_ended(_mission_id, false)


# --- Scripted demo (tests, screenshots) --------------------------------------------------------------------

## Plays mission 0.1 by itself: walks (teleports) the officer to each place, talks, uses the locker, runs
## after the thief, tackles and cuffs him with the real PlayerController calls, answers the choice.
func run_demo() -> void:
	_demo = true
	player.input_enabled = false
	_demo_wait_s = settings.demo_action_delay_s
	if not MissionManager.has_active_mission():
		MissionManager.start_mission(MISSION_ID, true)


func is_demo_running() -> bool:
	return _demo


func _physics_process(delta: float) -> void:
	_check_street_5()
	if not _demo or not MissionManager.has_active_mission():
		return
	var step: MissionStep = MissionManager.get_current_step()
	if step == null:
		return
	match step.step_type:
		&"chase_foot":
			_demo_chase()
		&"arrest":
			_demo_cuff(delta)
		_:
			_demo_wait_s -= delta
			if _demo_wait_s > 0.0:
				return
			_demo_wait_s = settings.demo_action_delay_s * 2.0
			_demo_do_step(step)


func _demo_do_step(step: MissionStep) -> void:
	match step.step_type:
		&"go_to", &"escort":
			_teleport_player(get_location(step.location_id))
		&"talk":
			if step.target_id != &"":
				var person: SlicePartner = _person(step.target_id)
				if person != null:
					_teleport_player(person.global_position + Vector3(0.0, 0.0, 1.4))
					player.interaction_completed.emit(person.talk_point)
		&"interact":
			if step.target_id == LOCKER_ID:
				if station != null:
					_teleport_player(station.get_room_point(StationBuilding.ROOM_ARMORY))
				else:
					_teleport_player(locker.global_position + Vector3(0.0, -1.0, -1.4))
				player.interaction_completed.emit(locker)
			else:
				MissionManager.report_event(&"interacted", step.target_id)
		&"choice":
			RadioSystem.answer_request(true)
		_:
			MissionManager.complete_current_step()


func _demo_chase() -> void:
	if thief.arrestable.state != ArrestableComponent.State.FLEEING or player.mode != PlayerController.Mode.NORMAL:
		return
	var run: Vector3 = thief.velocity
	run.y = 0.0
	var back: Vector3 = -run.normalized() if run.length() > 0.1 else Vector3.BACK
	var hold_tackle: bool = thief.global_position.distance_to(grocery_point) < demo_tackle_after_m
	var spot: Vector3 = thief.global_position + back * (DEMO_FOLLOW_DISTANCE_M if hold_tackle else DEMO_TACKLE_DISTANCE_M)
	player.global_position = Vector3(spot.x, thief.global_position.y, spot.z)
	player.velocity = Vector3.ZERO
	var to_thief: Vector3 = thief.global_position - player.global_position
	player.set_facing_yaw(atan2(-to_thief.x, -to_thief.z))
	if hold_tackle:
		return
	player.press_takedown()


func _demo_cuff(delta: float) -> void:
	var state: ArrestableComponent.State = thief.arrestable.state
	if state != ArrestableComponent.State.DOWN and state != ArrestableComponent.State.KNEELING:
		return
	if player.mode == PlayerController.Mode.CUFFING:
		player.hold_takedown(maxf(delta, DEMO_CUFF_STEP_S))
		return
	if player.mode != PlayerController.Mode.NORMAL:
		return
	if player.global_position.distance_to(thief.global_position) > 1.2:
		var side: Vector3 = thief.global_position + Vector3(0.0, 0.0, 0.9)
		player.global_position = Vector3(side.x, thief.global_position.y, side.z)
		player.velocity = Vector3.ZERO
	var to_thief: Vector3 = thief.global_position - player.global_position
	player.set_facing_yaw(atan2(-to_thief.x, -to_thief.z))
	player.press_takedown()


## District: the optional objective of 0.1 fails once the running thief reaches the north curb of Street 5.
func _check_street_5() -> void:
	if district_layout == null or _street5_reported or not _chase_started or thief == null or not thief.visible:
		return
	if thief.arrestable.state != ArrestableComponent.State.FLEEING:
		return
	var street_5: Dictionary = district_layout.get_street(STREET_5_ID)
	if street_5.is_empty():
		return
	var north_curb: float = float(street_5["coord"]) - float(street_5.get("half_road", 0.0))
	if thief.global_position.z >= north_curb:
		_street5_reported = true
		MissionManager.report_event(EVENT_CROSSED_STREET_5, THIEF_ID)


func _teleport_player(at: Vector3) -> void:
	player.global_position = at + Vector3.UP * 0.3
	player.velocity = Vector3.ZERO


func _person(person_id: StringName) -> SlicePartner:
	match person_id:
		&"rafi":
			return rafi
		&"meir":
			return meir
		&"buddy":
			return buddy
	return null
