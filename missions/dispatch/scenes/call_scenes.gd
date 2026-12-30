class_name CallScenes
extends RefCounted
## Scene scripts of the dispatch calls by id (DispatchCallType.scene).

const FOLDER: String = "res://missions/dispatch/scenes/%s_scene.gd"


## A new scene, or null when [param scene_id] is empty or unknown.
static func make(scene_id: StringName) -> CallScene:
	if scene_id == &"":
		return null
	var path: String = FOLDER % String(scene_id)
	if not ResourceLoader.exists(path):
		push_warning("CallScenes: no scene %s" % path)
		return null
	return (load(path) as GDScript).new() as CallScene
