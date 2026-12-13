class_name VehicleCache
extends RefCounted
## Shared meshes / textures / materials of the vehicles, kept as metadata on the root window so they
## are freed with the scene tree (static variables would keep them alive past the engine's resource
## cleanup and print leak errors at exit).

const META_KEY: StringName = &"vehicle_cache"


static func get_value(key: StringName) -> Variant:
	var store: Dictionary = _store()
	if not store.has(key):
		return null
	return store[key]


static func set_value(key: StringName, value: Variant) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return
	var store: Dictionary = _store()
	store[key] = value
	tree.root.set_meta(META_KEY, store)


static func clear() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null and tree.root.has_meta(META_KEY):
		tree.root.remove_meta(META_KEY)


static func _store() -> Dictionary:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		return {}
	if not tree.root.has_meta(META_KEY):
		return {}
	var store: Dictionary = tree.root.get_meta(META_KEY)
	return store
