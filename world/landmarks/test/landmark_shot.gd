extends SceneTree
## Pictures of one landmark (dev tool, also for the district agents). A sidewalk, a street and the sky are put
## around it, so it looks as in the game.
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy \
##     --resolution 1280x720 -s res://world/landmarks/test/landmark_shot.gd -- \
##     --landmark=res://world/landmarks/south/shaul_grocery.gd --out=/tmp/lm/grocery [--view=front,shop | all]
##     [--night=1] [--cut=1 (top-down plan of each storey)] [--state=lights:off] [--from=x,y,z --to=x,y,z]
## Views come from the landmark's get_views(): name -> [from, to, {night, fov, states}]. Files: <out>_<view>.png.

const RUNNER: String = "res://world/landmarks/test/landmark_shot_runner.gd"


func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	await process_frame
	root.add_child((load(RUNNER) as GDScript).new() as Node)
