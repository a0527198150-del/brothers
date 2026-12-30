class_name StageCar
extends CharacterBody3D
## A car of a mission: the traffic car's body with a box to bump into, driven by GetawayDriver (a fleeing suspect) or by
## StageVehicles along a route. Front = +Z, origin on the ground. The vehicles area may replace the visuals: make_body()
## is the only place that builds them.

const BOX_SIZE: Vector3 = Vector3(1.75, 1.35, 4.4)
const WOBBLE_PER_M: float = 3.2
const GROUND_PROBE_M: float = 3.0
const MODELS: Dictionary = {
	&"sedan": TrafficCar.Variant.SEDAN, &"taxi": TrafficCar.Variant.TAXI, &"hatchback": TrafficCar.Variant.HATCHBACK,
	&"van": TrafficCar.Variant.VAN, &"pickup": TrafficCar.Variant.PICKUP,
}

var car_id: StringName = &""
var model_id: StringName = &"sedan"
var color: Color = Color(0.2, 0.22, 0.25)
var body: TrafficCar = null
## Metres it can still drive before it breaks down (INF = never).
var range_m: float = INF
## A loose wheel: the body rocks by so many degrees while it drives.
var wobble_deg: float = 0.0

var _last_pos: Vector3 = Vector3.ZERO
var _speed: float = 0.0
var _wobble_m: float = 0.0


func setup(new_id: StringName, new_model: StringName, new_color: Color) -> void:
	car_id = new_id
	set_meta(&"target_id", new_id)
	model_id = new_model
	color = new_color
	name = String(new_id)


func _ready() -> void:
	collision_layer = Constants.PHYSICS_LAYER_VEHICLES
	collision_mask = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES
	add_to_group(&"markable")
	add_to_group(Suspect.SUSPECT_VEHICLES_GROUP)
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = BOX_SIZE
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = BOX_SIZE.y * 0.5 + 0.25
	add_child(collision)
	make_body()
	_last_pos = global_position


## The visuals.
func make_body() -> void:
	body = TrafficCar.new()
	body.name = "Body"
	body.variant = MODELS.get(model_id, TrafficCar.Variant.SEDAN)
	body.body_type = body.variant if body.variant != TrafficCar.Variant.TAXI else TrafficCar.BODY_AUTO
	body.paint_color = color
	add_child(body)


func _physics_process(delta: float) -> void:
	var moved: float = Vector2(global_position.x - _last_pos.x, global_position.z - _last_pos.z).length()
	_speed = moved / maxf(delta, 0.0001)
	range_m -= moved
	_last_pos = global_position
	if _speed > 0.05:
		_stick_to_ground()
	if wobble_deg > 0.0:
		# A loose wheel: the body rocks with the turning wheel.
		_wobble_m += moved
		body.rotation.z = deg_to_rad(wobble_deg) * sin(_wobble_m * WOBBLE_PER_M) * clampf(_speed / 4.0, 0.0, 1.0)


## Speed in m/s.
func get_speed() -> float:
	return _speed


func _stick_to_ground() -> void:
	var from: Vector3 = global_position + Vector3.UP * GROUND_PROBE_M * 0.5
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * GROUND_PROBE_M,
			Constants.PHYSICS_LAYER_WORLD)
	query.exclude = [get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		global_position.y = (hit["position"] as Vector3).y
