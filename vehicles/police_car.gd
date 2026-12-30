class_name PoliceCar
extends DrivableVehicle
## The station's black-and-white cruiser ("הזקנה"): a DrivableVehicle whose type is the old cruiser unless another
## one is set. Kept as its own class and scene (vehicles/police_car.tscn) for the world, the test streets and
## everything that asks "is it a police car"; new code should ask vehicle.spec.is_police().

const DOOR_TEXT_KEY: String = "CAR_DOOR_TEXT"


func _init() -> void:
	vehicle_type = VehicleCatalog.OLD_CRUISER
