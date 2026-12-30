class_name StairHouse
extends RefCounted
## An apartment house with a stairwell one can climb: on every storey a hall with the flats' doors round a U stair, the
## rest of the storey closed (shader facade with a collision box), and only the flats a mission needs built for real.
##
##   var house := StairHouse.new(kit, Rect2(-11, -26, 22, 26), Rect2(-1.6, -6, 3.2, 6), 5.4)
##   house.levels = [0.16, 4.3, 7.5, 10.7, 13.9]; house.top_y = 17.1; house.inside = 4
##   house.plan = func(storey): ...kit.room(...), kit.opening(...); return [Rect2 of every room made]
##   house.furnish = func(storey): ...kit.enter(...), kit.put(...)
##   house.build()

const FLIGHT_CLEAR_M: float = 0.3

var kit: InteriorKit
## Outline of the house (local x / z).
var whole: Rect2
## Hall in front of the stairs (its front end may be the street wall) and the stairwell behind it.
var hall: Rect2
var well: Rect2
## Floor heights, lowest first; the roof is at top_y.
var levels: Array[float] = []
var top_y: float = 0.0
## Storeys with a hall one can reach (1 = ground floor only).
var inside: int = 1
## The stairs go on to the roof, through a hut with a door (id "roof").
var roof_door: bool = false
## Height of the first storey with the window facade (the ground floor is plain, for shop fronts).
var plain_ground: bool = true
var plan: Callable
var furnish: Callable
var hall_look: Dictionary = {"floor": &"in_floor_tile", "wall": &"in_wall_dado_green", "ceiling": &"in_ceiling_old", "level": 0.45, "day": 0.12, "lamp": InteriorKit.LAMP_WARM}
var front_door: Dictionary = {"id": &"front", "style": &"wood_green"}
var window: Vector2 = Vector2(0.42, 0.52)
var rnd: float = 0.4
## Number on the first flat's door.
var hall_window: bool = true
var roof_opts: Dictionary = {}
var facade_opts: Dictionary = {}


func _init(p_kit: InteriorKit, p_whole: Rect2, p_hall: Rect2, well_depth: float = 5.4) -> void:
	kit = p_kit
	whole = p_whole.abs()
	hall = p_hall.abs()
	well = Rect2(hall.position.x, hall.position.y - well_depth, hall.size.x, well_depth)


## Id of the hall room of a storey.
static func hall_id(storey: int) -> StringName:
	return StringName("hall_%d" % storey)


## Builds everything: storeys, stairs, doors, facade, roof.
func build() -> void:
	var k: InteriorKit = kit
	for s: int in levels.size():
		var y0: float = levels[s]
		var y1: float = levels[s + 1] if s + 1 < levels.size() else top_y
		var used: Array[Rect2] = []
		if s < inside:
			k.begin_storey(s, y0, y1 - y0 - 0.3, 0.3)
			used = _storey(s, y1)
		_fill(s, 0.0 if s == 0 else y0, y1, used)
	_roof()
	# The callables may hold this object: let go of them.
	plan = Callable()
	furnish = Callable()


func _storey(s: int, y1: float) -> Array[Rect2]:
	var k: InteriorKit = kit
	var id: StringName = hall_id(s)
	var look: Dictionary = hall_look.duplicate()
	k.room(id, hall.merge(well), look)
	k.replace_room(id, [hall, well])
	var up: bool = s + 1 < inside or roof_door
	if s > 0:
		k.floor_hole(well)
	if up:
		k.ceiling_hole(well)
	var at_front: bool = absf(hall.end.y - whole.end.y) < 0.05
	if at_front:
		if s == 0:
			k.opening(&"door", Vector2(hall.get_center().x, hall.end.y), 1.25, front_door)
		elif hall_window:
			k.opening(&"window", Vector2(hall.get_center().x, hall.end.y), 1.3, {"sill": 0.9, "h": 1.5})
	var used: Array[Rect2] = [hall, well]
	if plan.is_valid():
		var made: Variant = plan.call(s)
		if made is Array:
			for r: Variant in made as Array:
				used.append((r as Rect2).abs())
	k.build_storey(0.0 if s == 0 else levels[s])
	k.enter(id)
	if up:
		k.stairs_u(well, 0.0, y1, s + 1 >= inside and not roof_door)
	k.lamp(&"dome", hall.get_center(), {"energy": 0.6})
	k.lamp(&"wall", Vector2(well.get_center().x, well.position.y + 0.34), {"y": 2.2, "energy": 0.5})
	if furnish.is_valid():
		furnish.call(s)
	return used


## The closed rest of a storey.
func _fill(s: int, y0: float, y1: float, used: Array[Rect2]) -> void:
	kit.enter_outside()
	for piece: Rect2 in InteriorKit.cut_rect(whole, used):
		if piece.size.x < 0.05 or piece.size.y < 0.05:
			continue
		var sides: String = ""
		if absf(piece.end.y - whole.end.y) < 0.05:
			sides += "f"
		if absf(piece.position.y - whole.position.y) < 0.05:
			sides += "b"
		if absf(piece.position.x - whole.position.x) < 0.05:
			sides += "l"
		if absf(piece.end.x - whole.end.x) < 0.05:
			sides += "r"
		var plain: bool = plain_ground and s == 0
		var o: Dictionary = {"floors": 1, "sides": sides, "window": window, "rnd": rnd, "trims": true,
				"cols": 0 if plain or piece.size.x < 1.8 else maxi(1, roundi(piece.size.x / 3.1)),
				"side_cols": 0 if plain or piece.size.y < 1.8 else maxi(1, roundi(piece.size.y / 3.6))}
		o.merge(facade_opts, true)
		kit.facade_block(piece, y0, y1, o)


func _roof() -> void:
	var k: InteriorKit = kit
	var opts: Dictionary = roof_opts.duplicate()
	if roof_door:
		var landing: Rect2 = Rect2(well.position.x, well.end.y, well.size.x, 1.7)
		opts["holes"] = [well.merge(landing)]
		k.begin_storey(levels.size(), top_y, 2.4, 0.25)
		k.room(&"roof_hut", well.merge(landing), {"floor": &"in_floor_concrete", "wall": &"in_plaster_old", "ceiling": &"in_ceiling_old", "level": 0.35, "day": 0.15, "facade": &"bulkhead"})
		k.floor_hole(well)
		k.opening(&"door", Vector2(well.get_center().x, landing.end.y), 1.2, {"id": &"roof", "style": &"metal_rust"})
		k.build_storey(top_y)
		k.enter(&"roof_hut")
		k.lamp(&"bulb", Vector2(well.get_center().x, well.end.y + 0.8), {"energy": 0.5, "drop": 0.3})
		k.rail(Vector3(well.position.x + 0.3, top_y, well.end.y + 0.03), Vector3(well.get_center().x - 0.06, top_y, well.end.y + 0.03))
		k.enter_outside()
		k.roof(well.merge(landing), top_y + 2.65, {"parapet": 0.0})
	k.roof(whole, top_y, opts)


## Doors of flats round the hall (pictures of doors, or your own openings): one on each long wall of every storey but
## [param skip] ([[storey, side]]).
func flat_doors(s: int, skip: Array = [], color: Color = Color(0.36, 0.22, 0.13)) -> void:
	for side: StringName in [&"left", &"right"]:
		if [s, side] in skip:
			continue
		var z: float = hall.get_center().y + (hall.size.y * 0.22 if side == &"left" else 0.0)
		kit.put_wall(&"closed_door", side, z, {"color": color})
		var at: Array = kit.wall_at(side, z - 0.9)
		kit.put(&"rug", (at[0] as Vector3) + Vector3(0.45 if side == &"left" else -0.45, 0.0, 0.9), float(at[1]), {"w": 0.8, "d": 0.45, "color": Color(0.3, 0.24, 0.17)})
