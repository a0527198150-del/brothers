class_name StationStand
extends Landmark
## The whole police station as one landmark, for the tools and tests (pictures, reach checker): the station itself is
## a StationBuilding that GameWorld places. Switches: "rooms" (true = every room of the shop is built), "restored"
## (true = after mission 0.4). Default: both on.

var station: StationBuilding


static func get_size() -> Vector2:
	return StationWings.get_size()


static func get_height() -> float:
	return StationWings.get_height()


static func get_spots() -> Dictionary[StringName, Vector3]:
	var out: Dictionary[StringName, Vector3] = {&"door": Vector3(0.0, 0.15, 2.4)}
	out.merge(StationBuilding.ROOM_POINTS)
	out.merge(StationBuilding.SPOTS)
	out.merge(StationWings.SPOTS)
	return out


static func get_ground_holes() -> Array[Rect2]:
	return StationBuilding.get_ground_holes()


static func get_views() -> Dictionary[StringName, Array]:
	var out: Dictionary[StringName, Array] = StationWings.get_views()
	out[&"front"] = [Vector3(-13.0, 1.7, 19.0), Vector3(1.0, 5.0, -2.0)]
	out[&"lobby"] = [Vector3(4.3, StationBuilding.FLOOR_Y + 1.7, -1.45), Vector3(-2.8, StationBuilding.FLOOR_Y + 1.15, -6.4)]
	out[&"corridor"] = [Vector3(4.0, StationBuilding.FLOOR_Y + 1.7, -8.8), Vector3(-4.0, StationBuilding.FLOOR_Y + 1.2, -9.6)]
	out[&"cells"] = [Vector3(-6.6, StationBuilding.FLOOR_Y + 1.7, -11.0), Vector3(-11.4, StationBuilding.FLOOR_Y + 1.0, -17.4)]
	out[&"back"] = [Vector3(12.0, 2.2, -41.0), Vector3(2.0, 3.0, -22.0)]
	return out


func _build_landmark() -> void:
	station = StationBuilding.new()
	station.name = "Station"
	station.threaded_wings = false
	add_child(station)


func _on_landmark_ready() -> void:
	kit = station.wings.kit
	set_state(&"rooms", states.get(&"rooms", true))
	set_state(&"restored", states.get(&"restored", true))


func _apply_state(key: StringName, value: Variant) -> void:
	match key:
		&"rooms":
			for id: StringName in StationWings.ROOMS.keys():
				station.set_room_built(id, bool(value))
		&"restored":
			station.set_run_down(not bool(value))


func get_door(id: StringName) -> LandmarkDoor:
	return station.wings.get_door(id)


func get_doors() -> Array[LandmarkDoor]:
	return station.wings.get_doors()


func get_interactable(id: StringName) -> Interactable:
	return station.wings.get_interactable(id)


func get_links() -> Array[Dictionary]:
	return station.wings.get_links()


func get_surface_count() -> int:
	var n: int = station.wings.get_surface_count()
	for node: Node in station.find_children("*", "MeshInstance3D", true, false):
		if not station.wings.is_ancestor_of(node):
			n += (node as MeshInstance3D).mesh.get_surface_count()
	return n


func set_roof_visible(value: bool) -> void:
	station.wings.set_roof_visible(value)
	station.exterior.visible = value
