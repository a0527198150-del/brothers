class_name StationMonitorSeat
extends Node
## The chair of the monitor corner in the station: E on it opens the camera wall (ui/monitors/monitor_wall.tscn)
## when the corner is connected (EconomySystem owns the monitor-corner item, handed out at the end of 0.4),
## turns the officer's controls off while the wall is open and back on when the wall emits stood_up. Before
## that the screens stay dark with a "not connected" note and E does nothing but say so (blocked signal).
## Esc is both wall_stand and pause: while the wall is open, and in the frame it closed, [method blocks_pause]
## is true, so the scene's pause handler leaves the key to the wall.

signal sat_down
signal stood_up
signal blocked

const WALL_SCENE_PATH: String = "res://ui/monitors/monitor_wall.tscn"
const WALL_LAYER: int = 40
## Other chairs in front of the same wall of screens (camera room, war room of the main headquarters).
const CAMERA_SEATS: StringName = &"camera_wall_seats"
const UNLOCK_POLL_S: float = 0.5
## Frames after the wall closed in which Esc still belongs to it (the same key press).
const PAUSE_GRACE_FRAMES: int = 2

var station: StationBuilding
var player: PlayerController
## Parent for the wall's CanvasLayer (the scene root; added last so the wall gets unhandled input first).
var ui_parent: Node
## Capture the mouse again after standing up (off in tests and headless).
var recapture_mouse: bool = true
var wall: MonitorWall
var _layer: CanvasLayer
var _poll_s: float = 0.0
var _closed_frame: int = -100
var _player_input_was: bool = true


## Connects the station's chair to [param player_node]; the wall goes under [param parent].
func setup(station_node: StationBuilding, player_node: PlayerController, parent: Node) -> void:
	station = station_node
	player = player_node
	ui_parent = parent
	player.interaction_completed.connect(_on_interaction_completed)
	refresh_unlocked()


## True when the monitor corner is connected (the item from mission 0.4 is owned).
func is_unlocked() -> bool:
	return EconomySystem.owns(CameraSystem.settings.monitor_corner_item_id)


## Updates the screens / prompt of the chair to the current unlock state.
func refresh_unlocked() -> void:
	if station != null and station.monitors_unlocked != is_unlocked():
		station.set_monitors_unlocked(is_unlocked())


func is_open() -> bool:
	return wall != null and wall.is_open


## True while Esc must stay with the wall (open, or closed in this very key press).
func blocks_pause() -> bool:
	return is_open() or Engine.get_process_frames() - _closed_frame <= PAUSE_GRACE_FRAMES


## Sits down at the wall. False (and the blocked signal) when the corner is not connected yet.
func try_open() -> bool:
	refresh_unlocked()
	if not is_unlocked():
		blocked.emit()
		return false
	if is_open():
		return true
	if wall == null:
		_layer = CanvasLayer.new()
		_layer.name = "MonitorWallLayer"
		_layer.layer = WALL_LAYER
		ui_parent.add_child(_layer)
		wall = (load(WALL_SCENE_PATH) as PackedScene).instantiate() as MonitorWall
		wall.name = "MonitorWall"
		_layer.add_child(wall)
		wall.stood_up.connect(_on_wall_stood_up)
	_player_input_was = player.input_enabled
	player.input_enabled = false
	wall.open()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	sat_down.emit()
	return true


## Stands up (same as Esc on the wall's grid).
func close() -> void:
	if is_open():
		wall.close()


func _process(delta: float) -> void:
	_poll_s -= delta
	if _poll_s <= 0.0:
		_poll_s = UNLOCK_POLL_S
		refresh_unlocked()


func _on_interaction_completed(interactable: Interactable) -> void:
	if station != null and (interactable == station.monitor_seat or interactable.is_in_group(CAMERA_SEATS)):
		station.monitor_seat_used.emit(is_unlocked())
		try_open()


func _on_wall_stood_up() -> void:
	_closed_frame = Engine.get_process_frames()
	player.input_enabled = _player_input_was
	if recapture_mouse and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	stood_up.emit()
