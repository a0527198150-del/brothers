class_name HarborBridge
extends Node3D
## The Harbor Bridge's moving part (partA): a bascule bridge whose two leaves lift for a ship about every four game
## hours. First bells, red lights and barriers, then (when nobody is on the leaves) the leaves go up, stay, and come down;
## traffic is stopped for about 90 real seconds. While it is not open to cars the gate "harbor_bridge" is closed for all
## traffic (CityRoads.set_gate_closed). Missions: request_open(), hold_open, close_now(), is_open, signals.

signal state_changed(state: int)
## The leaves are all the way up: a ship may pass.
signal opened
## Cars may drive again.
signal reopened_to_traffic

enum State { DOWN, WARNING, RAISING, UP, LOWERING }

const WARNING_S: float = 9.0
const RAISE_S: float = 16.0
const UP_S: float = 46.0
const BARRIER_DELAY_S: float = 3.0
const MAX_ANGLE: float = 1.18
const PERIOD_HOURS: float = 4.0
## First opening of the day (then every PERIOD_HOURS).
const FIRST_HOUR: float = 2.0
const LEAF_M: float = CityFrame.BASCULE_SOUTH_Z - CityFrame.BASCULE_SEAM_Z
const SEAM_GAP_M: float = 0.06
const THICK_M: float = 0.5
const CHECK_S: float = 0.5
const MACHINE_PATH: String = "res://audio/sfx/bridge_machine.wav"
const BARRIER_BEFORE_M: float = 8.0
## Tip lights of the leaves can be seen from far away.
const TIP_LIGHT_COLOR: Color = Color(1.0, 0.12, 0.06)

var state: int = State.DOWN
## 0 = down, 1 = up.
var lift: float = 0.0
## True while a ship may pass.
var is_open: bool:
	get:
		return state == State.UP
## Keeps the leaves up (missions) until it is false again.
var hold_open: bool = false
## Off: only request_open() opens it.
var schedule_enabled: bool = true
## Everything that must not stand on the leaves when they go up (GameWorld sets the player's node).
var player: Node3D = null
var traffic: TrafficManager = null

var _timer: float = 0.0
var _check: float = 0.0
var _leaves: Array[AnimatableBody3D] = []
var _gates: Array[BarrierGate] = []
var _tips: Array[MeshInstance3D] = []
var _machine: AudioStreamPlayer3D
var _last_slot: int = -1
var _half: float = CityFrame.COAST_HALF
var _walk: float = 2.4


func _ready() -> void:
	name = "HarborBridge"
	position = Vector3(CityPlan.HARBOR_BRIDGE_X, 0.0, CityFrame.BASCULE_SEAM_Z)
	var road: CityRoadNet.Road = CityRoads.get_network().get_road(CityFrame.GATE_HARBOR_BRIDGE)
	var deck_y: float = CityPlan.BRIDGE_DECK_Y
	if road != null:
		_half = road.half
		_walk = road.sidewalk
	for side: float in [1.0, -1.0]:
		var leaf: AnimatableBody3D = _build_leaf(road)
		leaf.name = "LeafSouth" if side > 0.0 else "LeafNorth"
		leaf.position = Vector3(0.0, deck_y, LEAF_M * side)
		leaf.rotation.y = 0.0 if side > 0.0 else PI
		add_child(leaf)
		_leaves.append(leaf)
		# At each end a barrier for the cars that come (right-hand curb) and one for the other half of the road, which
		# only comes down when the leaves are empty, so nobody is locked in.
		var z: float = (LEAF_M + BARRIER_BEFORE_M) * side
		var g: BarrierGate = BarrierGate.new()
		g.arm_length = _half - 0.5
		g.position = Vector3((_half + 0.55) * side, deck_y + RoadMesher.CURB_H, z)
		g.rotation.y = PI if side > 0.0 else 0.0
		add_child(g)
		_gates.append(g)
		var g2: BarrierGate = BarrierGate.new()
		g2.arm_length = _half - 0.5
		g2.has_bell = false
		g2.mirrored = true
		g2.position = Vector3(-(_half + 0.55) * side, deck_y + RoadMesher.CURB_H, z)
		g2.rotation.y = PI if side > 0.0 else 0.0
		add_child(g2)
		_gates.append(g2)
	_machine = AudioStreamPlayer3D.new()
	_machine.name = "Machine"
	_machine.stream = load(MACHINE_PATH) as AudioStream
	_machine.bus = &"SFX"
	_machine.unit_size = 16.0
	_machine.max_distance = 260.0
	_machine.position = Vector3(0.0, deck_y - 2.0, 0.0)
	add_child(_machine)
	_last_slot = _slot(TimeWeather.hour)
	_apply()


## Asks for an opening now (a ship, a mission). False when the bridge is already busy.
func request_open() -> bool:
	if state != State.DOWN:
		return false
	_set_state(State.WARNING)
	return true


## Brings an open bridge down at once (after a mission).
func close_now() -> void:
	hold_open = false
	if state == State.UP or state == State.RAISING:
		_set_state(State.LOWERING)


## Puts the bridge up or down without moving it (missions, saved games, tests).
func force(up: bool) -> void:
	lift = 1.0 if up else 0.0
	_set_state(State.UP if up else State.DOWN)
	for g: BarrierGate in _gates:
		g.set_closed(up, true)
	_apply()


## Cars and people can cross.
func is_passable() -> bool:
	return state == State.DOWN


## Seconds of the game clock until the next opening by the timetable, in real time.
func seconds_to_next_opening() -> float:
	var h: float = PERIOD_HOURS - fposmod(TimeWeather.hour - FIRST_HOUR, PERIOD_HOURS)
	return h * Constants.REAL_SECONDS_PER_GAME_HOUR


static func _slot(hour: float) -> int:
	return floori(fposmod(hour - FIRST_HOUR, 24.0) / PERIOD_HOURS)


func _physics_process(delta: float) -> void:
	step(delta)


## Advances the bridge (tests call it directly).
func step(delta: float) -> void:
	if schedule_enabled and state == State.DOWN:
		var slot: int = _slot(TimeWeather.hour)
		if slot != _last_slot:
			_last_slot = slot
			# Not after a jump of the clock into the middle of a period.
			if fposmod(TimeWeather.hour - FIRST_HOUR, PERIOD_HOURS) < 0.25:
				request_open()
	_timer += delta
	match state:
		State.WARNING:
			if _timer > BARRIER_DELAY_S and not _gates[0].closed:
				for k: int in _gates.size():
					if k % 2 == 0:
						_gates[k].set_closed(true)
			if _timer > WARNING_S:
				_check -= delta
				if _check <= 0.0:
					_check = CHECK_S
					if is_clear():
						for g3: BarrierGate in _gates:
							g3.set_closed(true)
						_set_state(State.RAISING)
		State.RAISING:
			lift = minf(1.0, lift + delta / RAISE_S)
			_apply()
			if lift >= 1.0:
				_set_state(State.UP)
				opened.emit()
		State.UP:
			if _timer > UP_S and not hold_open:
				_set_state(State.LOWERING)
		State.LOWERING:
			lift = maxf(0.0, lift - delta / RAISE_S)
			_apply()
			if lift <= 0.0:
				_set_state(State.DOWN)
				for g2: BarrierGate in _gates:
					g2.set_closed(false)
				reopened_to_traffic.emit()


## Nobody is on (or right before) the leaves.
func is_clear() -> bool:
	if player != null and is_instance_valid(player) and _on_leaves(player.global_position, 1.5):
		return false
	if traffic != null and is_instance_valid(traffic):
		for car: TrafficManager.Car in traffic.cars:
			if _on_leaves(car.node.position, car.half_length):
				return false
	if is_inside_tree():
		for group: StringName in TrafficManager.OBSTACLE_GROUPS:
			for n: Node in get_tree().get_nodes_in_group(group):
				if n is Node3D and _on_leaves((n as Node3D).global_position, 2.5):
					return false
	return true


func _on_leaves(p: Vector3, margin: float) -> bool:
	return absf(p.z - CityFrame.BASCULE_SEAM_Z) < LEAF_M + margin and absf(p.x - CityPlan.HARBOR_BRIDGE_X) < _half + _walk + 1.0 and p.y > 2.0


func _set_state(value: int) -> void:
	if value == state:
		return
	state = value
	_timer = 0.0
	_check = 0.0
	CityRoads.set_gate_closed(CityFrame.GATE_HARBOR_BRIDGE, state != State.DOWN)
	if _machine != null and _machine.is_inside_tree():
		if state == State.RAISING or state == State.LOWERING:
			_machine.play()
		else:
			_machine.stop()
	state_changed.emit(state)


func _apply() -> void:
	var a: float = MAX_ANGLE * smoothstep(0.0, 1.0, lift)
	for k: int in _leaves.size():
		var yaw: float = 0.0 if k == 0 else PI
		_leaves[k].basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, a)
	for t: MeshInstance3D in _tips:
		t.visible = lift > 0.02


## One leaf: hinge at the origin, reaching along -Z, road surface at y = 0.
func _build_leaf(road: CityRoadNet.Road) -> AnimatableBody3D:
	var body: AnimatableBody3D = AnimatableBody3D.new()
	body.collision_layer = Constants.PHYSICS_LAYER_WORLD
	body.collision_mask = 0
	body.sync_to_physics = false
	var len: float = LEAF_M - SEAM_GAP_M
	var full: float = (_half + _walk) * 2.0
	var before: bool = WorldMeshBuilder.capture
	WorldMeshBuilder.capture = false
	var mb: WorldMeshBuilder = WorldMeshBuilder.new()
	var mid: Vector3 = Vector3(0.0, 0.0, -len * 0.5)
	# Steel grating for the cars, planks for the people.
	mb.add_box(&"metal_dark", Transform3D(Basis.IDENTITY, mid + Vector3(0.0, -THICK_M * 0.5, 0.0)), Vector3(_half * 2.0, THICK_M, len))
	var bars: int = roundi(len / 0.8)
	for k: int in bars:
		mb.add_box(&"metal_grey", Transform3D(Basis.IDENTITY, Vector3(0.0, 0.004, -len * (float(k) + 0.5) / float(bars))), Vector3(_half * 2.0, 0.012, 0.16))
	for side: float in [-1.0, 1.0]:
		var x: float = side * (_half + _walk * 0.5)
		mb.add_box(&"wood_dark", Transform3D(Basis.IDENTITY, Vector3(x, RoadMesher.CURB_H - 0.15, -len * 0.5)), Vector3(_walk, 0.3, len))
		# Main girder: deep at the hinge, slim at the tip.
		var gx: float = side * (_half + 0.2)
		var corners: Array[Vector3] = []
		for c: int in 8:
			var top: bool = (c & 2) != 0
			var tip: bool = (c & 4) == 0
			corners.append(Vector3(gx + (0.2 if (c & 1) != 0 else -0.2), -0.1 if top else (-0.85 if tip else -2.3), -len if tip else 0.0))
		mb.add_hexahedron(&"steel_green", corners)
		for m: int in 7:
			var z: float = -len * float(m) / 6.0
			mb.add_box(&"steel_green", Transform3D(Basis.IDENTITY, Vector3(side * (_half + _walk - 0.12), RoadMesher.CURB_H + 0.55, minf(z, -0.1) if m < 6 else z + 0.1)), Vector3(0.08, 1.1, 0.08))
		for y: float in [0.4, 0.75, 1.1]:
			mb.add_box(&"steel_green", Transform3D(Basis.IDENTITY, Vector3(side * (_half + _walk - 0.12), RoadMesher.CURB_H + y, -len * 0.5)), Vector3(0.06, 0.06, len))
		var tip_light: MeshInstance3D = MeshInstance3D.new()
		var s: SphereMesh = SphereMesh.new()
		s.radius = 0.16
		s.height = 0.32
		s.radial_segments = 8
		s.rings = 4
		tip_light.mesh = s
		tip_light.material_override = WorldMaterials.make_glow(TIP_LIGHT_COLOR, TIP_LIGHT_COLOR, 2.5, 4.5)
		tip_light.position = Vector3(side * (_half + _walk - 0.12), RoadMesher.CURB_H + 1.32, -len + 0.15)
		body.add_child(tip_light)
		_tips.append(tip_light)
	# Yellow centre lines and white edge lines.
	for lx: float in [-0.75, 0.75]:
		mb.add_box(&"hazard_yellow", Transform3D(Basis.IDENTITY, Vector3(lx, 0.013, -len * 0.5)), Vector3(0.12, 0.012, len))
	for ex: float in [-_half + 0.25, _half - 0.25]:
		mb.add_box(&"barrier_white", Transform3D(Basis.IDENTITY, Vector3(ex, 0.013, -len * 0.5)), Vector3(0.12, 0.012, len))
	# Cross beams underneath.
	for k2: int in 6:
		mb.add_box(&"steel_green", Transform3D(Basis.IDENTITY, Vector3(0.0, -THICK_M - 0.25, -len * (float(k2) + 0.5) / 6.0)), Vector3(_half * 2.0, 0.5, 0.3))
	mb.add_box(&"hazard_yellow", Transform3D(Basis.IDENTITY, Vector3(0.0, -THICK_M * 0.5, -len + 0.02)), Vector3(full, THICK_M, 0.06))
	WorldMeshBuilder.capture = before
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = KitMesh.merge(mb)
	body.add_child(mi)
	_shape(body, Vector3(_half * 2.0, THICK_M, len), mid + Vector3(0.0, -THICK_M * 0.5, 0.0))
	for side2: float in [-1.0, 1.0]:
		_shape(body, Vector3(_walk, 0.3, len), Vector3(side2 * (_half + _walk * 0.5), RoadMesher.CURB_H - 0.15, -len * 0.5))
		_shape(body, Vector3(0.14, 1.2, len), Vector3(side2 * (_half + _walk - 0.12), RoadMesher.CURB_H + 0.6, -len * 0.5))
	return body


static func _shape(body: AnimatableBody3D, size: Vector3, at: Vector3) -> void:
	var cs: CollisionShape3D = CollisionShape3D.new()
	var b: BoxShape3D = BoxShape3D.new()
	b.size = size
	cs.shape = b
	cs.position = at
	body.add_child(cs)
