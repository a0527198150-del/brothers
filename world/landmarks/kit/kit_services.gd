class_name KitServices
extends RefCounted
## The few things landmarks need from the autoloads, looked up at run time. Landmark scripts are also loaded by the
## city generator (a -s script without autoloads), so nothing under world/landmarks/ that a Landmark depends on may
## name an autoload directly: use these, or `node(&"TimeWeather")`.


## An autoload by name, or null (tools).
static func node(autoload: StringName) -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null(NodePath(autoload)) if tree != null and tree.root != null else null


## The game's font for signs and labels.
static func get_font(id: StringName = &"ui_bold") -> Font:
	var ui: Node = node(&"UIManager")
	return ui.call(&"get_font", id) as Font if ui != null else ThemeDB.fallback_font


static func get_flag(flag: StringName, default_value: Variant = false) -> Variant:
	var gs: Node = node(&"GameState")
	return gs.call(&"get_flag", flag, default_value) if gs != null else default_value


## Whether the station owns an item of the shop.
static func owns(item_id: StringName) -> bool:
	var eco: Node = node(&"EconomySystem")
	return eco != null and bool(eco.call(&"owns", item_id))


## 0 = day .. 1 = night.
static func night_factor() -> float:
	var tw: Node = node(&"TimeWeather")
	return float(tw.get(&"night_factor")) if tw != null else 0.0


## The officer's own controller (climbs ladders and rides lifts by its own code).
static func is_player(who: Node) -> bool:
	return who != null and who.has_method(&"start_ladder_climb")


## A sound once at a world point under [param parent] (nothing in tests / headless or without the file).
static func play_at(parent: Node3D, path: String, at: Vector3, max_m: float = 28.0, volume_db: float = 0.0) -> void:
	if not parent.is_inside_tree() or DisplayServer.get_name() == "headless" or not ResourceLoader.exists(path):
		return
	var p: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	p.stream = load(path) as AudioStream
	p.bus = Constants.BUS_SFX
	p.max_distance = max_m
	p.volume_db = volume_db
	p.pitch_scale = randf_range(0.95, 1.06)
	p.finished.connect(p.queue_free)
	parent.add_child(p)
	p.global_position = at
	p.play()
