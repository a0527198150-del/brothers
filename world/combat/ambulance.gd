class_name Ambulance
extends AnimatableBody3D
## Dr. Levi's ambulance (partE §2.2-§2.3): a white van with orange stripes, blue lights and the word "ambulance" in
## Hebrew. It really comes: along the street lanes when the world has a lane graph (else straight), stops beside the
## patient 40 to 75 seconds after the call, two medics walk over with a stretcher, take him in, and it drives off.
## One ambulance serves everybody who waits near it (SevereInjury, a recruited officer in the group
## "waiting_for_medics", wounded suspects of the scene). Nothing graphic: the stretcher has a closed blanket.
##   Ambulance.send(world.world_root, patient_position, lane_graph)

signal arrived(at: Vector3)
signal took_patient(patient: Node3D)
signal left

enum State { WAITING, DRIVING_IN, WORKING, DRIVING_OUT, GONE }

const GROUP: StringName = &"ambulances"
const SPEED_MPS: float = 14.0
const APPROACH_M: float = 130.0
const LEAVE_M: float = 120.0
const TURN_RATE: float = 4.0
const SERVE_RADIUS_M: float = 45.0
const CURB_SHIFT_M: float = 1.3
const LIGHT_HZ: float = 2.4
const LABEL_KEY: String = "COMBAT_AMBULANCE_LABEL"
const STRIPE: Color = Color(0.95, 0.45, 0.08)
const BODY_SIZE: Vector3 = Vector3(1.95, 2.0, 5.0)
const SIREN_PATH: String = "res://audio/sfx/siren_hilo.wav"
const MEDIC_WAIT_MAX_S: float = 40.0

var state: State = State.WAITING
var patient_at: Vector3 = Vector3.ZERO
var graph: TrafficLaneGraph = null
## Seconds until it stops beside the patient.
var eta_s: float = 60.0
var medics: Array[Medic] = []
var patients: Array[Node3D] = []
var route: PackedVector3Array = PackedVector3Array()
var out_route: PackedVector3Array = PackedVector3Array()
## Tests: step() is called by hand.
var manual_step: bool = false

var _along: float = 0.0
var _length: float = 0.0
var _work_s: float = 0.0
var _blink: float = 0.0
var _lights: Array[MeshInstance3D] = []
var _light_materials: Array[StandardMaterial3D] = []
var _siren: AudioStreamPlayer3D = null
var _car: TrafficCar = null
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


## Sends one to [param at] (or makes the one on its way serve this patient too). [param seconds] < 0 = 40-75 s.
static func send(parent: Node, at: Vector3, lanes: TrafficLaneGraph = null, seconds: float = -1.0) -> Ambulance:
	for node: Node in parent.get_tree().get_nodes_in_group(GROUP):
		var other: Ambulance = node as Ambulance
		if other != null and other.state < State.WORKING and other.patient_at.distance_to(at) <= SERVE_RADIUS_M:
			return other
	var ambulance: Ambulance = Ambulance.new()
	ambulance.name = "Ambulance"
	ambulance.patient_at = at
	ambulance.graph = lanes
	ambulance._rng.randomize()
	var tuning: CombatTuning = CombatTuning.get_default()
	ambulance.eta_s = seconds if seconds >= 0.0 else ambulance._rng.randf_range(tuning.ambulance_min_s, tuning.ambulance_max_s)
	parent.add_child(ambulance)
	return ambulance


func _ready() -> void:
	add_to_group(GROUP)
	sync_to_physics = false
	collision_layer = 0
	collision_mask = 0
	visible = false
	_plan()
	_build()


func _physics_process(delta: float) -> void:
	if not manual_step:
		step(delta)


## One frame of its work.
func step(delta: float) -> void:
	_blink += delta
	match state:
		State.WAITING:
			eta_s -= delta
			if eta_s <= _length / SPEED_MPS:
				_start_driving()
		State.DRIVING_IN:
			eta_s = maxf(0.0, eta_s - delta)
			if _drive(route, delta, true):
				_arrive()
		State.WORKING:
			_work(delta)
		State.DRIVING_OUT:
			if _drive(out_route, delta, false):
				state = State.GONE
				left.emit()
				queue_free()
	_update_lights()


## Where it is now on its way in, 0..1 (1 = beside the patient).
func get_progress() -> float:
	return clampf(_along / maxf(_length, 0.01), 0.0, 1.0) if state == State.DRIVING_IN else (0.0 if state == State.WAITING else 1.0)


# --- driving ---------------------------------------------------------------------------------------------------

func _start_driving() -> void:
	state = State.DRIVING_IN
	_along = 0.0
	visible = true
	collision_layer = Constants.PHYSICS_LAYER_VEHICLES
	global_position = route[0]
	_face_along(route, 0.0, 1.0)
	if _siren != null:
		_siren.play()


func _arrive() -> void:
	state = State.WORKING
	_work_s = 0.0
	if _siren != null:
		_siren.stop()
	CombatAudio.play_at(self, &"brush", global_position)
	arrived.emit(global_position)
	CombatBus.get_bus().ambulance_arrived.emit(global_position)
	_collect_patients()
	for i: int in 2:
		var medic: Medic = Medic.new()
		medic.name = "Medic%d" % (i + 1)
		medic.setup(self, i)
		get_parent().add_child(medic)
		medic.global_position = to_global(Vector3(-1.5 if i == 0 else 1.5, 0.05, -2.6))
		medics.append(medic)


func _drive(way: PackedVector3Array, delta: float, brakes: bool) -> bool:
	var total: float = _path_length(way)
	var left_m: float = total - _along
	var speed: float = SPEED_MPS
	if brakes:
		speed = minf(speed, maxf(1.2, left_m * 1.1))
	else:
		speed = minf(speed, 2.0 + _along * 0.6)
	_car.set_brake_lights(brakes and left_m < 14.0)
	_along += speed * delta
	global_position = _point_at(way, _along)
	_face_along(way, _along, 1.0 - exp(-TURN_RATE * delta))
	return _along >= total - 0.05


func _face_along(way: PackedVector3Array, along: float, weight: float) -> void:
	var ahead: Vector3 = _point_at(way, along + 3.0) - _point_at(way, along)
	ahead.y = 0.0
	if ahead.length() < 0.05:
		return
	# Cars look along +Z.
	rotation = Vector3(0.0, lerp_angle(rotation.y, atan2(ahead.x, ahead.z), weight), 0.0)


# The way in (about 130 m of street that ends beside the patient) and the way out.
func _plan() -> void:
	route = plan_route(graph, patient_at, APPROACH_M, _rng)
	if route.size() < 2:
		route = _straight_route()
	_length = _path_length(route)
	out_route = plan_leaving(graph, route, LEAVE_M)


## Lane way of about [param wanted_m] that ends at the lane point nearest to [param at] (moved to the kerb), found
## by walking the graph backwards. Empty when there is no lane within reach.
static func plan_route(lanes: TrafficLaneGraph, at: Vector3, wanted_m: float, rng: RandomNumberGenerator) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	if lanes == null or lanes.get_lane_count() == 0:
		return out
	var best_lane: int = -1
	var best_index: int = 0
	var best_point: Vector3 = Vector3.ZERO
	var best_distance: float = 90.0
	for lane: int in lanes.get_lane_count():
		if lanes.lane_junction[lane]:
			continue
		var points: PackedVector3Array = lanes.lane_points[lane]
		for i: int in range(1, points.size()):
			var near: Vector3 = Geometry3D.get_closest_point_to_segment(at, points[i - 1], points[i])
			var distance: float = Vector2(near.x - at.x, near.z - at.z).length()
			if distance < best_distance:
				best_distance = distance
				best_lane = lane
				best_index = i
				best_point = near
	if best_lane < 0:
		return out
	var backwards: Dictionary = {}
	for lane: int in lanes.get_lane_count():
		for next: int in lanes.lane_next[lane]:
			if not backwards.has(next):
				backwards[next] = []
			(backwards[next] as Array).append(lane)
	# The last bit: to the kerb on the right.
	var points_here: PackedVector3Array = lanes.lane_points[best_lane]
	var direction: Vector3 = (points_here[best_index] - points_here[best_index - 1]).normalized()
	var stop: Vector3 = best_point + direction.cross(Vector3.UP).normalized() * CURB_SHIFT_M
	var reversed: PackedVector3Array = PackedVector3Array([stop])
	for i: int in range(best_index - 1, -1, -1):
		reversed.append(points_here[i])
	var lane_now: int = best_lane
	var seen: Dictionary = {best_lane: true}
	while _path_length(reversed) < wanted_m:
		var before: Array = backwards.get(lane_now, []) as Array
		var choices: Array[int] = []
		for lane: Variant in before:
			if not seen.has(lane):
				choices.append(int(lane))
		if choices.is_empty():
			break
		lane_now = choices[rng.randi_range(0, choices.size() - 1)]
		seen[lane_now] = true
		var points: PackedVector3Array = lanes.lane_points[lane_now]
		for i: int in range(points.size() - 1, -1, -1):
			reversed.append(points[i])
	for i: int in range(reversed.size() - 1, -1, -1):
		if out.is_empty() or out[out.size() - 1].distance_to(reversed[i]) > 0.3:
			out.append(reversed[i])
	return _cut_start(out, wanted_m)


## The way out: on along the lanes from where it stopped.
static func plan_leaving(lanes: TrafficLaneGraph, way_in: PackedVector3Array, wanted_m: float) -> PackedVector3Array:
	var stop: Vector3 = way_in[way_in.size() - 1]
	var direction: Vector3 = (stop - way_in[maxi(way_in.size() - 2, 0)])
	direction.y = 0.0
	direction = direction.normalized() if direction.length() > 0.05 else Vector3.BACK
	var out: PackedVector3Array = PackedVector3Array([stop])
	if lanes != null:
		var lane_now: int = _lane_at(lanes, stop)
		var from: Vector3 = stop
		while lane_now >= 0 and _path_length(out) < wanted_m:
			for point: Vector3 in lanes.lane_points[lane_now]:
				if (point - from).dot(direction) > 2.0 or out.size() > 1:
					out.append(point)
			var nexts: PackedInt32Array = lanes.lane_next[lane_now]
			lane_now = nexts[0] if not nexts.is_empty() else -1
	if _path_length(out) < 20.0:
		out = PackedVector3Array([stop, stop + direction * wanted_m * 0.6])
	return out


static func _lane_at(lanes: TrafficLaneGraph, at: Vector3) -> int:
	var best: int = -1
	var best_distance: float = 6.0
	for lane: int in lanes.get_lane_count():
		if lanes.lane_junction[lane]:
			continue
		var points: PackedVector3Array = lanes.lane_points[lane]
		for i: int in range(1, points.size()):
			var distance: float = Geometry3D.get_closest_point_to_segment(at, points[i - 1], points[i]).distance_to(at)
			if distance < best_distance:
				best_distance = distance
				best = lane
	return best


# No streets known (a mission hall, a test arena): the longest clear straight line that ends 5 m from him.
func _straight_route() -> PackedVector3Array:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var best_direction: Vector3 = Vector3.BACK
	var best_length: float = 0.0
	for i: int in 16:
		var direction: Vector3 = Vector3.BACK.rotated(Vector3.UP, TAU * float(i) / 16.0)
		var from: Vector3 = patient_at + Vector3.UP * 1.0
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + direction * 80.0, Constants.PHYSICS_LAYER_WORLD))
		var length: float = 80.0 if hit.is_empty() else from.distance_to(hit["position"] as Vector3) - 3.0
		if length > best_length:
			best_length = length
			best_direction = direction
	return PackedVector3Array([patient_at + best_direction * maxf(best_length, 14.0), patient_at + best_direction * 5.0])


static func _path_length(way: PackedVector3Array) -> float:
	var total: float = 0.0
	for i: int in range(1, way.size()):
		total += way[i - 1].distance_to(way[i])
	return total


static func _point_at(way: PackedVector3Array, along: float) -> Vector3:
	var left_m: float = along
	for i: int in range(1, way.size()):
		var length: float = way[i - 1].distance_to(way[i])
		if left_m <= length:
			return way[i - 1].lerp(way[i], left_m / maxf(length, 0.001))
		left_m -= length
	if way.size() >= 2 and left_m > 0.0:
		return way[way.size() - 1] + (way[way.size() - 1] - way[way.size() - 2]).normalized() * left_m
	return way[way.size() - 1]


static func _cut_start(way: PackedVector3Array, wanted_m: float) -> PackedVector3Array:
	var extra: float = _path_length(way) - wanted_m
	if extra <= 0.0:
		return way
	var out: PackedVector3Array = PackedVector3Array([_point_at(way, extra)])
	var walked: float = 0.0
	for i: int in range(1, way.size()):
		walked += way[i - 1].distance_to(way[i])
		if walked > extra + 0.3:
			out.append(way[i])
	return out


# --- work ----------------------------------------------------------------------------------------------------------

## Everybody near who waits for medics: badly hurt first, then recruited officers.
func _collect_patients() -> void:
	patients.clear()
	for group: StringName in [SevereInjury.GROUP, PartnerCombat.WAITING_GROUP]:
		for node: Node in get_tree().get_nodes_in_group(group):
			var patient: Node3D = get_patient_body(node)
			if patient == null or patients.has(patient) or patient.global_position.distance_to(global_position) > SERVE_RADIUS_M * 1.6:
				continue
			patients.append(patient)


static func get_patient_body(node: Node) -> Node3D:
	if node is SevereInjury:
		return (node as SevereInjury).suspect if not (node as SevereInjury).over else null
	if node is PartnerCombat:
		return (node as PartnerCombat).partner
	return node as Node3D


func _work(delta: float) -> void:
	_work_s += delta
	for medic: Medic in medics:
		if manual_step:
			medic.step(delta)
	var lead: Medic = medics[0]
	var target: Node3D = patients[0] if not patients.is_empty() and is_instance_valid(patients[0]) else null
	match lead.task:
		Medic.Task.WAIT:
			if target == null:
				if not patients.is_empty():
					patients.remove_at(0)
				elif _work_s > 3.0:
					_send_medics_back()
			else:
				_work_s = 0.0
				for medic: Medic in medics:
					medic.go_to_patient(target)
		Medic.Task.TO_PATIENT:
			if _work_s > MEDIC_WAIT_MAX_S:
				lead.jump_to_patient()
		Medic.Task.TREATING:
			if lead.is_done_treating():
				_take(target)
				for medic: Medic in medics:
					medic.carry_back()
				_work_s = 0.0
		Medic.Task.CARRYING, Medic.Task.BACK:
			if lead.is_at_ambulance() or _work_s > MEDIC_WAIT_MAX_S:
				if not patients.is_empty():
					for medic: Medic in medics:
						medic.task = Medic.Task.WAIT
				else:
					_drive_off()


func _take(patient: Node3D) -> void:
	patients.erase(patient)
	if patient == null or not is_instance_valid(patient):
		return
	if patient is Suspect:
		var suspect: Suspect = patient as Suspect
		if suspect.combat.severe != null:
			suspect.combat.severe.finish_saved()
		suspect.go_to_hospital()
	elif patient is Partner:
		(patient as Partner).combat.on_medics_took()
	elif patient.has_method("on_medics_took"):
		patient.call("on_medics_took")
	took_patient.emit(patient)


func _send_medics_back() -> void:
	for medic: Medic in medics:
		medic.carry_back(false)
	_work_s = 0.0


func _drive_off() -> void:
	for medic: Medic in medics:
		medic.queue_free()
	medics.clear()
	_along = 0.0
	state = State.DRIVING_OUT


# --- looks ---------------------------------------------------------------------------------------------------------

func _build() -> void:
	var shape: CollisionShape3D = CollisionShape3D.new()
	var box: BoxShape3D = BoxShape3D.new()
	box.size = BODY_SIZE
	shape.shape = box
	shape.position = Vector3(0.0, BODY_SIZE.y * 0.5 + 0.1, 0.0)
	add_child(shape)
	_car = TrafficCar.new()
	_car.name = "Van"
	_car.body_type = TrafficCar.Variant.VAN
	_car.paint_color = Color(0.94, 0.95, 0.95)
	add_child(_car)
	var bounds: AABB = _car.mesh_instance.mesh.get_aabb()
	var half_x: float = bounds.end.x
	var roof: float = bounds.end.y
	var stripes: SurfaceTool = SurfaceTool.new()
	stripes.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		GearModelBuilder._box(stripes, Vector3(side * (half_x + 0.004), 0.86, -0.1), Vector3(0.012, 0.16, bounds.size.z * 0.86), STRIPE)
		GearModelBuilder._box(stripes, Vector3(side * (half_x + 0.004), 0.68, -0.1), Vector3(0.012, 0.05, bounds.size.z * 0.86), Color(0.1, 0.25, 0.6))
	GearModelBuilder._box(stripes, Vector3(0.0, roof + 0.03, 0.55), Vector3(1.2, 0.05, 0.26), Color(0.08, 0.08, 0.09))
	var stripe_mesh: MeshInstance3D = MeshInstance3D.new()
	stripe_mesh.name = "Stripes"
	stripe_mesh.mesh = stripes.commit()
	stripe_mesh.material_override = GearModelBuilder.get_material()
	stripe_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stripe_mesh)
	for i: int in 2:
		var lamp: MeshInstance3D = MeshInstance3D.new()
		var lamp_box: BoxMesh = BoxMesh.new()
		lamp_box.size = Vector3(0.42, 0.13, 0.22)
		lamp.mesh = lamp_box
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_color = Color(0.1, 0.25, 0.9)
		material.emission_enabled = true
		material.emission = Color(0.2, 0.45, 1.0)
		material.emission_energy_multiplier = 0.2
		lamp.material_override = material
		lamp.position = Vector3(-0.36 if i == 0 else 0.36, roof + 0.11, 0.55)
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(lamp)
		_lights.append(lamp)
		_light_materials.append(material)
	for side: float in [-1.0, 1.0]:
		var label: Label3D = Label3D.new()
		label.text = tr(LABEL_KEY)
		label.font = UIManager.get_font(&"title")
		label.font_size = 72
		label.pixel_size = 0.0055
		label.outline_size = 0
		label.modulate = Color(0.1, 0.25, 0.6)
		label.shaded = true
		label.double_sided = false
		label.position = Vector3(side * (half_x + 0.02), 1.12, -0.55)
		label.rotation.y = PI * 0.5 * side
		add_child(label)
	if ResourceLoader.exists(SIREN_PATH):
		_siren = AudioStreamPlayer3D.new()
		_siren.stream = load(SIREN_PATH) as AudioStream
		_siren.bus = Constants.BUS_SIRENS
		_siren.unit_size = 14.0
		_siren.max_distance = 260.0
		_siren.volume_db = -4.0
		_siren.position = Vector3(0.0, roof, 0.5)
		_siren.finished.connect(func() -> void:
			if state == State.DRIVING_IN:
				_siren.play())
		add_child(_siren)


func _update_lights() -> void:
	var on: bool = state != State.WAITING and state != State.GONE
	var phase: float = fmod(_blink * (LIGHT_HZ * (0.5 if CombatFx._reduced_flashing() else 1.0)), 1.0)
	for i: int in _light_materials.size():
		var bright: bool = on and ((phase < 0.5) == (i == 0))
		_light_materials[i].emission_energy_multiplier = 3.2 if bright else 0.15
