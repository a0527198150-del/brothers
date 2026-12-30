class_name LandmarkRuntime
extends Node
## Small per-landmark clockwork, a few checks per second: which storeys are drawn (only the one the camera is on
## and, near the stairs, its neighbours), where the pooled lamp lights stand, and doors that open for people.
## Sleeps when the camera is far. InteriorKit.finish() adds one.

const TICK_S: float = 0.2
const DOOR_REACH_M: float = 45.0
const PROMPT_REACH_M: float = 5.0
## Near stairs the storeys they lead to are drawn too.
const STAIRS_NEAR_M: float = 7.5
## Beyond this distance from the building nothing inside is updated.
const SLEEP_M: float = 60.0

var landmark: Node3D
var lights: LandmarkLights
var doors: Array[LandmarkDoor] = []
## Storey index -> {y0, y1, nodes: Array[Node3D], closed}: hidden while the camera is inside on another storey, and
## from outside when it has no real window or door outward (closed).
var storeys: Dictionary[int, Dictionary] = {}
## Local bounds of the building (camera inside = storey culling on).
var bounds: AABB = AABB()
## Off = every storey stays drawn (cut-away pictures).
var storey_culling: bool = true
var _labels: Array[Dictionary] = []
var _left_s: float = 0.0
var _awake: bool = false


func _ready() -> void:
	_left_s = fposmod(landmark.global_position.x * 0.013, TICK_S)
	lights.apply()


func _process(delta: float) -> void:
	_left_s -= delta
	if _awake:
		lights.fade(delta)
	if _left_s > 0.0:
		return
	_left_s = TICK_S
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	tick(landmark.to_local(camera.global_position), TICK_S)


## One check for a camera at [param eye] (local).
func tick(eye: Vector3, delta: float) -> void:
	var gap: Vector3 = (eye - eye.clamp(bounds.position, bounds.end)).abs()
	var distance: float = gap.length()
	_awake = distance < SLEEP_M
	lights.apply()
	if not _awake:
		lights.assign(eye, false)
		lights.fade(10.0)
		return
	lights.assign(eye, distance < 10.0)
	_cull_storeys(eye, distance < 0.5)
	_light_labels()
	_tick_doors(eye, delta)


## A wall text that is only as bright as its room.
func add_label(label: Label3D, zone: int, color: Color) -> void:
	_labels.append({"label": label, "zone": zone, "color": color, "last": -1.0})


func _light_labels() -> void:
	for l: Dictionary in _labels:
		var z: int = l["zone"]
		var night: float = KitServices.night_factor()
		var k: float = clampf(float(lights.zones[z]["level"]) * lights.get_lamp_factor(z) + float(lights.zones[z]["day"]) * (1.0 - night), 0.06, 1.0)
		if absf(k - float(l["last"])) > 0.02:
			l["last"] = k
			var c: Color = l["color"]
			(l["label"] as Label3D).modulate = Color(c.r * k, c.g * k, c.b * k, c.a)


func _cull_storeys(eye: Vector3, inside: bool) -> void:
	if not storey_culling:
		return
	for index: int in storeys.keys():
		var s: Dictionary = storeys[index]
		var y0: float = s["y0"]
		var y1: float = s["y1"]
		var on_it: bool = eye.y > y0 - 0.6 and eye.y < y1 + 0.6
		# Outside at street level: the cellar and rooms high above are not seen into.
		var show_it: bool = on_it if inside else (y1 > 0.0 and y0 < eye.y + 14.0 and not bool(s.get("closed", false)))
		var near_stairs: bool = false
		if inside and not on_it and y0 - eye.y < 4.8 and eye.y - y0 < 7.6:
			# The next storey up or down, while he is near stairs that lead to its floor.
			for p: Vector3 in s.get("stairs", PackedVector3Array()) as PackedVector3Array:
				if absf(p.y - y0) < 0.7 and Vector2(p.x - eye.x, p.z - eye.z).length() < STAIRS_NEAR_M:
					near_stairs = true
		for node: Node3D in s["nodes"] as Array:
			node.visible = show_it or near_stairs


func _tick_doors(eye: Vector3, delta: float) -> void:
	if doors.is_empty() or not landmark.is_inside_tree():
		return
	var space: PhysicsDirectSpaceState3D = landmark.get_world_3d().direct_space_state
	for door: LandmarkDoor in doors:
		if not is_instance_valid(door):
			continue
		var d: float = door.position.distance_to(eye)
		if d < DOOR_REACH_M:
			door.tick_people(space, delta)
		if d < PROMPT_REACH_M:
			door.refresh_prompt()


## Shows everything (top-down pictures, tests).
func show_all_storeys() -> void:
	for index: int in storeys.keys():
		for node: Node3D in storeys[index]["nodes"] as Array:
			node.visible = true
