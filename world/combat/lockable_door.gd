class_name LockableDoor
extends Node3D
## A lock on a door (partE §7.2, CLAUDE.md §7.6): the battering ram opens it in two hits (the men inside are stunned
## for a second, morale -10), the lock-pick set opens it quietly, the shotgun opens the hinges, and the partners'
## orders "breach the door" / "pick the lock" open it too. Put it where the door leaf is (its -Z side is outside)
## and give it what should happen:
##   var lock := LockableDoor.attach(door_node, Vector3(0, 0, 0), 4)   # 4 pins
##   lock.opened.connect(func(how: StringName) -> void: door.open())
## or set [member blocker] / [member leaf] and it frees the way by itself.
## The lock-picking mini-game (another area) registers LockableDoor.lockpick_handler =
##   func(door: LockableDoor, pins: int, actor: Node) -> void   and calls door.unlock(&"picked", actor) or
##   door.lockpick_failed(). Without a handler E is held for a second per pin.

signal opened(how: StringName)
signal ram_hit(hits_left: int)
signal lockpick_requested(door: LockableDoor, pins: int)

const GROUP: StringName = &"lockable_doors"
const HOW_RAM: StringName = &"ram"
const HOW_PICKED: StringName = &"picked"
const HOW_SHOT: StringName = &"shot"
const HOW_PARTNER: StringName = &"partner"
const HOW_KEY: StringName = &"key"
const RAM_HITS: int = 2
const BREACH_STUN_RADIUS_M: float = 7.0
const PARTNER_REACH_M: float = 3.0
const PICK_S_PER_PIN: float = 1.0
const PICK_NOISE_M: float = 2.0

## Set by the mini-game UI.
static var lockpick_handler: Callable = Callable()

@export var locked: bool = true
## 3-6 pins (partE): the harder the more.
@export var pins: int = 4
## Steel doors shrug off the ram.
@export var ram_works: bool = true
@export var ram_hits_left: int = RAM_HITS
## The body that closes the way and the leaf that swings (both optional).
@export var blocker: CollisionObject3D = null
@export var leaf: Node3D = null

var handle: Interactable = null


## Puts a lock on [param door] at [param local_position].
static func attach(door: Node3D, local_position: Vector3 = Vector3.ZERO, lock_pins: int = 4, closed_by: CollisionObject3D = null,
		door_leaf: Node3D = null) -> LockableDoor:
	var lock: LockableDoor = LockableDoor.new()
	lock.name = "Lock"
	lock.pins = lock_pins
	lock.blocker = closed_by
	lock.leaf = door_leaf
	lock.position = local_position
	door.add_child(lock)
	return lock


func _ready() -> void:
	add_to_group(GROUP)
	handle = Interactable.new()
	handle.name = "LockHandle"
	handle.kind = Interactable.KIND_DOOR
	handle.prompt_key = "COMBAT_PROMPT_LOCKED"
	handle.range_m = 1.8
	handle.hold_seconds = 0.0
	handle.position = Vector3(0.0, 1.0, 0.0)
	handle.enabled = locked
	add_child(handle)
	handle.interaction_completed.connect(_on_handle_used)


## Prompt and hold time for this officer (PlayerGear calls it when he comes near).
func refresh_for(loadout: PlayerLoadout) -> void:
	if handle == null:
		return
	handle.enabled = locked
	var can_pick: bool = loadout != null and loadout.has_item(GearCatalog.LOCKPICK)
	handle.prompt_key = "COMBAT_PROMPT_PICK_LOCK" if can_pick else "COMBAT_PROMPT_LOCKED"
	handle.hold_seconds = PICK_S_PER_PIN * float(pins) if can_pick and not lockpick_handler.is_valid() else 0.0


## One hit of the ram by [param who]. Returns true when the door gave way.
func apply_ram_hit(who: Node3D) -> bool:
	if not locked:
		return false
	CombatAudio.play_at(self, &"ram_hit", global_position + Vector3.UP)
	CombatBus.get_bus().noise_made.emit(global_position, 45.0, who)
	if not ram_works:
		return false
	ram_hits_left -= 1
	ram_hit.emit(maxi(ram_hits_left, 0))
	if ram_hits_left > 0:
		if leaf != null:
			leaf.rotation.y += 0.02
		return false
	CombatAudio.play_at(self, &"door_break", global_position + Vector3.UP)
	unlock(HOW_RAM, who)
	return true


## A round of a shotgun at the hinges.
func apply_shot(who: Node3D) -> void:
	if locked:
		CombatAudio.play_at(self, &"door_break", global_position + Vector3.UP)
		unlock(HOW_SHOT, who)


## Opens the lock ([param how] = HOW_*). Loud ways stun whoever stands behind the door.
func unlock(how: StringName, who: Node3D = null) -> void:
	if not locked:
		return
	locked = false
	if handle != null:
		handle.enabled = false
	if how == HOW_PICKED or how == HOW_KEY:
		CombatAudio.play_at(self, &"lock_open", global_position + Vector3.UP)
	else:
		_stun_behind()
	if blocker != null and is_instance_valid(blocker):
		blocker.collision_layer = 0
	if leaf != null and is_instance_valid(leaf):
		var tween: Tween = create_tween()
		tween.tween_property(leaf, "rotation:y", leaf.rotation.y + deg_to_rad(100.0), 0.25 if how != HOW_PICKED else 0.8)
	opened.emit(how)
	CombatBus.get_bus().door_opened.emit(self, how, who)
	MissionManager.report_event(&"door_opened", StringName(name if name != &"Lock" else str(get_parent().name)))


## The mini-game ended without success: a small noise, try again.
func lockpick_failed() -> void:
	CombatBus.get_bus().noise_made.emit(global_position, PICK_NOISE_M * 2.0, null)


## The lock nearest to [param at] within [param reach], or null.
static func find_near(tree: SceneTree, at: Vector3, reach: float) -> LockableDoor:
	var best: LockableDoor = null
	var best_distance: float = reach
	for node: Node in tree.get_nodes_in_group(GROUP):
		var door: LockableDoor = node as LockableDoor
		if door == null or not door.locked:
			continue
		var distance: float = door.global_position.distance_to(at)
		if distance <= best_distance:
			best_distance = distance
			best = door
	return best


func _on_handle_used(actor: Node) -> void:
	var loadout: PlayerLoadout = actor.get("loadout") as PlayerLoadout if actor != null else null
	if loadout == null or not loadout.has_item(GearCatalog.LOCKPICK):
		CombatAudio.play_at(self, &"dry_click", global_position + Vector3.UP)
		if loadout != null:
			loadout.notify("COMBAT_NOTE_DOOR_LOCKED")
		return
	CombatBus.get_bus().noise_made.emit(global_position, PICK_NOISE_M, actor as Node3D)
	lockpick_requested.emit(self, pins)
	if lockpick_handler.is_valid():
		lockpick_handler.call(self, pins, actor)
	else:
		unlock(HOW_PICKED, actor as Node3D)


func _stun_behind() -> void:
	for node: Node in get_tree().get_nodes_in_group(&"suspects"):
		var suspect: Node3D = node as Node3D
		if suspect != null and suspect.global_position.distance_to(global_position) <= BREACH_STUN_RADIUS_M and suspect.has_method("on_breach"):
			suspect.call("on_breach")
