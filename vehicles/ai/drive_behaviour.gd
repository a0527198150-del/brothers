class_name DriveBehaviour
extends RefCounted
## What a RoadDriver is doing (patrol, going somewhere, following, fleeing...). The driver keeps the car on
## driver.path and off obstacles; the behaviour feeds the path and sets the driver's wishes ten times a second:
##   driver.speed_cap, driver.want_lateral, driver.stop_distance, driver.hurry, driver.obey_lights.

const RESULT_NONE: StringName = &""
const RESULT_ARRIVED: StringName = &"arrived"
const RESULT_LOST: StringName = &"lost"
const RESULT_GAVE_UP: StringName = &"gave_up"
const RESULT_FINISHED: StringName = &"finished"

var done: bool = false
var result: StringName = RESULT_NONE


## Name for the HUD, tests and saves.
func get_id() -> StringName:
	return &"idle"


## Called once when the driver starts it.
func begin(_driver: RoadDriver) -> void:
	pass


## Ten times a second.
func plan(driver: RoadDriver, _delta: float) -> void:
	driver.stop_distance = 0.0


## Called when it is replaced or the driver leaves.
func end(_driver: RoadDriver) -> void:
	pass


func finish(what: StringName) -> void:
	if not done:
		done = true
		result = what
