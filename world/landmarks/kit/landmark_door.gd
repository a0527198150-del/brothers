class_name LandmarkDoor
extends Node3D
## A working door of a landmark. Origin = middle of the opening on the floor, local X along the wall, +Z = the
## side the door was described from. E opens and closes it; people who walk up to an unlocked door open it too.
## Locked: E uses, in this order, the key ([member key_flag] is set), the lock-picking kit (hold) or the ram (hold)
## when the officer owns them; without any of them the prompt says "locked". A mission may take over the lock
## (mini-game, Rafi): connect [signal lock_used] and set [member lock_handler] = true, then call unlock() / breach().

signal opened()
signal closed()
## Somebody pressed E on the locked door while [member lock_handler] is on (method: key / pick / breach / none).
signal lock_used(actor: Node, method: StringName)
## The lock was opened (key / pick / mission) or broken (breach).
signal unlocked(method: StringName)
signal breached()
## Any change of open / locked / broken (saved by the landmark).
signal state_changed(door: LandmarkDoor)

enum Kind { HINGED, DOUBLE, SLIDING, ROLLER, VAULT }

const GROUP: StringName = &"landmark_doors"
const PROMPT_OPEN: String = "LM_DOOR_OPEN"
const PROMPT_CLOSE: String = "LM_DOOR_CLOSE"
const PROMPT_LOCKED: String = "LM_DOOR_LOCKED"
const PROMPT_KEY: String = "LM_DOOR_USE_KEY"
const PROMPT_PICK: String = "LM_DOOR_PICK"
const PROMPT_BREACH: String = "LM_DOOR_BREACH"
const PROMPT_ROLL_UP: String = "LM_DOOR_ROLL_UP"
const PROMPT_ROLL_DOWN: String = "LM_DOOR_ROLL_DOWN"
const METHOD_KEY: StringName = &"key"
const METHOD_PICK: StringName = &"pick"
const METHOD_BREACH: StringName = &"breach"
const METHOD_NONE: StringName = &"none"
const ITEM_LOCKPICKS: StringName = &"lockpick_kit"
const ITEM_RAM: StringName = &"battering_ram"
const PICK_HOLD_S: float = 4.0
const BREACH_HOLD_S: float = 1.5
const OPEN_ANGLE: float = 1.75
const BROKEN_ANGLE: float = 2.1
const LEAF_T: float = 0.05
const RANGE_M: float = 1.9
const NPC_RANGE_M: float = 1.25
const NPC_CLOSE_AFTER_S: float = 4.0
## Seconds for a full swing by kind.
const SWING_S: Array[float] = [0.55, 0.65, 0.8, 1.8, 4.5]
const SOUNDS: Dictionary = {
	Kind.HINGED: "res://audio/sfx/door_wood.wav", Kind.DOUBLE: "res://audio/sfx/door_wood.wav",
	Kind.SLIDING: "res://audio/sfx/door_slide.wav", Kind.ROLLER: "res://audio/sfx/door_roller.wav",
	Kind.VAULT: "res://audio/sfx/door_vault.wav"}
const SOUND_METAL: String = "res://audio/sfx/door_metal.wav"
const SOUND_BREACH: String = "res://audio/sfx/door_breach.wav"
const SOUND_LOCK: String = "res://audio/sfx/door_lock.wav"
const SOUND_MAX_M: float = 28.0

var door_id: StringName = &""
var kind: Kind = Kind.HINGED
var width: float = 1.1
var height: float = 2.1
## Look of the leaf: wood, wood_dark, wood_white, metal, metal_green, glass, bars, mesh, roller, vault.
var style: StringName = &"wood"
var locked: bool = false
var pickable: bool = true
var breachable: bool = true
var broken: bool = false
## GameState flag (true = the officer has the key).
var key_flag: StringName = &""
## Text key shown instead of "locked" (e.g. "the shop is closed").
var locked_prompt: String = PROMPT_LOCKED
## true = E on the locked door only emits [signal lock_used].
var lock_handler: bool = false
## Unlocked doors open for walking people (partners, suspects) and close behind them.
var opens_for_people: bool = true
## A door that can't be used by anybody (painted shut, part of a closed wing): no prompt.
var usable: bool = true
var interactable: Interactable
## Leaf meshes that still need the landmark's materials (InteriorKit dresses them).
var meshes: Array[MeshInstance3D] = []
## 0 = shut, 1 = open; the leaves follow it.
var open_ratio: float = 0.0

var _target: float = 0.0
var _side: float = 1.0
var _leaves: Array[AnimatableBody3D] = []
var _npc_opened: bool = false
var _npc_clear_s: float = 0.0
var _player: AudioStreamPlayer3D = null
var _mesh_done: bool = false


func _init() -> void:
	set_physics_process(false)


## Makes the leaves (called by InteriorKit before the door enters the tree; may run on a worker thread).
## [param outside]: +1 / -1 = the local side (+Z / -Z) that is out of doors, in daylight.
func build(zone: int, floor_y: float, outside: float = 0.0) -> void:
	if _mesh_done:
		return
	_mesh_done = true
	var leaves: int = 2 if kind == Kind.DOUBLE or (kind == Kind.SLIDING and width > 1.6) else 1
	var leaf_w: float = width / float(leaves)
	for k: int in leaves:
		var leaf: AnimatableBody3D = AnimatableBody3D.new()
		leaf.name = "Leaf%d" % k
		leaf.sync_to_physics = false
		leaf.collision_layer = Constants.PHYSICS_LAYER_VEHICLES if style in [&"bars", &"mesh", &"glass"] else Constants.PHYSICS_LAYER_WORLD
		leaf.collision_mask = 0
		# Leaf frame: x from the hinge toward the middle of the opening.
		var flip: bool = k == 1
		leaf.position = Vector3(width * 0.5 if flip else -width * 0.5, 0.0, 0.0)
		leaf.rotation.y = PI if flip else 0.0
		var im: InteriorMesh = InteriorMesh.new()
		im.zone = zone
		im.floor_y = 0.0
		_build_leaf(im, leaf_w)
		if outside != 0.0:
			im.set_zone_of_faces(Vector3(0.0, 0.0, outside * (-1.0 if flip else 1.0)), 0)
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.name = "Mesh"
		mi.mesh = im.build_bare()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 60.0 if kind == Kind.ROLLER else 40.0
		meshes.append(mi)
		leaf.add_child(mi)
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = Vector3(leaf_w - 0.02, height - 0.02, 0.3 if kind == Kind.VAULT else 0.08)
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.name = "Shape"
		cs.shape = shape
		cs.position = Vector3(leaf_w * 0.5, height * 0.5, 0.0)
		leaf.add_child(cs)
		add_child(leaf)
		_leaves.append(leaf)
	interactable = Interactable.new()
	interactable.name = "Use"
	interactable.kind = Interactable.KIND_DOOR
	interactable.range_m = maxf(RANGE_M, width * 0.5 + 1.1)
	interactable.position = Vector3(0.0, 1.0, 0.0)
	interactable.target = self
	add_child(interactable)
	interactable.interaction_completed.connect(use)


func _ready() -> void:
	add_to_group(GROUP)
	refresh_prompt()


## A door that belongs to a part which is not there yet (InteriorKit sets): hidden, no collision, nothing to press.
func set_present(present: bool) -> void:
	visible = present
	usable = present
	for leaf: AnimatableBody3D in _leaves:
		if present:
			leaf.collision_layer = Constants.PHYSICS_LAYER_VEHICLES if style in [&"bars", &"mesh", &"glass"] else Constants.PHYSICS_LAYER_WORLD
		else:
			leaf.collision_layer = 0
	refresh_prompt()


## Local floor points right in front (+Z) and behind (-Z) the door (tests, AI waypoints).
func get_side_point(front: bool, distance: float = 0.8) -> Vector3:
	return global_transform * Vector3(0.0, 0.0, distance if front else -distance)


func is_open() -> bool:
	return _target > 0.5


func is_moving() -> bool:
	return is_physics_processing()


## E on the door by [param actor].
func use(actor: Node) -> void:
	if not usable:
		return
	if locked and not is_open():
		var method: StringName = get_unlock_method()
		if lock_handler:
			lock_used.emit(actor, method)
			return
		match method:
			METHOD_KEY, METHOD_PICK:
				unlock(method)
				open(actor)
			METHOD_BREACH:
				breach(actor)
			_:
				lock_used.emit(actor, method)
				_play(SOUND_LOCK)
		return
	if is_open():
		close()
	else:
		open(actor)


## How the officer could open the lock now (METHOD_NONE = he can't).
func get_unlock_method() -> StringName:
	if key_flag != &"" and bool(KitServices.get_flag(key_flag)):
		return METHOD_KEY
	if pickable and KitServices.owns(ITEM_LOCKPICKS):
		return METHOD_PICK
	if breachable and KitServices.owns(ITEM_RAM):
		return METHOD_BREACH
	return METHOD_NONE


## Opens (a locked door too: missions, tests). Swings away from [param actor].
func open(actor: Node = null) -> void:
	if is_open():
		return
	if actor is Node3D and is_inside_tree():
		_side = 1.0 if to_local((actor as Node3D).global_position).z > 0.0 else -1.0
	_set_target(1.0)
	opened.emit()


func close() -> void:
	if not is_open() or broken:
		return
	_set_target(0.0)
	closed.emit()


## At once, without sound or animation (restoring a saved state, tests).
func set_open_immediate(value: bool) -> void:
	_target = 1.0 if value else 0.0
	open_ratio = _target
	set_physics_process(false)
	_apply()
	refresh_prompt()


func set_locked(value: bool) -> void:
	if locked == value:
		return
	locked = value
	refresh_prompt()
	state_changed.emit(self)


## Opens the lock without opening the door.
func unlock(method: StringName = METHOD_KEY) -> void:
	if not locked:
		return
	locked = false
	_play(SOUND_LOCK)
	unlocked.emit(method)
	refresh_prompt()
	state_changed.emit(self)


## Breaks the door in: it flies open and never closes again.
func breach(actor: Node = null) -> void:
	if broken:
		return
	locked = false
	broken = true
	if actor is Node3D and is_inside_tree():
		_side = 1.0 if to_local((actor as Node3D).global_position).z > 0.0 else -1.0
	_target = 1.0
	open_ratio = 0.7
	_apply()
	set_physics_process(true)
	_play(SOUND_BREACH, 4.0)
	unlocked.emit(METHOD_BREACH)
	breached.emit()
	refresh_prompt()
	state_changed.emit(self)


## State as a word: "open", "closed", "locked", "broken".
func get_state() -> String:
	if broken:
		return "broken"
	if is_open():
		return "open"
	return "locked" if locked else "closed"


## Restores a word of get_state() at once.
func apply_state(state: String) -> void:
	match state:
		"broken":
			locked = false
			broken = true
			set_open_immediate(true)
		"open":
			locked = false
			set_open_immediate(true)
		"locked":
			locked = true
			set_open_immediate(false)
		"closed":
			locked = false
			set_open_immediate(false)


## Prompt and hold time for the present state (also called every second near the player: he may have bought a tool).
func refresh_prompt() -> void:
	if interactable == null:
		return
	interactable.enabled = usable and not broken
	interactable.hold_seconds = 0.0
	var rolls: bool = kind == Kind.ROLLER
	if is_open():
		interactable.prompt_key = PROMPT_ROLL_DOWN if rolls else PROMPT_CLOSE
	elif not locked:
		interactable.prompt_key = PROMPT_ROLL_UP if rolls else PROMPT_OPEN
	else:
		interactable.prompt_key = locked_prompt
		if not is_inside_tree():
			return
		match get_unlock_method():
			METHOD_KEY:
				interactable.prompt_key = PROMPT_KEY
			METHOD_PICK:
				interactable.prompt_key = PROMPT_PICK
				interactable.hold_seconds = 0.0 if lock_handler else PICK_HOLD_S
			METHOD_BREACH:
				interactable.prompt_key = PROMPT_BREACH
				interactable.hold_seconds = 0.0 if lock_handler else BREACH_HOLD_S


## Called by LandmarkRuntime a few times a second while the player is near: opens for people who walk up to it.
func tick_people(space: PhysicsDirectSpaceState3D, delta: float) -> void:
	if not opens_for_people or not usable or broken or (locked and not is_open()):
		return
	if is_open() and not _npc_opened:
		return
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var shape: CylinderShape3D = CylinderShape3D.new()
	shape.radius = maxf(NPC_RANGE_M, width * 0.5 + 0.4)
	shape.height = 1.6
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, global_transform * Vector3(0.0, 1.0, 0.0))
	query.collision_mask = Constants.PHYSICS_LAYER_CHARACTERS
	var walker: Node3D = null
	for hit: Dictionary in space.intersect_shape(query, 8):
		var who: Node3D = hit.get("collider") as Node3D
		if who == null or KitServices.is_player(who):
			continue
		walker = who
		break
	if walker != null:
		_npc_clear_s = 0.0
		if not is_open():
			_npc_opened = true
			open(walker)
	elif _npc_opened and is_open():
		_npc_clear_s += delta
		if _npc_clear_s >= NPC_CLOSE_AFTER_S:
			_npc_opened = false
			close()


func _set_target(value: float) -> void:
	_target = value
	set_physics_process(true)
	var path: String = SOUNDS[kind]
	if kind <= Kind.DOUBLE and String(style).begins_with("metal") or style in [&"bars", &"mesh"]:
		path = SOUND_METAL
	_play(path)
	refresh_prompt()
	state_changed.emit(self)


func _physics_process(delta: float) -> void:
	var duration: float = SWING_S[kind] * (0.35 if broken else 1.0)
	open_ratio = move_toward(open_ratio, _target, delta / duration)
	_apply()
	if is_equal_approx(open_ratio, _target):
		set_physics_process(false)


func _apply() -> void:
	var eased: float = open_ratio * open_ratio * (3.0 - 2.0 * open_ratio)
	for k: int in _leaves.size():
		var leaf: AnimatableBody3D = _leaves[k]
		var base_yaw: float = PI if k == 1 else 0.0
		var base_x: float = width * 0.5 if k == 1 else -width * 0.5
		match kind:
			Kind.HINGED, Kind.DOUBLE, Kind.VAULT:
				var angle: float = (BROKEN_ANGLE if broken else OPEN_ANGLE) * eased * _side
				leaf.rotation = Vector3(0.0, base_yaw + (angle if k == 0 else -angle), 0.06 * eased if broken else 0.0)
			Kind.SLIDING:
				var leaf_w: float = width / float(_leaves.size())
				leaf.position.x = base_x + (-1.0 if k == 0 else 1.0) * (leaf_w - 0.06) * eased
			Kind.ROLLER:
				# The curtain rolls up: the picture shrinks to the drum, the solid part rides up out of the way.
				var mi: Node3D = leaf.get_child(0) as Node3D
				var left: float = maxf(1.0 - eased, 0.04)
				mi.scale.y = left
				mi.position.y = height * (1.0 - left)
				(leaf.get_child(1) as Node3D).position.y = height * (0.5 + eased)
	if broken and kind != Kind.ROLLER:
		for leaf2: AnimatableBody3D in _leaves:
			leaf2.collision_layer = 0


func _play(path: String, volume_db: float = 0.0) -> void:
	if not is_inside_tree() or not ResourceLoader.exists(path) or DisplayServer.get_name() == "headless":
		return
	if _player == null:
		_player = AudioStreamPlayer3D.new()
		_player.bus = Constants.BUS_SFX
		_player.max_distance = SOUND_MAX_M
		_player.position.y = 1.0
		add_child(_player)
	_player.stream = load(path) as AudioStream
	_player.volume_db = volume_db
	_player.pitch_scale = 0.95 + 0.1 * fposmod(global_position.x * 1.7 + global_position.z, 1.0)
	_player.play()


# --- Leaf looks --------------------------------------------------------------------------------------------

func _b(im: InteriorMesh, key: StringName, center: Vector3, size: Vector3, color: Color = Color.WHITE) -> void:
	im.add_box(key, Transform3D(Basis.IDENTITY, center), size, color, false)


func _build_leaf(im: InteriorMesh, w: float) -> void:
	var h: float = height
	var gap: float = 0.012
	var c: Vector3 = Vector3(w * 0.5, h * 0.5, 0.0)
	match style:
		&"roller":
			_b(im, &"in_shutter", c, Vector3(w, h, 0.05), Color(0.95, 0.93, 0.9))
			_b(im, &"in_metal", Vector3(w * 0.5, 0.05, 0.0), Vector3(w, 0.1, 0.08), Color(0.32, 0.32, 0.33))
			_b(im, &"in_metal", Vector3(w * 0.5, 0.45, 0.045), Vector3(0.3, 0.04, 0.04), Color(0.2, 0.2, 0.2))
			_b(im, &"in_metal", Vector3(w * 0.5, 0.45, -0.045), Vector3(0.3, 0.04, 0.04), Color(0.2, 0.2, 0.2))
		&"bars", &"mesh":
			var tube: Color = Color(0.13, 0.13, 0.14) if style == &"bars" else Color(0.5, 0.52, 0.53)
			for x: float in [0.03, w - 0.03]:
				_b(im, &"in_metal", Vector3(x, h * 0.5, 0.0), Vector3(0.05, h, 0.05), tube)
			for y: float in [0.05, h * 0.5, h - 0.03]:
				_b(im, &"in_metal", Vector3(w * 0.5, y, 0.0), Vector3(w, 0.05, 0.05), tube)
			if style == &"bars":
				var n: int = maxi(2, int(w / 0.13))
				for k: int in range(1, n):
					_b(im, &"in_metal", Vector3(w * float(k) / float(n), h * 0.5, 0.0), Vector3(0.024, h, 0.024), tube)
				_b(im, &"in_metal", Vector3(w - 0.09, 1.05, 0.0), Vector3(0.16, 0.22, 0.07), Color(0.35, 0.35, 0.36))
			else:
				_mesh_wires(im, w, h, tube)
		&"vault":
			_b(im, &"in_metal", c, Vector3(w - gap, h - gap, 0.26), Color(0.62, 0.64, 0.66))
			for sz: float in [-1.0, 1.0]:
				_b(im, &"in_metal", c + Vector3(0.0, 0.0, sz * 0.14), Vector3(w * 0.82, h * 0.86, 0.04), Color(0.5, 0.52, 0.55))
				for spoke: int in 3:
					var b: Basis = Basis(Vector3.BACK, PI * float(spoke) / 3.0)
					im.add_box(&"in_metal", Transform3D(b, c + Vector3(0.0, 0.0, sz * 0.22)), Vector3(0.62, 0.04, 0.04), Color(0.78, 0.72, 0.5), false)
				im.add_cylinder(&"in_metal", c + Vector3(0.0, 0.0, sz * 0.15), 0.09, 0.07, 0.09, 12, Basis(Vector3.RIGHT, sz * PI * 0.5), Color(0.75, 0.7, 0.5))
			for y: float in [0.35, 0.8, 1.25, 1.7]:
				if y < h - 0.2:
					im.add_cylinder(&"in_metal", Vector3(w - 0.02, y, 0.0), 0.04, 0.04, 0.08, 8, Basis(Vector3.BACK, -PI * 0.5), Color(0.8, 0.8, 0.82))
		&"glass":
			var frame: Color = Color(0.16, 0.17, 0.17)
			for x: float in [0.05, w - 0.05]:
				_b(im, &"in_metal", Vector3(x, h * 0.5, 0.0), Vector3(0.09, h - gap, LEAF_T), frame)
			_b(im, &"in_metal", Vector3(w * 0.5, 0.13, 0.0), Vector3(w - gap, 0.25, LEAF_T), frame)
			_b(im, &"in_metal", Vector3(w * 0.5, h - 0.07, 0.0), Vector3(w - gap, 0.12, LEAF_T), frame)
			im.add_quad_auto(&"in_glass", Vector3(0.09, 0.25, 0.0), Vector3(w - 0.09, 0.25, 0.0), Vector3(w - 0.09, h - 0.12, 0.0),
					Vector3(0.09, h - 0.12, 0.0), Vector3.BACK)
			for sz: float in [-1.0, 1.0]:
				_b(im, &"in_metal", Vector3(w - 0.13, 1.05, sz * 0.06), Vector3(0.035, 0.4, 0.035), Color(0.75, 0.75, 0.74))
		_:
			_solid_leaf(im, w, h, gap)


func _solid_leaf(im: InteriorMesh, w: float, h: float, gap: float) -> void:
	var metal: bool = String(style).begins_with("metal")
	var key: StringName = &"in_metal" if metal else &"in_wood"
	var tint: Color = Color(0.45, 0.29, 0.16)
	match style:
		&"wood_dark":
			tint = Color(0.25, 0.14, 0.08)
		&"wood_white":
			key = &"in_solid"
			tint = Color(0.78, 0.77, 0.72)
		&"wood_green":
			key = &"in_solid"
			tint = Color(0.17, 0.3, 0.24)
		&"metal":
			tint = Color(0.43, 0.45, 0.47)
		&"metal_green":
			tint = Color(0.2, 0.32, 0.27)
		&"metal_red":
			tint = Color(0.45, 0.13, 0.1)
		&"metal_rust":
			key = &"in_rust"
			tint = Color(0.42, 0.27, 0.19)
	_b(im, key, Vector3(w * 0.5, h * 0.5, 0.0), Vector3(w - gap, h - gap, LEAF_T), tint)
	for sz: float in [-1.0, 1.0]:
		var z: float = sz * (LEAF_T * 0.5 + 0.004)
		if metal:
			# Push bar and kick plate.
			_b(im, &"in_metal", Vector3(w * 0.5, 0.16, z), Vector3(w * 0.88, 0.24, 0.008), tint.lightened(0.15))
			if width > 0.95 and style != &"metal_rust":
				_b(im, &"in_metal", Vector3(w * 0.52, 1.02, z + sz * 0.035), Vector3(w * 0.78, 0.05, 0.05), Color(0.62, 0.62, 0.6))
		else:
			# Two panels with a raised frame.
			for r: Vector2 in [Vector2(0.18, 0.95), Vector2(1.1, h - 0.16)]:
				_b(im, key, Vector3(w * 0.5, (r.x + r.y) * 0.5, z), Vector3(w * 0.68, r.y - r.x, 0.008), tint.darkened(0.16))
				_b(im, key, Vector3(w * 0.5, (r.x + r.y) * 0.5, z + sz * 0.004), Vector3(w * 0.68 - 0.09, r.y - r.x - 0.09, 0.012), tint.lightened(0.04))
		# Handle and lock plate.
		_b(im, &"in_metal", Vector3(w - 0.08, 1.02, z), Vector3(0.05, 0.2, 0.012), Color(0.7, 0.64, 0.45) if not metal else Color(0.6, 0.6, 0.6))
		_b(im, &"in_metal", Vector3(w - 0.12, 1.05, z + sz * 0.04), Vector3(0.12, 0.022, 0.022), Color(0.75, 0.69, 0.5) if not metal else Color(0.65, 0.65, 0.65))
	for y: float in [0.25, h - 0.3]:
		_b(im, &"in_metal", Vector3(0.012, y, 0.0), Vector3(0.024, 0.11, LEAF_T + 0.02), Color(0.5, 0.47, 0.38))


## Diamond wire mesh drawn with thin diagonal strips.
static func _mesh_wires(im: InteriorMesh, w: float, h: float, tint: Color) -> void:
	var step: float = 0.22
	var k: float = -h
	while k < w:
		for dir: float in [1.0, -1.0]:
			# Line x = k + t, y = t (or mirrored), clipped to the frame.
			var t0: float = maxf(0.0, -k)
			var t1: float = minf(h, w - k)
			if t1 - t0 > 0.03:
				var a: Vector2 = Vector2(k + t0, t0)
				var b: Vector2 = Vector2(k + t1, t1)
				if dir < 0.0:
					a.x = w - a.x
					b.x = w - b.x
				var mid: Vector2 = (a + b) * 0.5
				var len: float = a.distance_to(b)
				var ang: float = (b - a).angle()
				im.add_box(&"in_metal", Transform3D(Basis(Vector3.BACK, ang), Vector3(mid.x, mid.y, 0.0)), Vector3(len, 0.008, 0.008), tint, true)
		k += step
