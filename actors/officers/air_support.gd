class_name AirSupport
extends Node
## Eyes from above that the dispatcher sends (partD "special requests"): the drone of the drone room (30-90 s from the
## station, three minutes of battery) and the police helicopter (rank 17: a minute with the helipad, three without;
## searchlight at night). Both hang over the mark, follow a marked man or car, show every runner they see on the map and
## tell the units where he is. The helicopter flies back when nothing moved for a while.

signal craft_arrived(kind: StringName)
signal craft_left(kind: StringName)

const DRONE: StringName = &"drone"
const HELICOPTER: StringName = &"helicopter"
const DRONE_ITEM: StringName = &"drone"
const DRONE_ROOM: StringName = &"drone_room"
const HELICOPTER_ITEM: StringName = &"helicopter"
const HELIPAD: StringName = &"helipad"
const HELICOPTER_RANK: int = 17
## Without the drone room only the drone in the boot flies, up to this far from the player.
const BOOT_DRONE_RANGE_M: float = 400.0
const BOOT_DRONE_S: float = 14.0
const HELIPAD_S: float = 60.0
const NO_HELIPAD_S: float = 180.0
const SCAN_S: float = 0.6
const MAP_MARKER: String = "air_seen_%d"

## One craft in the air.
class Craft:
	var kind: StringName = &""
	var speaker: StringName = &""
	var post: Vector3 = Vector3.ZERO
	var target: WeakRef = null
	var wait_s: float = 0.0
	var left_s: float = 180.0
	var phase: StringName = &"wait"
	var node: Node3D = null
	var lamp: SpotLight3D = null
	var rotor: Node3D = null
	var sound: AudioStreamPlayer3D = null
	var scan_s: float = 0.0
	var angle: float = 0.0
	var seen: Dictionary = {}
	var talk_s: float = 0.0
	var free: bool = false

var sim: UnitSim = null
var crafts: Array[Craft] = []


func setup(unit_sim: UnitSim) -> void:
	sim = unit_sim


func has_craft(kind: StringName) -> bool:
	for craft: Craft in crafts:
		if craft.kind == kind:
			return true
	return false


## Shalom sends the drone to [param at]. True (the answer was spoken here).
func send_drone(at: Vector3) -> bool:
	var player: Vector3 = sim.get_player_position()
	if has_craft(DRONE):
		_find(DRONE).post = at
		_say(&"dispatch", "OFF_DRONE_MOVED")
		return true
	var from_station: bool = EconomySystem.owns(DRONE_ROOM)
	if not from_station and player.distance_to(at) > BOOT_DRONE_RANGE_M:
		_say(&"dispatch", "OFF_DRONE_TOO_FAR")
		return true
	var craft: Craft = Craft.new()
	craft.kind = DRONE
	craft.speaker = _unit_speaker(OfficerConfig.KIND_DRONE)
	craft.post = at
	craft.left_s = 180.0
	var station: Vector3 = OfficerForce.get_station_position()
	craft.wait_s = clampf(station.distance_to(at) / 16.0, 30.0, 90.0) if from_station else BOOT_DRONE_S
	crafts.append(craft)
	_say(&"dispatch", "OFF_DRONE_ETA", {"time": OfficerWords.minutes(craft.wait_s)})
	return true


func send_helicopter(at: Vector3, free: bool = false) -> bool:
	if has_craft(HELICOPTER):
		_find(HELICOPTER).post = at
		_say(_find(HELICOPTER).speaker, "OFF_HELI_MOVED")
		return true
	if not free and RankSystem.rank < HELICOPTER_RANK and not bool(GameState.get_flag(&"mission_helicopter", false)):
		_say(&"dispatch", "OFF_HELI_NONE")
		return true
	var craft: Craft = Craft.new()
	craft.kind = HELICOPTER
	craft.speaker = _unit_speaker(OfficerConfig.KIND_AIR)
	craft.post = at
	craft.left_s = 240.0
	craft.wait_s = HELIPAD_S if EconomySystem.owns(HELIPAD) else NO_HELIPAD_S
	craft.free = free
	crafts.append(craft)
	_say(craft.speaker, "OFF_HELI_ETA", {"time": OfficerWords.minutes(craft.wait_s)})
	return true


func _find(kind: StringName) -> Craft:
	for craft: Craft in crafts:
		if craft.kind == kind:
			return craft
	return null


func _unit_speaker(kind: StringName) -> StringName:
	for unit: PoliceUnit in sim.force.units:
		if unit.kind == kind:
			return unit.id
	return &"dispatch"


func _say(speaker: StringName, key: String, args: Dictionary = {}) -> void:
	var full: Dictionary = args.duplicate()
	full["player"] = RadioSystem.get_call_sign(RadioSystem.PLAYER_UNIT)
	full["unit"] = RadioSystem.get_call_sign(speaker)
	RadioSystem.say(speaker, key, RadioSystem.PRIORITY_URGENT if speaker == &"dispatch" else RadioSystem.PRIORITY_NORMAL, full)


## The craft follows this node (a marked runner) until it is gone.
func track(node: Node3D) -> void:
	for craft: Craft in crafts:
		craft.target = weakref(node)


func _process(delta: float) -> void:
	tick(delta)


func tick(delta: float) -> void:
	for craft: Craft in crafts.duplicate():
		_tick_craft(craft, delta)


func _tick_craft(craft: Craft, delta: float) -> void:
	match craft.phase:
		&"wait":
			craft.wait_s -= delta
			if craft.wait_s <= 0.0:
				craft.phase = &"fly"
				_build(craft)
				craft_arrived.emit(craft.kind)
				_say(craft.speaker, "OFF_DRONE_HERE" if craft.kind == DRONE else "OFF_HELI_HERE", {"place": _place(craft.post)})
		&"fly":
			craft.left_s -= delta
			craft.talk_s -= delta
			_move(craft, delta)
			craft.scan_s -= delta
			if craft.scan_s <= 0.0:
				craft.scan_s = SCAN_S
				_scan(craft)
			if craft.left_s <= 0.0:
				craft.phase = &"leave"
				craft.wait_s = 14.0
				_say(craft.speaker, "OFF_DRONE_BATTERY" if craft.kind == DRONE else "OFF_HELI_LEAVES")
		&"leave":
			craft.wait_s -= delta
			if craft.node != null and is_instance_valid(craft.node):
				craft.node.global_position += Vector3(0.3, 0.5, -1.0).normalized() * 24.0 * delta
			_spin(craft, delta)
			if craft.wait_s <= 0.0:
				_remove(craft)


func _place(at: Vector3) -> String:
	return PlaceNames.describe(sim.world.get(&"layout") as DistrictLayout if sim.world != null else null, at)


func _move(craft: Craft, delta: float) -> void:
	var target: Node3D = craft.target.get_ref() as Node3D if craft.target != null else null
	if target != null and is_instance_valid(target):
		craft.post = target.global_position
	craft.angle += delta * (0.22 if craft.kind == HELICOPTER else 0.35)
	var radius: float = 26.0 if craft.kind == HELICOPTER else 7.0
	var height: float = 46.0 if craft.kind == HELICOPTER else 22.0
	if craft.node == null or not is_instance_valid(craft.node):
		return
	var goal: Vector3 = craft.post + Vector3(cos(craft.angle) * radius, height, sin(craft.angle) * radius)
	var before: Vector3 = craft.node.global_position
	craft.node.global_position = before.lerp(goal, 1.0 - exp(-delta * 0.9))
	var move: Vector3 = craft.node.global_position - before
	if Vector2(move.x, move.z).length() > 0.01 * delta * 60.0:
		var yaw: float = atan2(move.x, move.z)
		craft.node.rotation.y = lerp_angle(craft.node.rotation.y, yaw, 1.0 - exp(-delta * 1.4))
		craft.node.rotation.x = clampf(Vector2(move.x, move.z).length() / maxf(delta, 0.001) * 0.008, 0.0, 0.18)
	_spin(craft, delta)
	if craft.lamp != null:
		craft.lamp.visible = TimeWeather.is_night
		if craft.lamp.visible:
			craft.lamp.look_at(craft.post + Vector3(0.01, 0.0, 0.0), Vector3.UP)


func _spin(craft: Craft, delta: float) -> void:
	if craft.rotor != null and is_instance_valid(craft.rotor):
		for blade: Node in craft.rotor.get_children():
			(blade as Node3D).rotate_y(delta * 31.0)


## Runners, hiding men and getaway cars in sight go on the map; the crew says where he is.
func _scan(craft: Craft) -> void:
	var radius: float = 85.0 if craft.kind == HELICOPTER else 60.0
	var now: Dictionary = {}
	for node: Node in sim.get_tree().get_nodes_in_group(Suspect.GROUP):
		var suspect: Suspect = node as Suspect
		if suspect == null or not suspect.is_at_large() or suspect.mode == Suspect.Mode.IDLE:
			continue
		if suspect.global_position.distance_to(craft.post) > radius:
			continue
		var id: int = suspect.get_instance_id()
		now[id] = true
		MapMarkers.add_marker(StringName(MAP_MARKER % id), MapMarkers.KIND_MARK, suspect.global_position, sim.tr("OFF_AIR_SEEN"))
		if craft.target == null or craft.target.get_ref() == null:
			craft.target = weakref(suspect)
		if craft.talk_s <= 0.0:
			craft.talk_s = 20.0
			craft.left_s = maxf(craft.left_s, 45.0) if craft.kind == HELICOPTER else craft.left_s
			_say(craft.speaker, "OFF_AIR_HAS_HIM", {"place": _place(suspect.global_position)})
	for id: Variant in craft.seen.keys():
		if not now.has(id):
			MapMarkers.remove_marker(StringName(MAP_MARKER % int(id)))
	craft.seen = now


func _remove(craft: Craft) -> void:
	for id: Variant in craft.seen.keys():
		MapMarkers.remove_marker(StringName(MAP_MARKER % int(id)))
	if craft.node != null and is_instance_valid(craft.node):
		craft.node.queue_free()
	crafts.erase(craft)
	craft_left.emit(craft.kind)


func _exit_tree() -> void:
	for craft: Craft in crafts.duplicate():
		_remove(craft)


# --- looks -------------------------------------------------------------------------------------------------

func _build(craft: Craft) -> void:
	if sim.world_root == null or sim.data_only:
		return
	craft.node = make_drone() if craft.kind == DRONE else make_helicopter()
	sim.world_root.add_child(craft.node)
	craft.node.global_position = craft.post + (Vector3(60.0, 40.0, 90.0) if craft.kind == DRONE else Vector3(180.0, 90.0, 260.0))
	craft.rotor = craft.node.get_node_or_null("Rotors") as Node3D
	if craft.kind == HELICOPTER:
		craft.lamp = SpotLight3D.new()
		craft.lamp.name = "Searchlight"
		craft.lamp.spot_range = 90.0
		craft.lamp.spot_angle = 7.0
		craft.lamp.light_energy = 14.0
		craft.lamp.light_color = Color(0.92, 0.96, 1.0)
		craft.lamp.shadow_enabled = false
		craft.lamp.position = Vector3(0.0, -0.9, 1.6)
		craft.lamp.visible = false
		craft.node.add_child(craft.lamp)


static func make_drone() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "PoliceDrone"
	var kit: VehicleMeshKit = VehicleMeshKit.new()
	kit.append_mesh(&"body", CarShapeBuilder.rounded_box(Vector3(0.3, 0.12, 0.42), 0.05), Transform3D.IDENTITY)
	kit.add_cylinder(&"dark", 0.05, 0.08, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.09, 0.16)), 10)
	kit.add_box(&"blue", Vector3(0.05, 0.03, 0.03), Transform3D(Basis.IDENTITY, Vector3(0.1, 0.0, -0.22)))
	kit.add_box(&"red", Vector3(0.05, 0.03, 0.03), Transform3D(Basis.IDENTITY, Vector3(-0.1, 0.0, -0.22)))
	var rotors: Node3D = Node3D.new()
	rotors.name = "Rotors"
	root.add_child(rotors)
	for side: float in [1.0, -1.0]:
		for way: float in [1.0, -1.0]:
			var tip: Vector3 = Vector3(0.36 * side, 0.03, 0.34 * way)
			kit.add_box(&"dark", Vector3(0.05, 0.03, 0.5), Transform3D(Basis(Vector3.UP, atan2(tip.x, tip.z)), tip * 0.5))
			kit.add_cylinder(&"dark", 0.03, 0.08, Transform3D(Basis.IDENTITY, tip + Vector3.UP * 0.02), 8)
			var blade: MeshInstance3D = MeshInstance3D.new()
			var box: BoxMesh = BoxMesh.new()
			box.size = Vector3(0.36, 0.008, 0.025)
			blade.mesh = box
			blade.material_override = UnitVehicleModel._paint(Color(0.05, 0.05, 0.05), 0.5)
			blade.position = tip + Vector3.UP * 0.07
			rotors.add_child(blade)
	var ids: Array[StringName] = []
	var part: MeshInstance3D = MeshInstance3D.new()
	var blue: StandardMaterial3D = UnitVehicleModel._lamp(PoliceCarBuilder.COLOR_BAR_BLUE)
	var red: StandardMaterial3D = UnitVehicleModel._lamp(PoliceCarBuilder.COLOR_BAR_RED)
	blue.emission_energy_multiplier = 5.0
	red.emission_energy_multiplier = 5.0
	part.mesh = kit.build({&"body": UnitVehicleModel._paint(Color(0.16, 0.18, 0.22), 0.4), &"dark": UnitVehicleModel._paint(Color(0.03, 0.03, 0.035), 0.5),
			&"blue": blue, &"red": red}, ids)
	root.add_child(part)
	return root


static func make_helicopter() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "PoliceHelicopter"
	var kit: VehicleMeshKit = VehicleMeshKit.new()
	kit.append_mesh(&"white", CarShapeBuilder.rounded_extrusion(PackedVector2Array([Vector2(2.5, -0.55), Vector2(2.7, -0.2), Vector2(2.1, 0.55),
			Vector2(1.2, 0.95), Vector2(-0.9, 1.0), Vector2(-1.6, 0.75), Vector2(-1.8, 0.2), Vector2(-1.2, -0.6), Vector2(1.6, -0.75)]), 0.82, 0.62, 0.14), Transform3D.IDENTITY)
	kit.append_mesh(&"glass", CarShapeBuilder.rounded_extrusion(PackedVector2Array([Vector2(2.68, -0.18), Vector2(2.16, 0.6), Vector2(1.28, 0.98),
			Vector2(1.1, 0.3), Vector2(1.7, -0.28)]), 0.84, 0.65, 0.1), Transform3D.IDENTITY)
	kit.append_mesh(&"navy", CarShapeBuilder.rounded_extrusion(PackedVector2Array([Vector2(-1.3, 0.78), Vector2(-5.6, 0.62), Vector2(-5.7, 0.42),
			Vector2(-1.4, 0.1)]), 0.24, 0.18, 0.05), Transform3D.IDENTITY)
	kit.append_mesh(&"navy", CarShapeBuilder.rounded_extrusion(PackedVector2Array([Vector2(-5.2, 0.5), Vector2(-5.9, 1.55), Vector2(-6.2, 1.55),
			Vector2(-5.85, 0.4)]), 0.05, 0.04, 0.02), Transform3D.IDENTITY)
	kit.append_mesh(&"navy", CarShapeBuilder.rounded_box(Vector3(1.7, 0.06, 0.4), 0.02), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.55, -4.8)))
	for side: float in [1.0, -1.0]:
		kit.add_box(&"navy", Vector3(0.02, 0.3, 2.4), Transform3D(Basis.IDENTITY, Vector3(0.8 * side, -0.05, -0.2)))
		kit.append_mesh(&"dark", CarShapeBuilder.rounded_box(Vector3(0.08, 0.08, 3.1), 0.03), Transform3D(Basis.IDENTITY, Vector3(0.95 * side, -1.2, 0.3)))
		for z: float in [1.1, -0.6]:
			kit.add_box(&"dark", Vector3(0.06, 0.6, 0.06), Transform3D(Basis(Vector3.BACK, -0.35 * side), Vector3(0.82 * side, -0.92, z)))
	kit.add_cylinder(&"dark", 0.09, 0.5, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.2, 0.0)), 10)
	var ids: Array[StringName] = []
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = kit.build({&"white": UnitVehicleModel._paint(UnitVehicleModel.WHITE, 0.3, 0.1), &"navy": UnitVehicleModel._paint(UnitVehicleModel.NAVY, 0.3, 0.2),
			&"glass": UnitVehicleModel._paint(Color(0.03, 0.05, 0.07), 0.05, 0.6), &"dark": UnitVehicleModel._paint(Color(0.05, 0.05, 0.06), 0.5, 0.4)}, ids)
	root.add_child(part)
	var rotors: Node3D = Node3D.new()
	rotors.name = "Rotors"
	root.add_child(rotors)
	var disc: MeshInstance3D = MeshInstance3D.new()
	var blade_kit: VehicleMeshKit = VehicleMeshKit.new()
	for i: int in 4:
		blade_kit.add_box(&"dark", Vector3(0.18, 0.02, 4.6), Transform3D(Basis(Vector3.UP, TAU * float(i) / 4.0), Basis(Vector3.UP, TAU * float(i) / 4.0) * Vector3(0.0, 0.0, 2.3)))
	var blade_ids: Array[StringName] = []
	disc.mesh = blade_kit.build({&"dark": UnitVehicleModel._paint(Color(0.07, 0.07, 0.08), 0.6)}, blade_ids)
	disc.position = Vector3(0.0, 1.42, 0.0)
	rotors.add_child(disc)
	return root
