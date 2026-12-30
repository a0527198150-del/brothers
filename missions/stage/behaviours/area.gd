class_name AreaBehaviour
extends StageBehaviour
## A trigger area (MissionScript.area): event "reached" with its id when the player comes in (once, or every time with
## again()), "left" when he goes out. param "by": a cast id instead of the player.
## Example: area(&"main_street", &"liberty", 9.0) and on_event(&"reached", &"main_street").

const CHECK_S: float = 0.15

var _is_inside: bool = false
var _was_reported: bool = false
var _wait_s: float = 0.0


func tick(delta: float) -> void:
	_wait_s -= delta
	if _wait_s > 0.0:
		return
	_wait_s = CHECK_S
	var who: Vector3 = player_position()
	if entry.params.has("by"):
		var other: Node3D = stage.actor(entry.params["by"] as StringName)
		if other == null:
			return
		who = other.global_position
	var inside: bool = distance_to(who) <= float(entry.params.get("radius", 4.0)) and absf(who.y - actor.global_position.y) < 3.0
	if inside == _is_inside:
		return
	_is_inside = inside
	if not inside:
		stage.report(&"left", entry.id)
	elif not _was_reported or bool(entry.params.get("again", false)):
		_was_reported = true
		stage.report(&"reached", entry.id)
