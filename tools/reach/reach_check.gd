extends SceneTree
## Can the officer walk from the street to every spot of a landmark? (real physics, see ReachFlood)
##   godot --headless --path . -s res://tools/reach/reach_check.gd -- --landmark=res://world/landmarks/south/shaul_grocery.gd
##   ... -- --all=res://world/landmarks/south        every landmark script of a folder
##   ... --map=1                                       prints a map of the reached cells of each storey
## Exit code 1 when a spot is out of reach.

const RUNNER: String = "res://tools/reach/reach_runner.gd"


func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	await process_frame
	root.add_child((load(RUNNER) as GDScript).new() as Node)
