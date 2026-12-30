class_name BoatPeople
extends RefCounted
## People of the boats (men only): elderly tour passengers, fishermen, sailors, helmsmen; sitting down, going over
## the side for a moment and being pulled out by the crew.

const OVERBOARD_S: float = 7.0
const GREYS: Array[Color] = [Color(0.72, 0.72, 0.7), Color(0.85, 0.85, 0.84), Color(0.55, 0.54, 0.52)]
const ANIM_INTERVAL_S: float = 0.1
const VIEW_M: float = 90.0


## An elderly man on a pleasure trip.
static func make_passenger(look_seed: int, _index: int = 0) -> HumanModel:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = look_seed
	var look: HumanLook = HumanLook.random_civilian(rng)
	look.hair_color = GREYS[rng.randi() % GREYS.size()]
	look.beard = HumanLook.Beard.values()[rng.randi() % HumanLook.Beard.size()]
	look.hat = [HumanLook.Hat.FLAT_CAP, HumanLook.Hat.NONE, HumanLook.Hat.FLAT_CAP, HumanLook.Hat.BALL_CAP][rng.randi() % 4]
	look.height_m = rng.randf_range(1.64, 1.74)
	return _model(look)


## A fisherman: oilskin jacket, knit cap.
static func make_fisherman(look_seed: int, old: bool = false) -> HumanModel:
	return _model(fisherman_look(look_seed, old))


static func fisherman_look(look_seed: int, old: bool = false) -> HumanLook:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = look_seed
	var look: HumanLook = HumanLook.random_civilian(rng)
	look.has_jacket = true
	look.jacket_color = [Color(0.62, 0.46, 0.08), Color(0.12, 0.2, 0.3), Color(0.2, 0.26, 0.2)][rng.randi() % 3]
	look.hat = HumanLook.Hat.KNIT_CAP
	look.hat_color = [Color(0.12, 0.16, 0.26), Color(0.3, 0.1, 0.08)][rng.randi() % 2]
	look.beard = HumanLook.Beard.values()[1 + rng.randi() % (HumanLook.Beard.size() - 1)]
	if old:
		look.hair_color = GREYS[rng.randi() % GREYS.size()]
	return look


## Dark clothes, knit cap: the men of the fast boats.
static func smuggler_look(look_seed: int) -> HumanLook:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = look_seed
	var look: HumanLook = HumanLook.random_suspect(rng)
	look.hat = HumanLook.Hat.KNIT_CAP
	look.hat_color = Color(0.05, 0.05, 0.06)
	return look


static func _model(look: HumanLook) -> HumanModel:
	var m: HumanModel = HumanModel.new()
	m.look = look
	m.anim_interval_s = ANIM_INTERVAL_S
	m.build()
	m.mesh_instance.visibility_range_end = VIEW_M
	return m


## Sits [param person] down (HumanModel or anybody with one).
static func sit(person: Node3D) -> void:
	PersonPose.sit(person, 0.46, int(hash(person.name)))


## [param person] falls into the water beside [param boat], swims a moment, and the crew pulls him back to seat
## [param index]; nobody is hurt. [param done] = func(person, index).
static func go_overboard(boat: Boat, person: Node3D, index: int, done: Callable) -> void:
	var swimmer: Swimmer = Swimmer.new()
	swimmer.name = "Overboard"
	swimmer.person = person
	boat.get_parent().add_child(swimmer)
	var side: float = signf(boat.spec.seats[index].x)
	swimmer.global_position = boat.to_global(Vector3(side * (boat.spec.beam_m * 0.5 + 0.9), 0.0, boat.spec.seats[index].z))
	swimmer.recover_after(boat, OVERBOARD_S, func(p: Node3D) -> void: done.call(p, index))
