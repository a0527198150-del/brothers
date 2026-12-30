class_name StreetLooks
extends RefCounted
## The people one meets in each district (men and boys only): a fixed set of looks per district - workers in overalls,
## businessmen in suits, sailors, fishermen, traders, old men, farmers - whose meshes are shared by everybody in the
## street. A new mesh takes some milliseconds, so prepare() builds the set of a district on a worker thread.

enum Kind { CASUAL, WORKER, BUSINESS, SAILOR, FISHERMAN, TRADER, OLD_MAN, FARMER, COURIER }

const MEN_PER_DISTRICT: int = 11
const BOYS: int = 6
## Kinds per district (CityPlan order).
const DISTRICT_KINDS: Array[Array] = [
	[Kind.CASUAL, Kind.CASUAL, Kind.WORKER, Kind.CASUAL, Kind.OLD_MAN, Kind.TRADER, Kind.CASUAL, Kind.WORKER, Kind.COURIER, Kind.CASUAL, Kind.OLD_MAN],
	[Kind.TRADER, Kind.TRADER, Kind.CASUAL, Kind.OLD_MAN, Kind.TRADER, Kind.CASUAL, Kind.FISHERMAN, Kind.CASUAL, Kind.OLD_MAN, Kind.WORKER, Kind.CASUAL],
	[Kind.WORKER, Kind.WORKER, Kind.WORKER, Kind.CASUAL, Kind.WORKER, Kind.WORKER, Kind.CASUAL, Kind.WORKER, Kind.OLD_MAN, Kind.WORKER, Kind.CASUAL],
	[Kind.SAILOR, Kind.FISHERMAN, Kind.WORKER, Kind.SAILOR, Kind.WORKER, Kind.FISHERMAN, Kind.CASUAL, Kind.SAILOR, Kind.WORKER, Kind.OLD_MAN, Kind.CASUAL],
	[Kind.BUSINESS, Kind.BUSINESS, Kind.CASUAL, Kind.BUSINESS, Kind.COURIER, Kind.BUSINESS, Kind.CASUAL, Kind.BUSINESS, Kind.OLD_MAN, Kind.BUSINESS, Kind.CASUAL],
	[Kind.BUSINESS, Kind.CASUAL, Kind.OLD_MAN, Kind.BUSINESS, Kind.CASUAL, Kind.WORKER, Kind.BUSINESS, Kind.CASUAL, Kind.OLD_MAN, Kind.CASUAL, Kind.BUSINESS],
	[Kind.FARMER, Kind.FARMER, Kind.WORKER, Kind.FARMER, Kind.OLD_MAN, Kind.CASUAL, Kind.FARMER, Kind.WORKER, Kind.CASUAL, Kind.FARMER, Kind.CASUAL]]
const OVERALLS: Array[Color] = [Color(0.16, 0.24, 0.42), Color(0.3, 0.33, 0.34), Color(0.5, 0.3, 0.1), Color(0.2, 0.3, 0.24)]
const SUITS: Array[Color] = [Color(0.09, 0.1, 0.13), Color(0.13, 0.15, 0.22), Color(0.24, 0.24, 0.26), Color(0.2, 0.17, 0.14)]
const HELMETS: Array[Color] = [Color(0.92, 0.72, 0.1), Color(0.85, 0.85, 0.82), Color(0.85, 0.35, 0.08)]
const GREY_HAIR: Color = Color(0.62, 0.62, 0.63)

static var _men: Dictionary[int, Array] = {}
static var _boys: Array[HumanLook] = []
static var _task: int = -1
static var _queue: Array[HumanLook] = []
static var _building: HumanLook = null
static var _built: ArrayMesh = null


## The men of [param district].
static func men(district: int) -> Array[HumanLook]:
	if not _men.has(district):
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 7100 + district * 31
		var list: Array[HumanLook] = []
		var kinds: Array = DISTRICT_KINDS[clampi(district, 0, DISTRICT_KINDS.size() - 1)]
		for k: int in MEN_PER_DISTRICT:
			list.append(make(int(kinds[k % kinds.size()]), rng))
		_men[district] = list
	return _men[district]


## The boys of the city.
static func boys() -> Array[HumanLook]:
	if _boys.is_empty():
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 7999
		for k: int in BOYS:
			_boys.append(HumanLook.random_boy(rng))
	return _boys


## A man of [param kind].
static func make(kind: int, rng: RandomNumberGenerator) -> HumanLook:
	var l: HumanLook = HumanLook.random_civilian(rng)
	match kind:
		Kind.WORKER:
			l.shirt_color = OVERALLS[rng.randi() % OVERALLS.size()]
			l.pants_color = l.shirt_color.darkened(0.12)
			l.long_sleeves = true
			l.has_jacket = false
			l.hat = HumanLook.Hat.BALL_CAP if rng.randf() < 0.7 else HumanLook.Hat.NONE
			l.hat_color = HELMETS[rng.randi() % HELMETS.size()]
			l.shoes_color = Color(0.2, 0.15, 0.1)
		Kind.BUSINESS:
			l.has_jacket = true
			l.jacket_color = SUITS[rng.randi() % SUITS.size()]
			l.pants_color = l.jacket_color
			l.shirt_color = Color(0.88, 0.89, 0.9)
			l.long_sleeves = true
			l.hat = HumanLook.Hat.NONE
			l.shoes_color = HumanLook.SHOE_BLACK
		Kind.SAILOR:
			l.shirt_color = Color(0.1, 0.13, 0.24)
			l.pants_color = Color(0.12, 0.13, 0.17)
			l.long_sleeves = true
			l.has_jacket = rng.randf() < 0.4
			l.jacket_color = Color(0.09, 0.11, 0.18)
			l.hat = HumanLook.Hat.KNIT_CAP
			l.hat_color = Color(0.1, 0.12, 0.2) if rng.randf() < 0.6 else Color(0.5, 0.12, 0.1)
			l.beard = HumanLook.Beard.SHORT if rng.randf() < 0.6 else HumanLook.Beard.STUBBLE
		Kind.FISHERMAN:
			l.has_jacket = true
			l.jacket_color = Color(0.72, 0.56, 0.12) if rng.randf() < 0.6 else Color(0.24, 0.32, 0.22)
			l.pants_color = Color(0.2, 0.24, 0.2)
			l.hat = HumanLook.Hat.KNIT_CAP
			l.hat_color = Color(0.24, 0.24, 0.26)
			l.shoes_color = Color(0.12, 0.16, 0.12)
		Kind.TRADER:
			l.long_sleeves = false
			l.has_jacket = false
			l.shirt_color = [Color(0.8, 0.76, 0.66), Color(0.5, 0.16, 0.12), Color(0.2, 0.36, 0.3), Color(0.74, 0.5, 0.2)][rng.randi() % 4]
			l.hat = HumanLook.Hat.FLAT_CAP if rng.randf() < 0.6 else HumanLook.Hat.NONE
			l.build = rng.randf_range(0.5, 1.0)
		Kind.OLD_MAN:
			l.hair_color = GREY_HAIR
			l.beard = HumanLook.Beard.SHORT if rng.randf() < 0.5 else HumanLook.Beard.MUSTACHE
			l.has_jacket = true
			l.jacket_color = [Color(0.3, 0.24, 0.17), Color(0.3, 0.31, 0.33), Color(0.2, 0.24, 0.2)][rng.randi() % 3]
			l.hat = HumanLook.Hat.FLAT_CAP
			l.hat_color = l.jacket_color.darkened(0.2)
			l.height_m = rng.randf_range(HumanLook.ADULT_HEIGHT_MIN_M, 1.74)
		Kind.FARMER:
			l.shirt_color = [Color(0.5, 0.14, 0.12), Color(0.2, 0.32, 0.5), Color(0.36, 0.4, 0.24)][rng.randi() % 3]
			l.pants_color = Color(0.18, 0.24, 0.36)
			l.long_sleeves = true
			l.has_jacket = false
			l.hat = HumanLook.Hat.BALL_CAP
			l.hat_color = Color(0.3, 0.36, 0.2) if rng.randf() < 0.5 else Color(0.6, 0.52, 0.34)
			l.shoes_color = Color(0.24, 0.17, 0.1)
		Kind.COURIER:
			l.shirt_color = Color(0.82, 0.42, 0.08)
			l.pants_color = Color(0.14, 0.14, 0.16)
			l.long_sleeves = false
			l.has_jacket = false
			l.hat = HumanLook.Hat.BALL_CAP
			l.hat_color = Color(0.82, 0.42, 0.08)
	return l


## Builds the meshes of [param district] (and the boys) that are still missing, one after the other on a worker thread.
## Call it again every now and then (it hands finished meshes over); true when everything is ready.
static func prepare(district: int) -> bool:
	if _queue.is_empty() and _building == null:
		for l: HumanLook in men(district) + boys():
			if not HumanMeshBuilder._mesh_cache.has(l.get_signature()):
				_queue.append(l)
	if _building != null:
		if _task >= 0:
			if not WorkerThreadPool.is_task_completed(_task):
				return false
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1
		var key: String = _building.get_signature()
		if not HumanMeshBuilder._mesh_cache.has(key):
			HumanMeshBuilder._mesh_cache[key] = _built
		_building = null
		_built = null
	if _queue.is_empty():
		return true
	HumanMeshBuilder.get_matte_material()
	HumanMeshBuilder.get_metal_material()
	_building = _queue.pop_back()
	if DisplayServer.get_name() == "headless":
		# Without a screen Godot's stand-in renderer cannot take meshes from other threads.
		_build_one()
	else:
		_task = WorkerThreadPool.add_task(_build_one, false, "people look")
	return false


static func _build_one() -> void:
	var b: HumanMeshBuilder = HumanMeshBuilder.new()
	b._setup(_building)
	_built = b._build()


## Waits for the worker (before the game closes; tests).
static func finish() -> void:
	if _building != null and _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	_building = null
	_built = null
	_queue.clear()


static func clear_cache() -> void:
	finish()
	_men.clear()
	_boys.clear()


## Whether the meshes of [param district]'s men are ready.
static func is_ready(district: int) -> bool:
	for l: HumanLook in men(district):
		if not HumanMeshBuilder._mesh_cache.has(l.get_signature()):
			return false
	return true
