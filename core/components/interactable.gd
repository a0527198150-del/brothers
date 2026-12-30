class_name Interactable
extends Node3D
## Something the player can use with E (CLAUDE.md §7.12): tap, or hold for a time by kind –
## search 2 s, first aid 4 s, install camera 10 s, repair 20 s (Constants.HOLD_*).
## Place it as a child of the thing (door, suspect, camera pole, car door). The player finds it through
## the group [constant GROUP] and drives begin() / advance() / cancel(); listeners use the signals.

## Emitted when the player starts using it.
signal interaction_started(actor: Node)
## Emitted while a hold goes on (0..1).
signal interaction_progressed(ratio: float)
## Emitted when the use is done (tap, or the full hold).
signal interaction_completed(actor: Node)
## Emitted when the player let go early.
signal interaction_cancelled

const GROUP: StringName = &"interactable"

## Known kinds. Others are allowed (hold time then comes from [member hold_seconds]).
const KIND_USE: StringName = &"use"
const KIND_TALK: StringName = &"talk"
const KIND_SEARCH: StringName = &"search"
const KIND_FIRST_AID: StringName = &"first_aid"
const KIND_INSTALL_CAMERA: StringName = &"install_camera"
const KIND_REPAIR: StringName = &"repair"
const KIND_ENTER_VEHICLE: StringName = &"enter_vehicle"
const KIND_DOOR: StringName = &"door"

## What it is (decides the default hold time and the player's pose).
@export var kind: StringName = KIND_USE
## tr key of the action text in the prompt, e.g. "PLAYER_ACTION_SEARCH" (shown as "[E] <search>").
@export var prompt_key: String = ""
## Hold time in seconds; negative = the default for [member kind].
@export var hold_seconds: float = -1.0
## The player must be this close.
@export var range_m: float = 2.0
## Not usable from another storey: the point must be within this height (m) of the person's chest. 0 = any height
## (a camera on a pole).
@export var height_reach_m: float = 2.4
## Off = ignored by the player (e.g. search before the suspect is cuffed).
@export var enabled: bool = true
## Wins over nearer things when higher (first aid +, evidence on the ground -), in metres.
@export var priority: float = 0.0
## What this belongs to (e.g. the vehicle for KIND_ENTER_VEHICLE); passed on by the player.
@export var target: Node

var _timer: HoldTimer = HoldTimer.new()
var _actor: Node = null


func _ready() -> void:
	add_to_group(GROUP)


## Whether somebody standing with his feet at [param feet_y] (world) is on the same storey as this point.
func is_height_reachable(feet_y: float) -> bool:
	return height_reach_m <= 0.0 or absf(global_position.y - feet_y - 1.0) <= height_reach_m


## Default hold time for [param for_kind] (0 = a tap).
static func default_hold_seconds(for_kind: StringName) -> float:
	match for_kind:
		KIND_SEARCH:
			return Constants.HOLD_SEARCH_S
		KIND_FIRST_AID:
			return Constants.HOLD_FIRST_AID_S
		KIND_INSTALL_CAMERA:
			return Constants.HOLD_CAMERA_INSTALL_S
		KIND_REPAIR:
			return Constants.HOLD_CAMERA_REPAIR_S
	return 0.0


## Hold time needed (0 = a tap).
func get_hold_seconds() -> float:
	if hold_seconds >= 0.0:
		return hold_seconds
	return default_hold_seconds(kind)


## True if the use needs a hold.
func needs_hold() -> bool:
	return get_hold_seconds() > 0.0


## Starts a use by [param actor]. A tap finishes at once (returns true); a hold returns false and
## then needs advance() every frame while the button is held.
func begin(actor: Node) -> bool:
	if not enabled:
		return false
	_actor = actor
	interaction_started.emit(actor)
	if not needs_hold():
		_finish()
		return true
	_timer.start(get_hold_seconds())
	return false


## Adds held time. Returns true on the call that completes the hold.
func advance(delta: float) -> bool:
	if not _timer.active:
		return false
	var done: bool = _timer.advance(delta)
	interaction_progressed.emit(_timer.get_ratio())
	if done:
		_finish()
	return done


## The player let go or walked away.
func cancel() -> void:
	if not _timer.active:
		return
	_timer.cancel()
	_actor = null
	interaction_cancelled.emit()


## True while a hold is running.
func is_holding() -> bool:
	return _timer.active


## Hold progress 0..1.
func get_progress() -> float:
	return _timer.get_ratio()


func _finish() -> void:
	var actor: Node = _actor
	_actor = null
	interaction_completed.emit(actor)
