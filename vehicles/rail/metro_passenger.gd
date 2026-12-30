class_name MetroPassenger
extends StaticBody3D
## A passenger of the red line (men; boys only with the crowd by day): sits, or stands and holds a pole. A standing one
## is in the way in a full car; asked politely ("excuse me, police", E) he steps aside to the wall and lets pass,
## and one of them points where the suspect ran. Child of the metro car, so he rides by himself.

const RADIUS: float = 0.27
const STEP_ASIDE_S: float = 0.65
const STAY_ASIDE_S: float = 9.0
const WALK_MPS: float = 1.25
const VIEW_M: float = 60.0

var model: HumanModel = null
var seated: bool = false
var is_boy: bool = false
var variant: int = 0
## Place in the car's frame where he stands, and where he goes when asked.
var home: Vector3 = Vector3.ZERO
var home_yaw: float = 0.0
var aside: Vector3 = Vector3.ZERO
var aside_yaw: float = 0.0
var is_aside: bool = false
var shape: CollisionShape3D = null
var _tween: Tween = null


static func create(look: HumanLook, sits: bool, at: Vector3, yaw: float, number: int, boy: bool = false) -> MetroPassenger:
	var p: MetroPassenger = MetroPassenger.new()
	p.name = "Passenger%d" % number
	p.seated = sits
	p.home = at
	p.home_yaw = yaw
	p.variant = number
	p.is_boy = boy
	p.position = at
	p.rotation.y = yaw
	p.collision_layer = RideFrame.LAYER_INTERIOR
	p.collision_mask = 0
	p.model = HumanModel.new()
	p.model.look = look
	p.add_child(p.model)
	return p


func _ready() -> void:
	if is_boy:
		# Nobody can shoot past a boy: the line-of-fire check knows this group.
		add_to_group(&"kids")
	if not seated:
		shape = CollisionShape3D.new()
		var capsule: CapsuleShape3D = CapsuleShape3D.new()
		capsule.radius = RADIUS
		capsule.height = 1.7
		shape.shape = capsule
		shape.position.y = 0.86
		add_child(shape)
	# Many people in a small space: no shadows of their own, gone at a distance.
	model.mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.mesh_instance.visibility_range_end = VIEW_M
	_rest()


func _rest() -> void:
	if seated:
		PersonPose.sit(model, MetroCarBuilder.SEAT_Y, variant)
	else:
		PersonPose.hold_pole(model, variant)


## Steps out of the way; comes back after a while.
func step_aside() -> void:
	if seated or is_aside:
		return
	is_aside = true
	shape.disabled = true
	_walk([aside], aside_yaw, STEP_ASIDE_S)
	_tween.tween_callback(_rest)
	_tween.tween_interval(STAY_ASIDE_S)
	_tween.tween_callback(_step_back)


func _step_back() -> void:
	_walk([home], home_yaw, STEP_ASIDE_S)
	_tween.tween_callback(func() -> void:
		is_aside = false
		shape.disabled = false
		_rest())


## Turns to [param toward] (car frame) and points that way for a few seconds.
func point_to(toward: Vector3) -> void:
	var d: Vector3 = toward - position
	if _tween != null:
		_tween.kill()
	is_aside = not seated
	if shape != null:
		shape.disabled = true
	_tween = create_tween()
	if not seated:
		_tween.tween_property(self, ^"position", aside, STEP_ASIDE_S)
	else:
		# He leans out of the bench: stands up in front of it.
		_tween.tween_property(self, ^"position", position + basis * Vector3(0.0, 0.0, -0.32), 0.4)
	_tween.parallel().tween_method(func(yaw: float) -> void: rotation.y = yaw, rotation.y, rotation.y + wrapf(atan2(-d.x, -d.z) - rotation.y, -PI, PI), 0.5)
	_tween.tween_callback(func() -> void: PersonPose.point(model))
	_tween.tween_interval(4.0)
	_tween.tween_callback(func() -> void:
		position = home if seated else aside
		rotation.y = home_yaw
		if seated:
			_rest()
		else:
			_step_back())


## Walks along [param points] (parent's frame) and then calls [param done] (boarding, getting off).
func walk_path(points: Array[Vector3], yaw_at_end: float, done: Callable = Callable()) -> void:
	if shape != null:
		shape.disabled = true
	var length: float = position.distance_to(points[0])
	for i: int in points.size() - 1:
		length += points[i].distance_to(points[i + 1])
	_walk(points, yaw_at_end, maxf(length / WALK_MPS, 0.2))
	_tween.tween_callback(func() -> void:
		if shape != null:
			shape.disabled = false
		_rest()
		if done.is_valid():
			done.call())


func _walk(points: Array[Vector3], yaw_at_end: float, seconds: float) -> void:
	if _tween != null:
		_tween.kill()
	PersonPose.release(model)
	var length: float = 0.0
	var from: Vector3 = position
	for p: Vector3 in points:
		length += from.distance_to(p)
		from = p
	model.move_speed = length / maxf(seconds, 0.01)
	_tween = create_tween()
	from = position
	for p: Vector3 in points:
		var part: float = seconds * from.distance_to(p) / maxf(length, 0.01)
		var d: Vector3 = p - from
		if Vector2(d.x, d.z).length() > 0.05:
			var yaw: float = atan2(-d.x, -d.z)
			_tween.tween_callback(func() -> void: rotation.y = yaw)
		_tween.tween_property(self, ^"position", p, maxf(part, 0.02))
		from = p
	_tween.tween_callback(func() -> void:
		model.move_speed = 0.0
		rotation.y = yaw_at_end)
