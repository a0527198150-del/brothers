class_name LandmarkLights
extends RefCounted
## The light of a landmark: one zone per room. A zone has the colour and level of its lamps and a share of
## daylight; its state is ON, DIM, OFF or BLACKOUT. The zones feed the interior materials (no cost per room), and a
## small pool of OmniLights (no shadows) moves to the fixtures nearest the camera and fades in and out.

enum State { ON, DIM, OFF, BLACKOUT }

const STATE_NAMES: Dictionary[String, int] = {"on": State.ON, "dim": State.DIM, "off": State.OFF, "blackout": State.BLACKOUT}
const DIM_LEVEL: float = 0.32
const POOL_SIZE: int = 4
const POOL_REACH_M: float = 16.0
const FADE_PER_S: float = 3.0
## Zone index 0 is "outside / no room": always daylight, no lamps.
const OUTSIDE: int = 0

## {id, color, level, day, state, storey, rect}.
var zones: Array[Dictionary] = []
## {zone, position (local), color, energy, range}.
var fixtures: Array[Dictionary] = []
var materials: InteriorMaterials
## Multiplies the daylight of every room: a big building without power is read by its windows, and the eye gets used
## to it (the empty headquarters).
var day_gain: float = 1.0:
	set(value):
		day_gain = value
		_dirty = true
var pool: Array[OmniLight3D] = []
var _pool_fixture: Array[int] = []
var _index: Dictionary[StringName, int] = {}
var _dirty: bool = true


func _init(material_set: InteriorMaterials) -> void:
	materials = material_set
	add_zone(&"outside", Color.BLACK, 0.0, 1.0)


## Adds a zone (a room) and returns its index; the same id returns the same zone.
func add_zone(id: StringName, color: Color, level: float, day: float, storey: int = 0, rect: Rect2 = Rect2()) -> int:
	if _index.has(id):
		return _index[id]
	if zones.size() >= InteriorMaterials.MAX_ZONES:
		push_warning("LandmarkLights: more than %d zones, %s shares the last one" % [InteriorMaterials.MAX_ZONES, id])
		_index[id] = zones.size() - 1
		return zones.size() - 1
	zones.append({"id": id, "color": color, "level": level, "day": day, "state": State.ON, "storey": storey, "rect": rect})
	_index[id] = zones.size() - 1
	_dirty = true
	return zones.size() - 1


func has_zone(id: StringName) -> bool:
	return _index.has(id)


func get_zone(id: StringName) -> int:
	return _index.get(id, OUTSIDE)


func add_fixture(zone: int, position: Vector3, color: Color, energy: float, range_m: float) -> void:
	fixtures.append({"zone": zone, "position": position, "color": color, "energy": energy, "range": range_m})


## State of one room ("" = every room).
func set_state(state: State, zone_id: StringName = &"") -> void:
	for k: int in range(1, zones.size()):
		if zone_id == &"" or zones[k]["id"] == zone_id:
			zones[k]["state"] = state
	_dirty = true
	apply()


func get_state(zone_id: StringName) -> State:
	return zones[get_zone(zone_id)]["state"]


## Lamp level and daylight share of a room (a restored room is brighter; boards off the windows let the day in).
func set_levels(zone_id: StringName, level: float, day: float = -1.0) -> void:
	var z: Dictionary = zones[get_zone(zone_id)]
	z["level"] = level
	if day >= 0.0:
		z["day"] = day
	_dirty = true
	apply()


## 0..1: how bright the lamps of the zone burn now.
func get_lamp_factor(zone: int) -> float:
	match int(zones[zone]["state"]):
		State.ON:
			return 1.0
		State.DIM:
			return DIM_LEVEL
	return 0.0


## Pushes the zones to the materials when something changed.
func apply() -> void:
	if not _dirty or materials == null:
		return
	_dirty = false
	var out: PackedVector4Array = PackedVector4Array()
	out.resize(InteriorMaterials.MAX_ZONES)
	out.fill(Vector4(0.0, 0.0, 0.0, 1.0))
	for k: int in zones.size():
		var z: Dictionary = zones[k]
		var c: Color = z["color"]
		var f: float = float(z["level"]) * get_lamp_factor(k)
		var day: float = minf(float(z["day"]) * day_gain, 1.0) * (0.25 if int(z["state"]) == State.BLACKOUT else 1.0)
		out[k] = Vector4(c.r * f, c.g * f, c.b * f, day)
	materials.set_zones(out)


## Makes the OmniLight pool under [param parent] (main thread).
func make_pool(parent: Node3D, size: int = POOL_SIZE) -> void:
	if fixtures.is_empty():
		return
	for k: int in mini(size, fixtures.size()):
		var light: OmniLight3D = OmniLight3D.new()
		light.name = "Lamp%d" % k
		light.shadow_enabled = false
		light.light_specular = 0.35
		light.omni_attenuation = 1.2
		light.light_energy = 0.0
		light.visible = false
		parent.add_child(light)
		pool.append(light)
		_pool_fixture.append(-1)


## Moves the pool to the lit fixtures nearest [param eye] (local) on its storey; call every ~0.2 s, then fade().
func assign(eye: Vector3, active: bool) -> void:
	if pool.is_empty():
		return
	var ranked: Array[Vector2] = []
	if active:
		for k: int in fixtures.size():
			var f: Dictionary = fixtures[k]
			if get_lamp_factor(f["zone"]) <= 0.0:
				continue
			var p: Vector3 = f["position"]
			var dy: float = p.y - eye.y
			var d: float = Vector2(p.x - eye.x, p.z - eye.z).length() + (0.0 if dy > -1.0 and dy < 3.5 else 8.0)
			if d < POOL_REACH_M:
				ranked.append(Vector2(d, float(k)))
		ranked.sort()
	var wanted: Array[int] = []
	for k2: int in mini(ranked.size(), pool.size()):
		wanted.append(int(ranked[k2].y))
	for slot: int in pool.size():
		if _pool_fixture[slot] >= 0 and not wanted.has(_pool_fixture[slot]):
			_pool_fixture[slot] = -1
	for w: int in wanted:
		if _pool_fixture.has(w):
			continue
		for slot2: int in pool.size():
			if _pool_fixture[slot2] == -1 and pool[slot2].light_energy < 0.05:
				_pool_fixture[slot2] = w
				var fx: Dictionary = fixtures[w]
				pool[slot2].position = fx["position"]
				pool[slot2].light_color = fx["color"]
				pool[slot2].omni_range = fx["range"]
				break


## Fades the pool lights toward their targets.
func fade(delta: float) -> void:
	for slot: int in pool.size():
		var goal: float = 0.0
		var k: int = _pool_fixture[slot]
		if k >= 0:
			goal = float(fixtures[k]["energy"]) * get_lamp_factor(fixtures[k]["zone"])
		var light: OmniLight3D = pool[slot]
		light.light_energy = move_toward(light.light_energy, goal, FADE_PER_S * delta)
		light.visible = light.light_energy > 0.01


## Number of real lights that shine now (tests: at most POOL_SIZE).
func get_lit_count() -> int:
	var n: int = 0
	for light: OmniLight3D in pool:
		if light.visible:
			n += 1
	return n
