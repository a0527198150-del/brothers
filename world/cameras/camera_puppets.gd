class_name CameraPuppets
extends Node3D
## The cars and people of a camera picture that is not the living street: a far camera or a recording. Moves its men
## and cars to the places the recorder says; keeps and reuses them, so scrubbing a day costs little.

const LOOKS: int = 8
const FREE_KEPT: int = 10
const NEW_PER_UPDATE: int = 3
const WHEEL_KINDS: Array[StringName] = [&"sedan_car_paint_white", &"sedan_car_paint_beige", &"sedan_car_paint_green", &"sedan_car_paint_navy", &"sedan_car_paint_grey"]
const PATROL_LOOK: StringName = &"patrol"

const LOOKS_KEPT: int = 80
## Looks of real people of the street, by the number the recorder keeps: a man looks on the recording as he did there.
static var _looks: Dictionary[int, HumanLook] = {}

var layer: int = Constants.RENDER_LAYER_CAMERA_BUBBLE
## who -> node.
var shown: Dictionary[StringName, Node3D] = {}
## Who is circled on the picture (followed).
var _keys: Dictionary[StringName, String] = {}
var _free: Dictionary[String, Array] = {}


## Shows exactly [param entities] (CameraRecorder.get_entities()); [param run] = false freezes the men in their step.
func show_entities(entities: Array[Dictionary], run: bool = true) -> void:
	var wanted: Dictionary[StringName, bool] = {}
	var made: int = 0
	for entity: Dictionary in entities:
		var who: StringName = entity["who"]
		wanted[who] = true
		if not shown.has(who):
			if made >= NEW_PER_UPDATE and not is_zero_approx(float(entity["speed"])):
				continue
			made += 1
			_take(who, entity)
		var node: Node3D = shown[who]
		node.position = entity["pos"]
		node.rotation.y = entity["yaw"]
		var man: HumanModel = node as HumanModel
		if man != null:
			man.move_speed = entity["speed"]
			man.set_process(run)
	for who: StringName in shown.keys():
		if not wanted.has(who):
			_give_back(who)


func _take(who: StringName, entity: Dictionary) -> void:
	var is_car: bool = entity["kind"] == CameraRecorder.KIND_CAR
	var key: String = String(get_car_kind(str(entity["plate"]), who)) if is_car else _man_key(entity)
	var node: Node3D = null
	if _free.has(key) and not _free[key].is_empty():
		node = _free[key].pop_back()
		node.visible = true
	else:
		node = _make_car(StringName(key)) if is_car else _make_man(int(entity["look"]), key)
		add_child(node)
	shown[who] = node
	_keys[who] = key


## A man of a scene or of the real street keeps his face; the passers-by of an old hour share a few.
static func _man_key(entity: Dictionary) -> String:
	if entity["scene"] == &"" and String(entity["who"]).contains("|"):
		return "man_%d" % (int(entity["look"]) % LOOKS)
	return "look_%d" % int(entity["look"])


static func get_car_kind(plate: String, who: StringName) -> StringName:
	if String(who).begins_with("unit") or String(who).begins_with("police"):
		return PATROL_LOOK
	return WHEEL_KINDS[floori(absi(hash(plate)) / 97.0) % WHEEL_KINDS.size()]


## The number of a real look for the recorder.
static func remember_look(look: HumanLook) -> int:
	var number: int = absi(hash(look.get_signature()))
	if not _looks.has(number):
		if _looks.size() >= LOOKS_KEPT:
			_looks.erase(_looks.keys()[0])
		_looks[number] = look
	return number


func _make_car(kind: StringName) -> Node3D:
	var car: MeshInstance3D = MeshInstance3D.new()
	car.mesh = CarKit.get_mesh(kind)
	car.layers = layer
	car.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return car


func _make_man(look: int, key: String) -> Node3D:
	var man: HumanModel = HumanModel.new()
	man.look = _looks[look] if _looks.has(look) else BookingLooks.get_look_for_seed(look if key.begins_with("look_") else look % LOOKS + 1)
	man.anim_interval_s = 0.05
	man.build(man.look)
	for node: Node in man.find_children("*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).layers = layer
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return man


func _give_back(who: StringName) -> void:
	var key: String = _keys[who]
	var node: Node3D = shown[who]
	shown.erase(who)
	_keys.erase(who)
	if not _free.has(key):
		_free[key] = []
	var free_count: int = 0
	for list: Array in _free.values():
		free_count += list.size()
	if free_count >= FREE_KEPT:
		node.queue_free()
		return
	node.visible = false
	_free[key].append(node)


func clear() -> void:
	for who: StringName in shown.keys():
		shown[who].queue_free()
	shown.clear()
	_keys.clear()
	for list: Array in _free.values():
		for node: Node3D in list:
			node.queue_free()
	_free.clear()
