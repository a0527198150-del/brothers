extends SceneTree
## Pictures from any place of the running GameWorld, the landmarks near the camera built (dev tool).
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy \
##     --resolution 1280x720 -s res://world/landmarks/test/world_shot.gd -- --out=/tmp/w [--night=1] [--fov=70] [--quality=0]
##     --cam="x,y,z,look_x,look_y,look_z;x,y,z,..." (world metres). Files: <out>_<n>.png, draw calls on the console.

const RUNNER: String = "res://world/landmarks/test/world_shot_runner.gd"


func _initialize() -> void:
	_start.call_deferred()


func _start() -> void:
	await process_frame
	root.add_child((load(RUNNER) as GDScript).new() as Node)
