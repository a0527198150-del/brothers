class_name MetroCar
extends Node3D
## One car of the red line: solid shell with an inside one walks in, sliding doors on both sides, lamps that flicker at
## the tunnel's mouth, passengers when somebody is near. While the doors are shut the people inside collide with the
## car only (RideFrame, interior), so the tunnel's walls and the platforms fly past harmlessly.

const PASSENGER_RANGE_M: float = 24.0
const INSIDE_VIEW_M: float = 70.0
const DOOR_SLIDE_M: float = 0.62

var index: int = 0
var cabs: int = 0
var track: RailTrack = null
var s: float = 0.0
var body: StaticBody3D = null
var ride: RideFrame = null
var passengers: Array[MetroPassenger] = []
## 0..1 per side: index 0 = the platform side (-X, right of the way), 1 = the other.
var door_ratio: Array[float] = [0.0, 0.0]
var lamp_level: float = 0.78
var bogies: Array[MeshInstance3D] = []
var ask_point: Interactable = null
var _leaves: Array[Array] = [[], []]
var _door_shapes: Array[Array] = [[], []]
var _inside_materials: Array[ShaderMaterial] = []
var _strip: StandardMaterial3D = null
var _wish: int = -1
var _seed: int = 1
var _daylight: float = 1.0
var _boards: Array[Label3D] = []


static func create(number: int, new_cabs: int, on: RailTrack, look_seed: int) -> MetroCar:
	var c: MetroCar = MetroCar.new()
	c.name = "MetroCar%d" % (number + 1)
	c.index = number
	c.cabs = new_cabs
	c.track = on
	c._seed = look_seed
	return c


func _ready() -> void:
	var shell: MeshInstance3D = MeshInstance3D.new()
	shell.name = "Shell"
	shell.mesh = MetroCarBuilder.shell_mesh(cabs)
	add_child(shell)
	_build_inside()
	for side: int in 2:
		var x: float = -1.0 if side == 0 else 1.0
		for way: float in [1.0, -1.0]:
			var leaf: MeshInstance3D = MeshInstance3D.new()
			leaf.name = "Door%d%s" % [side, "A" if way > 0.0 else "B"]
			leaf.mesh = MetroCarBuilder.door_mesh(way)
			leaf.position.x = x * (MetroCarBuilder.HALF_W - 0.045)
			leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			leaf.visibility_range_end = 160.0
			add_child(leaf)
			_leaves[side].append(leaf)
	for i: int in 2:
		var bogie: MeshInstance3D = MeshInstance3D.new()
		bogie.name = "Bogie%d" % i
		bogie.mesh = RailCarBuilder.get_bogie_mesh()
		bogie.top_level = true
		bogie.visibility_range_end = 120.0
		bogie.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bogie)
		bogies.append(bogie)
	body = StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = Constants.PHYSICS_LAYER_WORLD | Constants.PHYSICS_LAYER_VEHICLES | RideFrame.LAYER_INTERIOR
	body.collision_mask = 0
	body.set_meta(&"metro_car", self)
	MetroCarBuilder.add_collision(body, cabs)
	add_child(body)
	_door_shapes[0] = MetroCarBuilder.door_boxes(body, -1.0)
	_door_shapes[1] = MetroCarBuilder.door_boxes(body, 1.0)
	ride = RideFrame.new()
	ride.name = "Ride"
	ride.body = self
	ride.interior = true
	var h: float = MetroCarBuilder.END + MetroCarBuilder.GAP * 0.5
	ride.bounds = AABB(Vector3(-MetroCarBuilder.HALF_W + 0.05, MetroCarBuilder.FLOOR_Y - 0.25, -h), Vector3(MetroCarBuilder.HALF_W * 2.0 - 0.1, 2.3, h * 2.0))
	add_child(ride)
	ride.set_sealed(true)
	ask_point = Interactable.new()
	ask_point.name = "ExcuseMe"
	ask_point.kind = Interactable.KIND_TALK
	ask_point.prompt_key = "METRO_PROMPT_EXCUSE_ME"
	ask_point.range_m = 1.7
	ask_point.enabled = false
	ask_point.interaction_completed.connect(func(actor: Node) -> void: ask_way(actor as Node3D))
	add_child(ask_point)
	if cabs != 0:
		_add_board()


func _build_inside() -> void:
	var inside: Array = MetroCarBuilder.interior_mesh(cabs)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.name = "Inside"
	mi.mesh = inside[0]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = INSIDE_VIEW_M
	add_child(mi)
	var ids: Array[StringName] = inside[1]
	for i: int in ids.size():
		if ids[i] == &"strip_light":
			_strip = StandardMaterial3D.new()
			_strip.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			_strip.albedo_color = Color(1.0, 1.0, 0.98)
			mi.set_surface_override_material(i, _strip)
		elif ids[i] in [&"glass", &"rubber_black", &"steel_dark"] or not SpecialMaterials.PAINTS.has(ids[i]):
			mi.set_surface_override_material(i, SpecialMaterials.get_material(ids[i]))
		else:
			var m: ShaderMaterial = RailInterior.make(ids[i], lamp_level, 0.25)
			_inside_materials.append(m)
			mi.set_surface_override_material(i, m)


## Destination over the windscreen.
func _add_board() -> void:
	for e: float in [1.0, -1.0]:
		if not (cabs & (MetroCarBuilder.HAS_CAB_FRONT if e > 0.0 else MetroCarBuilder.HAS_CAB_REAR)):
			continue
		var l: Label3D = Label3D.new()
		l.name = "Board"
		l.font = UIManager.get_font(&"ui_bold")
		l.font_size = 48
		l.pixel_size = 0.0036
		l.modulate = Color(1.0, 0.72, 0.2)
		l.outline_size = 0
		l.position = Vector3(0.0, 3.2, e * (MetroCarBuilder.END + 0.055))
		l.rotation.y = 0.0 if e > 0.0 else PI
		l.visibility_range_end = 90.0
		add_child(l)
		_boards.append(l)


func set_destination(text: String) -> void:
	for l: Label3D in _boards:
		l.text = text


## Puts the car's middle at [param at_s] on its track, moving with [param v].
func place(at_s: float, v: float) -> void:
	s = at_s
	var a: Vector3 = track.sample(s + MetroCarBuilder.BOGIE_Z)
	var b: Vector3 = track.sample(s - MetroCarBuilder.BOGIE_Z)
	var f: Vector3 = (a - b).normalized()
	var left: Vector3 = Vector3.UP.cross(f).normalized()
	var up: Vector3 = f.cross(left)
	var share: float = clampf(v / RailNumbers.METRO_MAX_MPS, 0.0, 1.0)
	var sway: float = -track.curvature(s) * v * v * 0.004 + sin(s * 0.31 + float(index) * 1.7) * 0.0045 * share
	global_transform = Transform3D(Basis(left, up, f).rotated(f, clampf(sway, -0.03, 0.03)), (a + b) * 0.5 + up * sin(s * 0.9) * 0.004 * share)
	if is_inside_tree():
		bogies[0].global_transform = track.get_transform(s + MetroCarBuilder.BOGIE_Z)
		bogies[1].global_transform = track.get_transform(s - MetroCarBuilder.BOGIE_Z)


## Doors of a side (0 = platform side): 0 shut .. 1 open.
func set_doors(ratio: float, side: int = 0) -> void:
	if is_equal_approx(door_ratio[side], ratio):
		return
	var was_shut: bool = door_ratio[side] <= 0.05
	door_ratio[side] = ratio
	var eased: float = smoothstep(0.0, 1.0, ratio)
	(_leaves[side][0] as Node3D).position.z = eased * DOOR_SLIDE_M
	(_leaves[side][1] as Node3D).position.z = -eased * DOOR_SLIDE_M
	var shut: bool = ratio <= 0.05
	if shut != was_shut:
		for shape: CollisionShape3D in _door_shapes[side]:
			shape.disabled = not shut
		ride.set_sealed(door_ratio[0] <= 0.05 and door_ratio[1] <= 0.05)


func are_doors_open() -> bool:
	return door_ratio[0] > 0.6 or door_ratio[1] > 0.6


## Lamp level 0..1 (flicker) and how much daylight comes in (0 in the tunnel).
func set_light(level: float, daylight: float) -> void:
	if is_equal_approx(level, lamp_level) and is_equal_approx(daylight, _daylight):
		return
	lamp_level = level
	_daylight = daylight
	for m: ShaderMaterial in _inside_materials:
		m.set_shader_parameter(&"lamp_level", 0.05 + level * lerpf(0.72, 0.4, daylight))
		m.set_shader_parameter(&"daylight", daylight * 0.5)
	if _strip != null:
		_strip.albedo_color = Color(1.0, 1.0, 0.98) * lerpf(0.16, 1.0, level)


# ------------------------------------------------------------------------------------------------- passengers
## Fills the car with about [param count] people (0 = empty again); [param boys] = boys with their fathers too.
func set_passengers(count: int, boys: bool = false) -> void:
	if count == _wish:
		return
	_wish = count
	for p: MetroPassenger in passengers:
		if is_instance_valid(p):
			p.queue_free()
	passengers.clear()
	if count <= 0:
		ask_point.enabled = false
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = _seed * 131 + index * 17
	var seats: Array[Array] = MetroCarBuilder.seats(cabs)
	var spots: Array[Array] = standing_spots()
	var standing: int = mini(spots.size(), int(floorf(float(count) * 0.5)))
	for i: int in count:
		var boy: bool = boys and i % 6 == 5
		var look: HumanLook = HumanLook.random_boy(rng) if boy else HumanLook.random_civilian(rng)
		var p: MetroPassenger
		if i < standing and not boy:
			p = MetroPassenger.create(look, false, spots[i][0], spots[i][1], i)
			p.aside = spots[i][2]
			p.aside_yaw = spots[i][3]
		else:
			if seats.is_empty():
				break
			var k: int = rng.randi() % seats.size()
			var seat: Array = seats[k]
			seats.remove_at(k)
			p = MetroPassenger.create(look, true, seat[0], seat[1], i, boy)
		passengers.append(p)
		add_child(p)


## Where people stand: [place, yaw, place when asked aside, yaw there]; pairs that block the aisle.
func standing_spots() -> Array[Array]:
	var y: float = MetroCarBuilder.FLOOR_Y
	var out: Array[Array] = []
	for row: Vector2 in [Vector2(1.9, 0.0), Vector2(-1.7, 1.0), Vector2(5.0, 2.0), Vector2(-4.4, 3.0), Vector2(3.2, 4.0), Vector2(-3.3, 5.0)]:
		if (row.x > 4.9 and cabs & MetroCarBuilder.HAS_CAB_FRONT):
			row.x = 4.3
		for side: float in [-1.0, 1.0]:
			var wall_x: float = side * (0.66 if absf(fposmod(absf(row.x), 4.7)) > 0.9 and absf(fposmod(absf(row.x), 4.7)) < 3.9 else 0.98)
			out.append([Vector3(side * 0.31, y, row.x + side * 0.12), PI * 0.5 * side + 0.5 * sin(row.y * 2.0 + side), Vector3(wall_x, y, row.x + side * 0.1), -PI * 0.5 * side + PI])
	return out


## Is somebody standing in the way near [param at] (world)?
func is_blocked_near(at: Vector3, reach: float = 1.5) -> MetroPassenger:
	var local: Vector3 = to_local(at)
	var best: MetroPassenger = null
	var best_d: float = reach
	for p: MetroPassenger in passengers:
		if p.seated or p.is_aside:
			continue
		var d: float = Vector2(p.position.x - local.x, p.position.z - local.z).length()
		if d < best_d:
			best_d = d
			best = p
	return best


## "Excuse me, police": everybody within [param reach] metres of [param who] steps aside. Returns how many did.
func ask_way(who: Node3D, reach: float = 3.4) -> int:
	if who == null:
		return 0
	var local: Vector3 = to_local(who.global_position)
	var moved: int = 0
	for p: MetroPassenger in passengers:
		if not p.seated and not p.is_aside and absf(p.position.z - local.z) < reach:
			p.step_aside()
			moved += 1
	if moved > 0:
		var train: MetroTrain = get_parent() as MetroTrain
		if train != null:
			train.way_asked.emit(self, who)
	return moved


## The nearest passenger to [param who] turns and points toward [param target] (world).
func point_the_way(who: Node3D, target: Vector3) -> MetroPassenger:
	var local: Vector3 = to_local(who.global_position)
	var best: MetroPassenger = null
	for p: MetroPassenger in passengers:
		if p.is_boy:
			continue
		if best == null or absf(p.position.z - local.z) < absf(best.position.z - local.z):
			best = p
	if best != null:
		best.point_to(to_local(target))
	return best


## Keeps the "excuse me" point at whoever is in the player's way.
func update_ask_point(player: Node3D) -> void:
	var blocker: MetroPassenger = is_blocked_near(player.global_position) if player != null and ride.is_riding(player) else null
	ask_point.enabled = blocker != null
	if blocker != null:
		ask_point.position = blocker.position + Vector3.UP * 1.0
