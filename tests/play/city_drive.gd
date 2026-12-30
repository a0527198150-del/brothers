extends SceneTree
## Play test of the city's roads: the police car, driven by a small script with the real wheels and physics, goes from the
## station through the tunnel and over every bridge into every district and back, along CityRoads.find_route(). It fails
## when the car falls through or off the road, leaves its way, or stands still. Chunks stream in as in the game.
##   godot --headless --fixed-fps 30 --path . -s res://tests/play/city_drive.gd -- [leg ...] [--traffic] [--rain] [--log] [--quality=0..2]
## Legs: tunnel downtown hill hill_top east_bridge outskirts market harbor_bridge harbor liberty_bridge ring (default: all, in this order).
## Exit code 0 = every leg passed.
## (The driving itself: city_drive_driver.gd; a script started with -s cannot name the autoloads.)


func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	await process_frame
	await process_frame
	var driver: Node = (load("res://tests/play/city_drive_driver.gd") as GDScript).new() as Node
	root.add_child(driver)
	var failed: int = await driver.call(&"run", OS.get_cmdline_user_args())
	root.remove_child(driver)
	driver.free()
	quit(1 if failed > 0 else 0)
