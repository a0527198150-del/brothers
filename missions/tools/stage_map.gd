extends SceneTree
## Author's tool: what is where in the built world, without a screen (docs/build/MISSIONS.md, "finding places").
##   godot --headless --path . -s res://missions/tools/stage_map.gd -- places [text]          world location ids
##   ... -- map x0 z0 x1 z1 [metres per letter] [height]   a map from above: # wall, . free, letters = locations
##   ... -- route x1 z1 x2 z2 [height]              a walkable way from one point to another as pos(...) lines
##   ... -- route x1 y1 z1 x2 y2 z2                 the same over stairs and storeys
##   ... -- free x z                                 the nearest free spot
##   ... -- heights x z [x z ...]                    every floor and roof over these points
##   ... -- sees x y z x y z                         is the line of sight open, else where it is blocked


## The GameWorld. Not typed: scripts started with -s are compiled before the autoloads exist.
var _world: Node3D = null
var _grid: WalkGrid = null


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		print("places | map x0 z0 x1 z1 [step] | route x1 z1 x2 z2 [height] | free x z")
		quit(1)
		return
	_world = (load("res://world/game/game_world.tscn") as PackedScene).instantiate() as Node3D
	_world.set(&"show_briefing", false)
	_world.set(&"capture_mouse", false)
	root.add_child(_world)
	for i: int in 5:
		await physics_frame
	match args[0]:
		"places":
			_print_places(args[1] if args.size() > 1 else "")
		"map":
			await _print_map(Rect2(Vector2(_n(args, 1), _n(args, 2)), Vector2.ZERO).expand(Vector2(_n(args, 3), _n(args, 4))), _n(args, 5, 2.0), _n(args, 6))
		"route":
			if args.size() >= 7:
				await _print_route(Vector3(_n(args, 1), _n(args, 2), _n(args, 3)), Vector3(_n(args, 4), _n(args, 5), _n(args, 6)))
			else:
				await _print_route(Vector3(_n(args, 1), _n(args, 5), _n(args, 2)), Vector3(_n(args, 3), _n(args, 5), _n(args, 4)))
		"heights":
			for i: int in range(1, args.size() - 1, 2):
				await _print_heights(Vector2(_n(args, i), _n(args, i + 1)))
		"sees":
			await _print_sight(Vector3(_n(args, 1), _n(args, 2), _n(args, 3)), Vector3(_n(args, 4), _n(args, 5), _n(args, 6)))
		"free":
			await _print_free(Vector2(_n(args, 1), _n(args, 2)))
	quit()


func _n(args: PackedStringArray, index: int, fallback: float = 0.0) -> float:
	return args[index].to_float() if args.size() > index else fallback


func _print_places(filter: String) -> void:
	for id: StringName in _world.call(&"get_location_ids"):
		if filter.is_empty() or String(id).contains(filter):
			var t: Transform3D = (_world.call(&"get_location", id) as Transform3D)
			print("%-34s x %.1f  y %.1f  z %.1f  yaw %d" % [id, t.origin.x, t.origin.y, t.origin.z, roundi(rad_to_deg(t.basis.get_euler().y))])


## Loads the chunks round a point.
func _go(center: Vector2) -> void:
	var player: Node3D = _world.get(&"player") as Node3D
	player.global_position = Vector3(center.x, 60.0, center.y)
	player.process_mode = Node.PROCESS_MODE_DISABLED
	(_world.get(&"streamer") as Node).call(&"update_now")
	# Chunks come at once; enterable buildings near by too.
	for child: Node in _world.get_children():
		if child.has_method(&"landmark_at"):
			child.call(&"update_now")
	for i: int in 30:
		await physics_frame
	_grid = null


## A grid that takes unlocked doors as open.
func _get_grid() -> WalkGrid:
	if _grid == null:
		_grid = WalkGrid.new(_world.get_world_3d().direct_space_state)
		_grid.passable = StageWays.get_open_doors(self, true)
	return _grid


func _is_free(at: Vector2, height: float) -> bool:
	_get_grid()
	return _grid.is_free_at(Vector3(at.x, height, at.y))


func _print_map(area: Rect2, step: float, height: float) -> void:
	await _go(area.get_center())
	var marks: Dictionary = {}
	var names: Array[String] = []
	for id: StringName in _world.call(&"get_location_ids"):
		var at: Vector3 = (_world.call(&"get_location", id) as Transform3D).origin
		if area.has_point(Vector2(at.x, at.z)):
			var cell: Vector2i = Vector2i(int((at.x - area.position.x) / step), int((at.z - area.position.y) / step))
			var letter: String = String.chr(65 + names.size() % 26)
			marks[cell] = letter
			names.append("%s = %s" % [letter, id])
	for row: int in int(area.size.y / step):
		var line: String = ""
		for column: int in int(area.size.x / step):
			var cell: Vector2i = Vector2i(column, row)
			var at: Vector2 = area.position + (Vector2(cell) + Vector2(0.5, 0.5)) * step
			line += str(marks[cell]) if marks.has(cell) else ("." if _is_free(at, height) else "#")
		print("z %6.1f  %s" % [area.position.y + (float(row) + 0.5) * step, line])
	print("x from %.1f, %.1f m per letter" % [area.position.x, step])
	for text: String in names:
		print(text)


func _print_heights(at: Vector2) -> void:
	await _go(at)
	var found: Array[String] = []
	var from: float = 120.0
	while from > -10.0 and found.size() < 12:
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(at.x, from, at.y), Vector3(at.x, -10.0, at.y), Constants.PHYSICS_LAYER_WORLD)
		var hit: Dictionary = _world.get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			break
		found.append("%.2f" % (hit["position"] as Vector3).y)
		from = (hit["position"] as Vector3).y - 0.4
	print("(%.1f, %.1f): %s" % [at.x, at.y, ", ".join(found)])


func _print_sight(from: Vector3, to: Vector3) -> void:
	await _go(Vector2((from.x + to.x) * 0.5, (from.z + to.z) * 0.5))
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, Constants.PHYSICS_LAYER_WORLD)
	var hit: Dictionary = _world.get_world_3d().direct_space_state.intersect_ray(query)
	print("open" if hit.is_empty() else "blocked at %s" % (hit["position"] as Vector3).snappedf(0.1))


func _print_free(at: Vector2) -> void:
	await _go(at)
	for ring: int in 40:
		for i: int in 16:
			var spot: Vector2 = at + Vector2.from_angle(TAU * float(i) / 16.0) * float(ring) * 0.5
			if _is_free(spot, 0.0):
				print("free: pos(Vector3(%.1f, 0.0, %.1f))" % [spot.x, spot.y])
				return
	print("nothing free within 20 m")


func _print_route(from: Vector3, to: Vector3) -> void:
	await _go(Vector2(from.x + to.x, from.z + to.z) * 0.5)
	var grid: WalkGrid = _get_grid()
	var way: PackedVector3Array = grid.find_path(from, to)
	if way.is_empty():
		print("no way (try other points or a shorter part, or -- map to look at the area)")
		return
	var length: float = from.distance_to(way[0])
	for i: int in way.size():
		if i > 0:
			length += way[i].distance_to(way[i - 1])
		print("pos(Vector3(%.1f, %.1f, %.1f))" % [way[i].x, way[i].y, way[i].z])
	print("%d points, %.0f m" % [way.size(), length])
