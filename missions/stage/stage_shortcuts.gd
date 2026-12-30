class_name StageShortcuts
extends Node3D
## Passages through the blocks (Noam's alley map, data/world/shortcuts.json): a green gate at both ends; E takes the
## player and whoever walks with him through, behind a short fade. A shortcut is open once its flag is set (then the
## maps show it too), or while a mission's cast line opens it: shortcut(&"noam_1").

const DATA_PATH: String = "res://data/world/shortcuts.json"
const GATE_COLOR: Color = Color(0.2, 0.42, 0.27)
const RANGE_M: float = 2.4
const STEP_OUT_M: float = 1.3
const HEIGHT_M: float = 1.2
const DRAW_M: float = 85.0
const SLOT_META: StringName = &"shortcut"

var stage: MissionStage = null

## id -> { "flag": StringName, "ends": [Transform3D, Transform3D] }
var _shortcuts: Dictionary[StringName, Dictionary] = {}
## Opened by the running mission.
var _held: Dictionary[StringName, bool] = {}
var _nodes: Dictionary[StringName, Node3D] = {}


func setup(owner_stage: MissionStage) -> void:
	stage = owner_stage
	_load()
	GameState.flag_changed.connect(func(_flag: StringName, _value: Variant) -> void: refresh())
	stage.world.player.interaction_completed.connect(_on_interaction)
	refresh()


func _load() -> void:
	var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)) as Dictionary
	for row: Variant in parsed.get("shortcuts", []) as Array:
		var item: Dictionary = row as Dictionary
		_shortcuts[StringName(str(item["id"]))] = {"flag": StringName(str(item.get("flag", ""))), "ends": [_end(item["a"] as Array), _end(item["b"] as Array)]}


static func _end(numbers: Array) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(float(numbers[2]))), Vector3(float(numbers[0]), 0.0, float(numbers[1])))


func get_ids() -> Array[StringName]:
	return _shortcuts.keys()


func has(id: StringName) -> bool:
	return _shortcuts.has(id)


## Where one end (0 = a, 1 = b) is.
func get_end(id: StringName, end: int) -> Transform3D:
	return (_shortcuts[id]["ends"] as Array)[end] as Transform3D


func is_open(id: StringName) -> bool:
	if not _shortcuts.has(id):
		return false
	return _held.has(id) or _is_known(id)


func _is_known(id: StringName) -> bool:
	var flag: StringName = _shortcuts[id]["flag"] as StringName
	return flag != &"" and bool(GameState.get_flag(flag, false))


## Opens a shortcut for the running mission, or gives it back.
func hold(id: StringName, on: bool) -> void:
	if not _shortcuts.has(id):
		push_error("StageShortcuts: no shortcut %s in %s" % [id, DATA_PATH])
		return
	if on:
		_held[id] = true
	else:
		_held.erase(id)
	refresh()


## Builds the gates of the open ones, takes the others away.
func refresh() -> void:
	for id: StringName in _shortcuts.keys():
		var open: bool = is_open(id)
		if open and not _nodes.has(id):
			_nodes[id] = _build(id)
			add_child(_nodes[id])
		elif not open and _nodes.has(id):
			_nodes[id].queue_free()
			_nodes.erase(id)
		for end: int in 2:
			var marker_id: StringName = StringName("shortcut_%s_%d" % [id, end])
			if open:
				MapMarkers.add_marker(marker_id, MapMarkers.KIND_SHORTCUT, get_end(id, end).origin, tr("STAGE_SHORTCUT"))
			else:
				MapMarkers.remove_marker(marker_id)


func _build(id: StringName) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = String(id)
	for end: int in 2:
		var gate: Node3D = Node3D.new()
		gate.name = "End%d" % end
		gate.transform = get_end(id, end)
		for model: StringName in [&"door_frame", &"door"]:
			var mesh: Node3D = StageProps.make(model)
			mesh.rotation.y = PI
			gate.add_child(mesh)
		StageBuilder.tint(gate, GATE_COLOR)
		for part: Node in gate.find_children("*", "GeometryInstance3D", true, false):
			(part as GeometryInstance3D).visibility_range_end = DRAW_M
		var use: Interactable = Interactable.new()
		use.name = "Use"
		use.kind = Interactable.KIND_USE
		use.prompt_key = "STAGE_PROMPT_SHORTCUT"
		use.range_m = RANGE_M
		use.position = Vector3(0.0, HEIGHT_M, -0.2)
		use.target = gate
		use.set_meta(SLOT_META, [id, end])
		gate.add_child(use)
		root.add_child(gate)
	return root


func _on_interaction(item: Interactable) -> void:
	if item.has_meta(SLOT_META):
		var slot: Array = item.get_meta(SLOT_META) as Array
		go_through(slot[0] as StringName, int(slot[1]))


## Through the passage: from one end to the other, with everybody who walks with the player.
func go_through(id: StringName, from_end: int) -> void:
	if stage.world.driving:
		return
	var out: Transform3D = get_end(id, 1 - from_end)
	out.origin += out.basis * Vector3.FORWARD * STEP_OUT_M
	stage.scenes.blink(func() -> void:
		stage.move_group(out)
		stage.report(&"shortcut_used", id))
