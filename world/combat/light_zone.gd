class_name LightZone
extends Node3D
## A lit place at night for the guards' eyes (partE §1.9): under a lamp, in front of a window, inside a lit hall they
## see 25 m instead of 8. Mission scenes put one where they put a lamp:
##   LightZone.place(world.world_root, lamp_position, 7.0)
## Outside zones the daylight counts (TimeWeather). A zone may be dark on purpose: level 0.0 inside a building by day.

const GROUP: StringName = &"light_zones"

@export var radius_m: float = 6.0
## 0 dark .. 1 bright.
@export var level: float = 1.0
@export var enabled: bool = true


static func place(parent: Node, at: Vector3, radius: float, brightness: float = 1.0) -> LightZone:
	var zone: LightZone = LightZone.new()
	zone.name = "LightZone"
	zone.radius_m = radius
	zone.level = brightness
	parent.add_child(zone)
	zone.global_position = at
	return zone


func _ready() -> void:
	add_to_group(GROUP)


## How well a man at [param at] is lit, 0..1: the strongest zone he stands in, else daylight (half in fog).
static func get_light_at(tree: SceneTree, at: Vector3) -> float:
	var best: float = -1.0
	for node: Node in tree.get_nodes_in_group(GROUP):
		var zone: LightZone = node as LightZone
		if zone == null or not zone.enabled:
			continue
		var flat: float = Vector2(zone.global_position.x - at.x, zone.global_position.z - at.z).length()
		if flat > zone.radius_m or absf(zone.global_position.y - at.y) > 6.0:
			continue
		best = maxf(best, zone.level * clampf(1.4 - flat / zone.radius_m, 0.0, 1.0))
	if best >= 0.0:
		return best
	return clampf(1.0 - TimeWeather.night_factor, 0.0, 1.0)
