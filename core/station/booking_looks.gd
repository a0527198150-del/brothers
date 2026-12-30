class_name BookingLooks
extends RefCounted
## The face of an arrested man: always the same for his record (street, booking photo, cell, interrogation).


static func get_look(record: Dictionary) -> HumanLook:
	return get_look_for_seed(StationData.i(record.get("look_seed", 0)))


static func get_look_for_seed(seed_value: int) -> HumanLook:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value
	# Suspect draws his AI phase before his look; the same order gives the same man.
	rng.randf()
	return HumanLook.random_suspect(rng)
