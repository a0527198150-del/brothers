class_name MarkTool
extends Node3D
## The T key in the world (partD "marking points"): a mark under the crosshair, on foot and in the car, up to three (A,
## B, C) as blue diamonds with a letter that are seen from afar. Ground = a place, a house = the whole building, a man or
## a car = he is followed while he moves and until he is arrested or gone. Holding T erases them all. While he aims at a
## man in uniform the radio wheel opens on that unit.
## Another node in the group "mark_tool" (a mission area's own tool) switches this one off.

const GROUP: StringName = &"mark_tool"
const ACTION: StringName = &"mark"
const RANGE_M: float = 180.0
const HOLD_ERASE_S: float = 0.6
const GROUND_NORMAL_Y: float = 0.7
const BLUE: Color = Color(0.16, 0.5, 1.0)
const LETTERS: Array[String] = ["A", "B", "C"]
const MASK: int = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES | Constants.PHYSICS_LAYER_CHARACTERS
const DIAMOND_LIFT_M: float = 2.6
const AIM_CHECK_S: float = 0.25

var world: Node = null
var traffic: TrafficManager = null
var enabled: bool = true
var _diamonds: Array[Node3D] = []
var _nodes: Array[WeakRef] = []
var _held_s: float = -1.0
var _aim_s: float = 0.0


func setup(game_world: Node, traffic_manager: TrafficManager) -> void:
	world = game_world
	traffic = traffic_manager


func _ready() -> void:
	if get_tree().get_first_node_in_group(GROUP) != null:
		enabled = false
	add_to_group(GROUP)
	top_level = true
	for i: int in LETTERS.size():
		_diamonds.append(_make_diamond(LETTERS[i]))
		_nodes.append(null)
	RadioSystem.mark_cleared.connect(_on_mark_cleared)


func _process(delta: float) -> void:
	if not enabled:
		return
	_read_key(delta)
	_follow_targets()
	_aim_s -= delta
	if _aim_s <= 0.0:
		_aim_s = AIM_CHECK_S
		_read_aimed_unit()


## The mission stage has eyes and hands of its own on foot (PlayerTools: marks through binoculars too); then this tool
## only draws the diamonds there, and reads T in the car.
func _has_other_tool() -> bool:
	if world == null or world.get(&"driving") == true:
		return false
	var stage: Node = get_tree().get_first_node_in_group(&"mission_stage")
	var tools: Object = stage.get(&"tools") as Object if stage != null else null
	return tools != null and tools.has_method(&"mark")


func _read_key(delta: float) -> void:
	if not InputMap.has_action(ACTION) or _is_blocked() or _has_other_tool():
		_held_s = -1.0
		return
	if Input.is_action_just_pressed(ACTION):
		_held_s = 0.0
	elif Input.is_action_pressed(ACTION) and _held_s >= 0.0:
		_held_s += delta / maxf(Engine.time_scale, 0.01)
		if _held_s >= HOLD_ERASE_S:
			_held_s = -1.0
			RadioSystem.clear_all_marks()
	elif Input.is_action_just_released(ACTION) and _held_s >= 0.0:
		_held_s = -1.0
		mark_at_crosshair()


func _is_blocked() -> bool:
	if world == null:
		return false
	return world.get(&"gameplay_input_enabled") == false or get_tree().paused


## Marks what the crosshair (screen centre) points at. Returns the mark's index, -1 when it hit nothing.
func mark_at_crosshair() -> int:
	var hit: Dictionary = _cast()
	if hit.is_empty():
		return -1
	return mark_hit(hit)


## Marks a ray hit ({position, normal, collider}).
func mark_hit(hit: Dictionary) -> int:
	var at: Vector3 = hit["position"] as Vector3
	var what: Dictionary = MarkTargets.describe(hit.get("collider") as Object, traffic)
	if what.is_empty():
		var flat: bool = (hit.get("normal", Vector3.UP) as Vector3).y >= GROUND_NORMAL_Y and at.y < 1.5
		var kind: StringName = MarkTargets.KIND_GROUND if flat else MarkTargets.KIND_BUILDING
		if kind == MarkTargets.KIND_BUILDING:
			at.y = 0.0
		return _place(at, &"", kind, null)
	return _place((what["node"] as Node3D).global_position, what["id"] as StringName, what["kind"] as StringName, what["node"] as Node3D)


func _place(at: Vector3, id: StringName, kind: StringName, node: Node3D) -> int:
	var index: int = RadioSystem.place_mark(at, id, kind)
	if index >= 0 and index < _diamonds.size():
		_nodes[index] = weakref(node) if node != null else null
		_diamonds[index].visible = true
		_diamonds[index].global_position = at + Vector3.UP * DIAMOND_LIFT_M
		MapMarkers.add_marker(StringName("mark_%d" % index), MapMarkers.KIND_MARK, at, LETTERS[index])
	return index


func _cast() -> Dictionary:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return {}
	var from: Vector3 = camera.global_position
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from - camera.global_basis.z * RANGE_M, MASK)
	var exclude: Array[RID] = []
	if world != null:
		for body: Variant in [world.get(&"player"), world.get(&"car") if world.get(&"driving") == true else null]:
			if body is CollisionObject3D:
				exclude.append((body as CollisionObject3D).get_rid())
	query.exclude = exclude
	return camera.get_world_3d().direct_space_state.intersect_ray(query)


## Marks on men and cars move with them; an arrested or vanished man loses his mark.
func _follow_targets() -> void:
	for i: int in _diamonds.size():
		var mark: Dictionary = RadioSystem.get_mark(i)
		if mark.is_empty():
			if _diamonds[i].visible:
				_on_mark_cleared(i)
			continue
		var at: Vector3 = mark["position"] as Vector3
		if not _diamonds[i].visible:
			# Placed from somewhere else (the monitor wall, the map).
			_diamonds[i].visible = true
			var found: Node3D = MarkTargets.find_node(get_tree(), mark.get("target_id", &"") as StringName, traffic)
			_nodes[i] = weakref(found) if found != null else null
		if _nodes[i] != null:
			var node: Node3D = _nodes[i].get_ref() as Node3D
			if node == null or not is_instance_valid(node) or (node is Suspect and (node as Suspect).mode in [Suspect.Mode.ESCAPED, Suspect.Mode.IN_VEHICLE]):
				RadioSystem.clear_mark(i)
				continue
			at = node.global_position
			if at.distance_to(mark["position"] as Vector3) > 0.5:
				RadioSystem.update_mark_position(i, at)
				MapMarkers.move_marker(StringName("mark_%d" % i), at)
		var bob: float = sin(Time.get_ticks_msec() * 0.003 + float(i)) * 0.08
		_diamonds[i].global_position = at + Vector3.UP * (DIAMOND_LIFT_M + bob)


func _on_mark_cleared(index: int) -> void:
	if index < 0 or index >= _diamonds.size():
		return
	_diamonds[index].visible = false
	_nodes[index] = null
	MapMarkers.remove_marker(StringName("mark_%d" % index))


func _read_aimed_unit() -> void:
	RadioSystem.aimed_unit = &""
	var hit: Dictionary = _cast()
	var node: Node = hit.get("collider") as Node if not hit.is_empty() else null
	while node != null:
		if node is UnitOfficer and (node as UnitOfficer).unit != null:
			RadioSystem.aimed_unit = (node as UnitOfficer).unit.id
			return
		if node is Partner:
			RadioSystem.aimed_unit = (node as Partner).partner_id
			return
		if node is UnitVehicle:
			RadioSystem.aimed_unit = (node as UnitVehicle).unit_id
			return
		node = node.get_parent()


func _make_diamond(letter: String) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Mark%s" % letter
	root.visible = false
	add_child(root)
	var mesh: ArrayMesh = ArrayMesh.new()
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half: float = 0.62
	for inner: bool in [false, true]:
		var r: float = half * (0.8 if inner else 1.0)
		st.set_color(Color(BLUE.r * 0.45, BLUE.g * 0.45, BLUE.b * 0.5, 0.82) if inner else BLUE.lightened(0.25))
		var z: float = 0.004 if inner else 0.0
		for tri: Array in [[Vector3(0, r, z), Vector3(r, 0, z), Vector3(0, -r, z)], [Vector3(0, r, z), Vector3(0, -r, z), Vector3(-r, 0, z)]]:
			for v: Vector3 in tri:
				st.add_vertex(v)
	st.commit(mesh)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.fixed_size = true
	mat.no_depth_test = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.render_priority = 10
	var part: MeshInstance3D = MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = mat
	part.scale = Vector3.ONE * 0.055
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(part)
	var label: Label3D = Label3D.new()
	label.text = letter
	label.font = UIManager.get_font(&"ui_black")
	label.font_size = 40
	label.pixel_size = 0.0011
	label.fixed_size = true
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.outline_size = 0
	label.render_priority = 11
	root.add_child(label)
	return root
