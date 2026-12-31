class_name FlatSt7
extends Landmark
## The tenement opposite the closed bowling hall (mission 1.6): dark stairs that creak, and on floor 3 the empty flat
## whose window looks down on the hall's entrance and its five parking spots. Lot 22 x 26 m on the north side of
## Street 7. While he stays there with the light on ([method set_flashlight_seen] is up to the mission), people down
## there may look up: the window is spot "window".

## Somebody ran over a loose step (not when crouching or walking slowly): the storey it happened on.
signal creaked(storey: int)

const FLOOR: float = 0.16
const LEVELS: Array[float] = [0.16, 4.3, 7.5, 10.7, 13.9]
const ROOF_Y: float = 17.1
const HALL: Rect2 = Rect2(-1.6, -6.4, 3.2, 6.4)
const WELL_D: float = 5.4
const LIVING: Rect2 = Rect2(-9.0, -6.4, 7.4, 6.4)
const BEDROOM: Rect2 = Rect2(-9.0, -11.8, 7.4, 5.4)
const BATH: Rect2 = Rect2(1.6, -6.4, 3.0, 3.2)
const FLAT_STOREY: int = 3
## Creaking steps: height above a storey's floor (share of the flight) where the boards are loose.
const CREAK_SPEED_MPS: float = 1.9


static func get_size() -> Vector2:
	return Vector2(22.0, 26.0)


static func get_height() -> float:
	return ROOF_Y + 0.9


static func get_spots() -> Dictionary[StringName, Vector3]:
	return {
		&"door": Vector3(0.0, FLOOR, 1.0),
		&"lobby": Vector3(0.0, FLOOR, -3.2),
		&"stairs_1": Vector3(-0.8, LEVELS[1], -5.6),
		&"stairs_2": Vector3(-0.8, LEVELS[2], -5.6),
		&"landing": Vector3(0.0, LEVELS[3], -5.0),
		&"flat": Vector3(-3.4, LEVELS[3], -4.6),
		&"window": Vector3(-5.2, LEVELS[3], -0.95),
		&"window_rafi": Vector3(-6.6, LEVELS[3], -1.6),
		&"bedroom": Vector3(-5.0, LEVELS[3], -9.0),
	}


static func get_spot_yaws() -> Dictionary[StringName, float]:
	return {&"window": PI, &"window_rafi": PI}


static func get_far_boxes() -> Array[Dictionary]:
	return [{"center": Vector3(0.0, ROOF_Y * 0.5, -13.0), "size": Vector3(22.0, ROOF_Y, 26.0), "facade": &"facade_stone_beige", "cols": 7, "rows": 5}]


static func get_views() -> Dictionary[StringName, Array]:
	return {
		&"front": [Vector3(-14.0, 1.75, 19.0), Vector3(0.0, 7.5, -4.0)],
		&"lobby": [Vector3(1.0, 1.7, -0.8), Vector3(-0.4, 1.8, -11.0)],
		&"stairs": [Vector3(1.0, LEVELS[1] + 1.7, -0.8), Vector3(-0.6, LEVELS[1] + 1.2, -11.0)],
		&"flat": [Vector3(-2.2, LEVELS[3] + 1.7, -5.8), Vector3(-7.4, LEVELS[3] + 0.9, -0.6)],
		&"window": [Vector3(-5.2, LEVELS[3] + 1.65, -0.9), Vector3(-2.0, 1.0, 26.0)],
		&"bedroom": [Vector3(-2.2, LEVELS[3] + 1.7, -7.0), Vector3(-8.0, LEVELS[3] + 0.7, -11.0)],
	}


func _build_landmark() -> void:
	var k: InteriorKit = make_kit(17)
	k.facade = &"facade_stone_beige"
	k.trim = &"trim_dark"
	k.ground_slab(Rect2(-11.0, -26.0, 22.0, 26.0))
	var house: StairHouse = StairHouse.new(k, Rect2(-11.0, -26.0, 22.0, 26.0), HALL, WELL_D)
	house.levels = LEVELS.duplicate()
	house.top_y = ROOF_Y
	house.inside = 4
	house.rnd = 0.71
	house.hall_look["wall"] = &"in_wall_dado_brown"
	house.hall_look["level"] = 0.3
	house.plan = _plan.bind(k)
	house.furnish = _furnish.bind(k, house)
	house.build()
	k.enter_outside()
	var whole: Rect2 = Rect2(-11.0, -26.0, 22.0, 26.0)
	k.cornice(whole, ROOF_Y + 0.05, {})
	k.cornice(whole, LEVELS[1] + 0.12, {"out": 0.14, "h": 0.24, "brackets": false})
	k.put(&"shop_front", Vector3(-6.4, 0.0, 0.0), 0.0, {"w": 8.8, "sign": "LM_SIGN_LAUNDRY", "bg": Color(0.12, 0.3, 0.36)})
	k.put(&"shop_front", Vector3(6.4, 0.0, 0.0), 0.0, {"w": 8.8, "sign": "LM_SIGN_HARDWARE", "bg": Color(0.34, 0.2, 0.08), "awning": "awning_brown"})
	k.put(&"canopy", Vector3.ZERO, 0.0, {"w": 2.4, "d": 1.2, "y": 2.9})
	k.put(&"downpipe", Vector3(-10.7, 0.0, 0.0), 0.0, {"h": ROOF_Y - 0.4})
	k.put(&"ac_unit", Vector3(6.4, LEVELS[2] + 0.55, 0.0))
	k.put(&"ac_unit", Vector3(9.4, LEVELS[1] + 0.55, 0.0))
	k.enter_outside(ROOF_Y, 6)
	k.put(&"water_tank", Vector3(-5.0, 0.0, -17.0))
	k.put(&"roof_hut", Vector3(3.6, 0.0, -14.0))
	k.put(&"roof_vent", Vector3(7.6, 0.0, -20.0), 0.0, {"kind": &"chimney"})


func _plan(s: int, k: InteriorKit) -> Array:
	if s != FLAT_STOREY:
		return []
	k.room(&"living", LIVING, {"floor": &"in_floor_wood_old", "wall": &"in_wallpaper_green", "ceiling": &"in_ceiling_old", "level": 0.4, "day": 0.3, "lamp": InteriorKit.LAMP_WARM})
	k.room(&"bedroom", BEDROOM, {"floor": &"in_floor_wood_old", "wall": &"in_plaster_old", "ceiling": &"in_ceiling_old", "level": 0.35, "day": 0.1, "lamp": InteriorKit.LAMP_WARM})
	k.opening(&"door", Vector2(-1.6, -4.4), 1.1, {"id": &"flat", "style": &"wood_dark"})
	k.opening(&"gap", Vector2(-5.2, -6.4), 1.2, {"h": 2.1})
	k.opening(&"window", Vector2(-4.9, 0.0), 3.3, {"sill": 0.8, "h": 1.7, "glass": &"in_glass_clear"})
	return [LIVING, BEDROOM]


func _furnish(s: int, k: InteriorKit, house: StairHouse) -> void:
	house.flat_doors(s, [[FLAT_STOREY, &"left"]])
	match s:
		0:
			k.put_wall(&"mail_boxes", &"left", -4.4, {"nx": 4, "ny": 3})
		1:
			k.put(&"plant", Vector3(1.2, 0.0, -0.7), 0.0, {"h": 0.8, "dead": true})
		2:
			k.put(&"boxes", Vector3(1.15, 0.0, -0.8), 0.2, {"n": 3})
		FLAT_STOREY:
			_flat(k)


func _flat(k: InteriorKit) -> void:
	k.enter(&"living")
	k.lamp(&"bulb", Vector2(-5.2, -3.4), {"energy": 0.6})
	k.put_wall(&"curtains", &"front", -4.9, {"w": 4.6, "color": Color(0.35, 0.33, 0.27)})
	k.put(&"dust_sheet", Vector3(-7.9, 0.0, -4.4), PI * 0.5, {"w": 1.9, "d": 0.9, "h": 0.8})
	k.put(&"chair", Vector3(-6.6, 0.0, -0.9), PI + 0.4, {})
	k.put(&"crate", Vector3(-3.9, 0.0, -0.75), 0.05, {"s": Vector3(0.6, 0.6, 0.5), "cover": false})
	k.put(&"boxes", Vector3(-8.3, 0.0, -1.0), 0.3, {"n": 4})
	k.put_wall(&"radiator", &"front", -7.7)
	k.put_wall(&"shelf", &"right", -2.0, {"w": 1.4, "goods": &"none", "h": 1.7})
	k.interact(&"microphone", Vector3(-5.2, 1.1, -0.6), "LM_USE_MICROPHONE", {"enabled": false})
	k.cover(Vector3(-6.6, 0.0, -0.8), Vector3.BACK)
	k.enter(&"bedroom")
	k.lamp(&"bulb", Vector2(-5.2, -9.2), {"energy": 0.5})
	k.put_wall(&"bed", &"left", -9.0, {"w": 1.4, "unmade": true, "color": Color(0.5, 0.48, 0.42)})
	k.put(&"dust_sheet", Vector3(-2.6, 0.0, -10.9), 0.0, {"w": 1.4, "d": 0.7, "h": 1.5})
	k.put_wall(&"fake_window", &"back", -6.4, {"w": 1.2, "h": 1.3})
	k.hide_spot(Vector3(-2.4, 0.0, -7.0), Vector3.LEFT)


func _on_landmark_ready() -> void:
	# Loose boards: one on every flight.
	for s: int in 3:
		var rise: float = LEVELS[s + 1] - LEVELS[s]
		_loose_step(s, Vector3(0.8, LEVELS[s] + rise * 0.3, -6.4 - 2.4))
		_loose_step(s, Vector3(-0.8, LEVELS[s] + rise * 0.78, -6.4 - 1.7))


func _loose_step(s: int, at: Vector3) -> void:
	var area: Area3D = Area3D.new()
	area.name = "Creak_%d" % get_child_count()
	area.collision_layer = 0
	area.collision_mask = Constants.PHYSICS_LAYER_CHARACTERS
	area.position = at + Vector3(0.0, 0.5, 0.0)
	var shape: CollisionShape3D = CollisionShape3D.new()
	var b: BoxShape3D = BoxShape3D.new()
	b.size = Vector3(1.4, 1.2, 0.5)
	shape.shape = b
	area.add_child(shape)
	add_child(area)
	area.body_entered.connect(_on_step.bind(s))


func _on_step(who: Node3D, s: int) -> void:
	var body: CharacterBody3D = who as CharacterBody3D
	if body == null or body.get(&"crouching") == true or Vector2(body.velocity.x, body.velocity.z).length() < CREAK_SPEED_MPS:
		return
	KitServices.play_at(self, "res://audio/sfx/floor_creak.wav", body.global_position, 20.0)
	creaked.emit(s)
