class_name CombatBot
extends Node
## Plays the officer in a CombatArena with the real input actions (Input.action_press): takes cover, aims at the
## nearest armed man he sees, holds his breath a moment, fires, reloads, shouts, and cuffs everybody at the end.

const AIM_AT_M: float = 1.05

var arena: CombatArena = null
var player: PlayerController = null
## Fires at arms and legs when true (the clean way), else at the middle of the body.
var aims_low: bool = true
var uses_cover: bool = true
var may_shoot: bool = true
var cuffs_at_end: bool = true
## Runs up to them and uses the taser instead of firing from cover.
var taser_only: bool = false
var enabled: bool = true

var _state_s: float = 0.0
var _aim_s: float = 0.0
var _rest_s: float = 0.5
var _shout_s: float = 4.0
var _held: Dictionary = {}
var _asked_cover_s: float = 0.0
var _cuff_target: Suspect = null


func setup(for_arena: CombatArena) -> void:
	arena = for_arena
	player = arena.player


func _exit_tree() -> void:
	release_all()


func release_all() -> void:
	for action: Variant in _held.keys():
		Input.action_release(action as StringName)
	_held.clear()


func press(action: StringName, on: bool) -> void:
	if on == bool(_held.get(action, false)):
		return
	if on:
		Input.action_press(action)
		_held[action] = true
	else:
		Input.action_release(action)
		_held.erase(action)


## One tap: pressed for this frame, released on the next one.
func tap(action: StringName) -> void:
	Input.action_press(action)
	get_tree().physics_frame.connect(func() -> void: Input.action_release(action), CONNECT_ONE_SHOT)


func _physics_process(delta: float) -> void:
	if not enabled:
		return
	if player.health.is_wounded:
		release_all()
		return
	if RadioSystem.has_active_request():
		tap(&"radio_yes")
	var target: Suspect = find_target()
	if target == null:
		press(&"aim", false)
		if cuffs_at_end:
			_cuff_everybody(delta)
		return
	_cuff_target = null
	press(&"takedown_cuff", false)
	var chases: bool = taser_only and target.global_position.distance_to(player.global_position) > 5.5
	press(&"move_forward", chases)
	press(&"sprint", chases)
	look_at_point(target.global_position + Vector3.UP * (0.5 if aims_low else AIM_AT_M))
	_asked_cover_s -= delta
	if uses_cover and not player.in_cover and _asked_cover_s <= 0.0:
		_asked_cover_s = 3.0
		tap(&"cover")
	_shout_s -= delta
	if _shout_s <= 0.0:
		_shout_s = 6.0
		tap(&"shout")
	if player.gear.state == PlayerGear.State.RELOADING:
		press(&"aim", false)
		return
	if _rest_s > 0.0:
		_rest_s -= delta
		press(&"aim", false)
		_aim_s = 0.0
		return
	if chases:
		press(&"aim", false)
		return
	press(&"aim", true)
	_aim_s += delta
	if _aim_s > 0.55 and may_shoot and player.gear.aim_target != null and PlayerGear.is_threat(player.gear.aim_target) and player.gear.block_reason == &"":
		tap(&"fire")
		_aim_s = 0.25
	if _aim_s > 3.0:
		_rest_s = 0.8


## The nearest man with a gun he can see (else the nearest one at all who fights).
func find_target() -> Suspect:
	var best: Suspect = null
	var best_score: float = INF
	for enemy: Suspect in arena.enemies:
		if not is_instance_valid(enemy) or not enemy.is_armed_threat():
			continue
		var score: float = enemy.global_position.distance_to(player.global_position)
		if not Ballistics.has_line(player.get_world_3d().direct_space_state, player.global_position + Vector3.UP * 1.5,
				enemy.global_position + Vector3.UP * 1.2):
			score += 40.0
		if score < best_score:
			best_score = score
			best = enemy
	return best


## Turns the view so that the crosshair lies on [param point] (from where the camera is now).
func look_at_point(point: Vector3) -> void:
	var eye: Vector3 = player.camera.global_position
	var to_point: Vector3 = point - eye
	player.set_view(atan2(-to_point.x, -to_point.z), atan2(to_point.y, Vector2(to_point.x, to_point.z).length()))


func _cuff_everybody(delta: float) -> void:
	if _cuff_target == null or not is_instance_valid(_cuff_target) or not _cuff_target.is_at_large() or not PlayerGear.has_given_up(_cuff_target):
		press(&"takedown_cuff", false)
		_cuff_target = null
		var best_distance: float = 60.0
		for enemy: Suspect in arena.enemies:
			if is_instance_valid(enemy) and enemy.is_at_large() and PlayerGear.has_given_up(enemy) and not enemy.arrestable.needs_aid:
				var distance: float = enemy.global_position.distance_to(player.global_position)
				if distance < best_distance:
					best_distance = distance
					_cuff_target = enemy
		if _cuff_target == null:
			press(&"move_forward", false)
			return
	if player.in_cover:
		tap(&"cover")
		return
	var to_him: Vector3 = _cuff_target.global_position - player.global_position
	player.set_view(atan2(-to_him.x, -to_him.z), -0.15)
	var close: bool = Vector2(to_him.x, to_him.z).length() < 1.1
	press(&"move_forward", not close)
	if not close:
		press(&"takedown_cuff", false)
		return
	if _cuff_target.arrestable.state == ArrestableComponent.State.SURRENDERED:
		_shout_s -= delta
		if _shout_s <= 0.0:
			_shout_s = 1.0
			tap(&"shout")
	else:
		press(&"takedown_cuff", true)
