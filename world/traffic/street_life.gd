class_name StreetLife
extends Node3D
## Drop-in street life for a scene with one 4-way junction (like the stage-0 street): builds the lane
## graph (TrafficLaneGraph.build_cross), a TrafficManager with auto spawn, and a PedestrianCrowd, and
## wires them together (people crossing are obstacles for cars, the player's shout reaches the crowd).
## Usage:
##     var life: StreetLife = StreetLife.new()
##     life.light = my_traffic_light            # TrafficLight at the junction
##     life.half_x = 170.0; life.half_z = 90.0   # lane ends from the junction centre
##     life.lane_offset = layout.lane_half_offset; life.half_road = layout.half_road
##     life.stop_distance = StreetKit.stop_line_distance(layout)
##     add_child(life)                           # builds in _ready()
##     life.set_player(police_car_or_player)     # any time; may be null
## Must sit at the world origin (lane points are world positions).

@export var tuning: LifeTuning
@export var seed_value: int = 4242
@export var pedestrian_count: int = 15
## District index for the criminal-car count (0 = the South Quarter).
@export var district: int = 0
## < 0 = the quality cap from Constants.
@export var max_cars_override: int = -1

var light: TrafficLight = null
var center: Vector3 = Vector3.ZERO
var half_x: float = 170.0
var half_z: float = 90.0
var lane_offset: float = 1.75
var half_road: float = 6.0
var stop_distance: float = 10.0
var sidewalk_half_length: float = 140.0

var traffic: TrafficManager = null
var crowd: PedestrianCrowd = null
var graph: TrafficLaneGraph = null


func _ready() -> void:
	if tuning == null:
		tuning = LifeTuning.get_default()
	graph = TrafficLaneGraph.build_cross(center, half_x, half_z, lane_offset, stop_distance, 0, tuning.car_max_speed_mps)
	traffic = TrafficManager.new()
	traffic.name = "Traffic"
	traffic.tuning = tuning
	traffic.district = district
	traffic.max_cars_override = max_cars_override
	traffic.set_seed(seed_value)
	add_child(traffic)
	var lights: Array[TrafficLight] = [light]
	traffic.load_graph(graph, lights)
	crowd = PedestrianCrowd.new()
	crowd.name = "Pedestrians"
	crowd.tuning = tuning
	crowd.light = light
	crowd.half_road = half_road
	crowd.street_half_length = sidewalk_half_length
	add_child(crowd)
	crowd.spawn(pedestrian_count, seed_value + 1)
	traffic.obstacle_provider = crowd.get_road_positions
	traffic.start_auto(true)


## The player (police car or officer). A PlayerController's shout reaches the crowd.
func set_player(node: Node3D) -> void:
	if traffic != null:
		traffic.player = node
	if crowd != null:
		crowd.player = node
	if node != null and node.has_signal(&"shouted") and not node.is_connected(&"shouted", _on_shouted):
		node.connect(&"shouted", _on_shouted)


func _on_shouted(origin: Vector3, radius_m: float, _line_key: String, _kneel: bool) -> void:
	if crowd != null:
		crowd.notify_shout(origin, radius_m)
