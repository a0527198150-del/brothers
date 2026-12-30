class_name LandmarkElevator
extends Node3D
## A lift. Origin = middle of the cab floor on the lowest level, doors toward +Z. Outside every level has a call
## button; inside, E on the panel sends the cab one floor up or down (more presses before the doors shut = more
## floors). The ride is felt, not simulated: the doors close, lamps and floor numbers run for as long as the way
## takes, and then the cab with everybody in it stands on the other floor. So it works for 3 floors and for 40.

signal arrived(level: int)
signal departed(level: int)

enum Phase { OPEN, CLOSING, RIDING, OPENING, SHUT }

const GROUP: StringName = &"landmark_elevators"
const CAB: Vector3 = Vector3(1.7, 2.3, 1.6)
const DOOR_W: float = 1.1
const DOOR_H: float = 2.1
const DOOR_S: float = 0.8
const WAIT_S: float = 1.3
const RIDE_BASE_S: float = 1.6
const RIDE_PER_LEVEL_S: float = 0.7
const PROMPT_UP: String = "LM_LIFT_UP"
const PROMPT_DOWN: String = "LM_LIFT_DOWN"
const PROMPT_CALL: String = "LM_LIFT_CALL"

## Local floor heights of the levels, lowest first (level 0 = y 0).
var levels: Array[float] = [0.0]
## Name shown for level 0 (levels above count from it): 0 = ground, -1 = one cellar below.
var first_number: int = 0
## Highest level people may go to (a locked war room above it...); -1 = all.
var top_allowed: int = -1
var enabled: bool = true
var level: int = 0
var target_level: int = 0
var phase: Phase = Phase.SHUT
## Meshes the landmark has to dress.
var meshes: Array[MeshInstance3D] = []

var _cab: AnimatableBody3D
var _panels: Array[AnimatableBody3D] = []
var _landing_panels: Array[Array] = []
var _left_s: float = 0.0
var _ratio: float = 0.0
var _up: Interactable
var _down: Interactable
var _calls: Array[Interactable] = []
var _display: Label3D
var _displays: Array[Label3D] = []


func build(zone: int) -> void:
	_cab = AnimatableBody3D.new()
	_cab.name = "Cab"
	_cab.sync_to_physics = false
	_cab.collision_layer = Constants.PHYSICS_LAYER_WORLD
	_cab.collision_mask = 0
	add_child(_cab)
	var im: InteriorMesh = InteriorMesh.new()
	im.zone = zone
	var hw: float = CAB.x * 0.5
	var hd: float = CAB.z * 0.5
	var wall: Color = Color(0.5, 0.52, 0.53)
	for b: Array in [
			[Vector3(0.0, -0.06, 0.0), Vector3(CAB.x, 0.12, CAB.z), &"in_solid", Color(0.2, 0.2, 0.21)],
			[Vector3(0.0, CAB.y + 0.05, 0.0), Vector3(CAB.x, 0.1, CAB.z), &"in_metal", wall],
			[Vector3(-hw - 0.04, CAB.y * 0.5, 0.0), Vector3(0.08, CAB.y, CAB.z), &"in_metal", wall],
			[Vector3(hw + 0.04, CAB.y * 0.5, 0.0), Vector3(0.08, CAB.y, CAB.z), &"in_metal", wall],
			[Vector3(0.0, CAB.y * 0.5, -hd - 0.04), Vector3(CAB.x + 0.16, CAB.y, 0.08), &"in_metal", wall],
			[Vector3(-(hw + DOOR_W * 0.5) * 0.5, CAB.y * 0.5, hd - 0.03), Vector3(hw - DOOR_W * 0.5, CAB.y, 0.06), &"in_metal", wall],
			[Vector3((hw + DOOR_W * 0.5) * 0.5, CAB.y * 0.5, hd - 0.03), Vector3(hw - DOOR_W * 0.5, CAB.y, 0.06), &"in_metal", wall],
			[Vector3(0.0, (CAB.y + DOOR_H) * 0.5, hd - 0.03), Vector3(DOOR_W, CAB.y - DOOR_H, 0.06), &"in_metal", wall]]:
		im.add_box(b[2] as StringName, Transform3D(Basis.IDENTITY, b[0] as Vector3), b[1] as Vector3, b[3] as Color, false)
		_shape(_cab, b[0] as Vector3, b[1] as Vector3)
	im.add_box(&"in_glow", Transform3D(Basis.IDENTITY, Vector3(0.0, CAB.y - 0.01, 0.0)), Vector3(1.0, 0.03, 0.8), Color(0.75, 0.72, 0.62), false)
	im.add_box(&"in_gloss", Transform3D(Basis.IDENTITY, Vector3(0.0, 1.45, -hd + 0.012)), Vector3(CAB.x - 0.2, 1.1, 0.01), Color(0.42, 0.46, 0.48), false)
	for r: Array in [[Vector3(0.0, 0.95, -hd + 0.06), Vector3(CAB.x - 0.2, 0.05, 0.04)], [Vector3(-hw + 0.05, 0.95, 0.0), Vector3(0.04, 0.05, CAB.z - 0.4)]]:
		im.add_box(&"in_metal", Transform3D(Basis.IDENTITY, r[0] as Vector3), r[1] as Vector3, Color(0.72, 0.62, 0.36), false)
	# Panel with buttons.
	im.add_box(&"in_metal", Transform3D(Basis.IDENTITY, Vector3(hw - 0.012, 1.25, 0.35)), Vector3(0.02, 0.5, 0.24), Color(0.7, 0.71, 0.72), false)
	for k: int in 8:
		im.add_box(&"in_glow", Transform3D(Basis.IDENTITY, Vector3(hw - 0.026, 1.1 + 0.09 * float(k / 2), 0.31 + 0.08 * float(k % 2))), Vector3(0.01, 0.04, 0.04), Color(0.5, 0.42, 0.22), false)
	_mesh(_cab, im)
	_up = _button(_cab, "Up", Vector3(hw - 0.25, 1.3, 0.1), PROMPT_UP, 0.75)
	_down = _button(_cab, "Down", Vector3(-hw + 0.25, 1.3, 0.1), PROMPT_DOWN, 0.75)
	_up.interaction_completed.connect(func(_a: Node) -> void: press(1))
	_down.interaction_completed.connect(func(_a: Node) -> void: press(-1))
	for side: int in 2:
		_panels.append(_panel(_cab, zone, side, hd - 0.0))
	for l: int in levels.size():
		var pair: Array = []
		for side2: int in 2:
			var p: AnimatableBody3D = _panel(self, zone, side2, hd + 0.2)
			p.position.y = levels[l]
			pair.append(p)
		_landing_panels.append(pair)
		var call: Interactable = _button(self, "Call%d" % l, Vector3(DOOR_W * 0.5 + 0.35, levels[l] + 1.1, hd + 0.42), PROMPT_CALL, 1.2)
		var at: int = l
		call.interaction_completed.connect(func(_a: Node) -> void: call_to(at))
		_calls.append(call)
		var bm: InteriorMesh = InteriorMesh.new()
		bm.zone = zone
		bm.add_box(&"in_metal", Transform3D(Basis.IDENTITY, Vector3(DOOR_W * 0.5 + 0.35, levels[l] + 1.1, hd + 0.375)), Vector3(0.12, 0.2, 0.02), Color(0.7, 0.62, 0.38), false)
		bm.add_box(&"in_glow", Transform3D(Basis.IDENTITY, Vector3(DOOR_W * 0.5 + 0.35, levels[l] + 1.1, hd + 0.388)), Vector3(0.05, 0.05, 0.01), Color(0.7, 0.5, 0.2), false)
		_mesh(self, bm)
	_apply()


func _shape(body: AnimatableBody3D, center: Vector3, size: Vector3) -> void:
	var s: BoxShape3D = BoxShape3D.new()
	s.size = size
	var owner_id: int = body.create_shape_owner(body)
	body.shape_owner_set_transform(owner_id, Transform3D(Basis.IDENTITY, center))
	body.shape_owner_add_shape(owner_id, s)


func _mesh(parent: Node3D, im: InteriorMesh) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = im.build_bare()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 30.0
	parent.add_child(mi)
	meshes.append(mi)


func _panel(parent: Node3D, zone: int, side: int, z: float) -> AnimatableBody3D:
	var p: AnimatableBody3D = AnimatableBody3D.new()
	p.sync_to_physics = false
	p.collision_layer = Constants.PHYSICS_LAYER_WORLD
	p.collision_mask = 0
	p.position.z = z
	var im: InteriorMesh = InteriorMesh.new()
	im.zone = zone
	im.add_box(&"in_metal", Transform3D(Basis.IDENTITY, Vector3(0.0, DOOR_H * 0.5, 0.0)), Vector3(DOOR_W * 0.5, DOOR_H, 0.04), Color(0.6, 0.62, 0.64), false)
	im.add_box(&"in_metal", Transform3D(Basis.IDENTITY, Vector3((-1.0 if side == 1 else 1.0) * DOOR_W * 0.24, DOOR_H * 0.5, 0.0)), Vector3(0.012, DOOR_H, 0.046), Color(0.2, 0.2, 0.2), false)
	_mesh(p, im)
	_shape(p, Vector3(0.0, DOOR_H * 0.5, 0.0), Vector3(DOOR_W * 0.5, DOOR_H, 0.06))
	p.set_meta(&"side", side)
	parent.add_child(p)
	return p


func _button(parent: Node3D, node_name: String, at: Vector3, key: String, range_m: float) -> Interactable:
	var item: Interactable = Interactable.new()
	item.name = node_name
	item.prompt_key = key
	item.range_m = range_m
	item.height_reach_m = 1.3
	item.position = at
	item.target = self
	parent.add_child(item)
	return item


func _ready() -> void:
	add_to_group(GROUP)
	_display = _number_label(_cab, Vector3(0.0, 2.18, CAB.z * 0.5 - 0.07), PI)
	for l: int in levels.size():
		_displays.append(_number_label(self, Vector3(0.0, levels[l] + DOOR_H + 0.2, CAB.z * 0.5 + 0.38), 0.0))
	_refresh()
	set_physics_process(false)


func _number_label(parent: Node3D, at: Vector3, yaw: float) -> Label3D:
	var t: Label3D = Label3D.new()
	t.font = KitServices.get_font()
	t.font_size = 48
	t.pixel_size = 0.0028
	t.modulate = Color(1.0, 0.55, 0.2)
	t.outline_size = 0
	t.position = at
	t.rotation.y = yaw
	t.double_sided = false
	t.visibility_range_end = 18.0
	parent.add_child(t)
	return t


## Floor point in front of the doors on [param at_level] (world).
func get_landing(at_level: int) -> Vector3:
	return global_transform * Vector3(0.0, levels[at_level], CAB.z * 0.5 + 0.9)


func get_top_level() -> int:
	return levels.size() - 1 if top_allowed < 0 else mini(top_allowed, levels.size() - 1)


## Buttons inside the cab.
func press(direction: int) -> void:
	if not enabled or phase == Phase.RIDING:
		return
	var wanted: int = clampi(target_level + direction, 0, get_top_level())
	if wanted == target_level:
		return
	target_level = wanted
	_refresh()
	if phase == Phase.OPEN:
		_left_s = WAIT_S
	set_physics_process(true)


## Button on a landing.
func call_to(at_level: int) -> void:
	if not enabled or phase == Phase.RIDING:
		return
	target_level = clampi(at_level, 0, levels.size() - 1)
	if target_level == level:
		if phase == Phase.SHUT or phase == Phase.CLOSING:
			phase = Phase.OPENING
		_left_s = WAIT_S * 4.0
	else:
		_left_s = 0.0
	_refresh()
	set_physics_process(true)


## At once (restoring a state, tests). Riders are not moved.
func set_level_immediate(at_level: int) -> void:
	level = clampi(at_level, 0, levels.size() - 1)
	target_level = level
	_cab.position.y = levels[level]
	_refresh()
	_apply()


func _physics_process(delta: float) -> void:
	match phase:
		Phase.OPEN:
			_left_s -= delta
			if _left_s <= 0.0:
				if target_level != level or _riders().is_empty():
					phase = Phase.CLOSING
				else:
					set_physics_process(false)
		Phase.CLOSING:
			_ratio = move_toward(_ratio, 0.0, delta / DOOR_S)
			_apply()
			if _ratio <= 0.0:
				if target_level == level:
					phase = Phase.SHUT
					set_physics_process(false)
				else:
					phase = Phase.RIDING
					_left_s = RIDE_BASE_S + RIDE_PER_LEVEL_S * float(absi(target_level - level))
					departed.emit(level)
		Phase.RIDING:
			_left_s -= delta
			var span: float = RIDE_BASE_S + RIDE_PER_LEVEL_S * float(absi(target_level - level))
			var shown: int = roundi(lerpf(float(target_level), float(level), clampf(_left_s / span, 0.0, 1.0)))
			_display.text = str(shown + first_number)
			if _left_s <= 0.0:
				_arrive()
		Phase.OPENING:
			_ratio = move_toward(_ratio, 1.0, delta / DOOR_S)
			_apply()
			if _ratio >= 1.0:
				phase = Phase.OPEN
				_left_s = maxf(_left_s, WAIT_S * 3.0)
		Phase.SHUT:
			phase = Phase.CLOSING if target_level != level else Phase.SHUT
			if phase == Phase.SHUT:
				set_physics_process(false)


func _arrive() -> void:
	var dy: float = levels[target_level] - levels[level]
	var riders: Array[Node3D] = _riders()
	_cab.position.y = levels[target_level]
	for r: Node3D in riders:
		r.global_position += global_basis.y * dy
	level = target_level
	phase = Phase.OPENING
	_refresh()
	KitServices.play_at(self, "res://audio/sfx/lift_ding.wav", _cab.global_position + Vector3.UP * 2.0, 22.0, -4.0)
	arrived.emit(level)


## People who stand in the cab.
func _riders() -> Array[Node3D]:
	var out: Array[Node3D] = []
	if not is_inside_tree():
		return out
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = CAB * Vector3(0.95, 0.8, 0.95)
	query.shape = shape
	query.transform = _cab.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, CAB.y * 0.5, 0.0))
	query.collision_mask = Constants.PHYSICS_LAYER_CHARACTERS
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(query, 16):
		var who: Node3D = hit.get("collider") as Node3D
		if who != null and not out.has(who):
			out.append(who)
	return out


func _refresh() -> void:
	if _display != null:
		_display.text = str(target_level + first_number)
		for t: Label3D in _displays:
			t.text = str(level + first_number)
	if _up != null:
		_up.enabled = enabled and target_level < get_top_level()
		_down.enabled = enabled and target_level > 0


func _apply() -> void:
	for p: AnimatableBody3D in _panels:
		_slide(p, _ratio)
	for l: int in _landing_panels.size():
		for p2: AnimatableBody3D in _landing_panels[l]:
			_slide(p2, _ratio if l == level else 0.0)


func _slide(p: AnimatableBody3D, ratio: float) -> void:
	var sgn: float = -1.0 if int(p.get_meta(&"side")) == 0 else 1.0
	p.position.x = sgn * DOOR_W * (0.25 + 0.46 * ratio)
