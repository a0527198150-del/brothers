extends "res://tests/run_tests.gd"
## Runs the play-throughs of the station game (tests/play/play_station_week.gd):
## godot --headless --fixed-fps 30 --path . -s res://tests/play/run_station.gd -- [part of a test name]


func _list_test_files() -> Array[String]:
	return ["../play/play_station_week.gd"]
