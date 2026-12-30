class_name SpyBehaviour
extends StageBehaviour
## CastEntry.spies(): a boy at his post (by day only): stands about, looks round, takes a few steps. As soon as it gets
## dangerous (somebody runs or fights, combat on the radio) or late he goes home and leaves the stage: event "kid_home".
## Example: kid(&"noam", &"court_bench").spies().

const STROLL_M: float = 2.2
const PAUSE_S: float = 5.0
const HOME_M: float = 40.0
const LEAVE_HOUR: float = 19.0
const GONE_M: float = 32.0

var _post: Vector3 = Vector3.ZERO
var _pause_s: float = PAUSE_S
var _is_leaving: bool = false


func begin() -> void:
	_post = actor.global_position


func tick(delta: float) -> void:
	var boy: StagePerson = actor as StagePerson
	if boy == null:
		return
	if _is_leaving:
		if not boy.is_walking() or distance_to(player_position()) > GONE_M:
			is_done = true
			stage.report(&"kid_home", entry.id)
			stage.retire(entry.id)
		return
	if TimeWeather.hour >= LEAVE_HOUR or RadioSystem.context == &"combat" or stage.is_action_near(_post, HOME_M):
		_is_leaving = true
		boy.walk_to(stage.home_of(entry), true)
		return
	_pause_s -= delta
	if _pause_s > 0.0 or boy.is_walking():
		return
	_pause_s = PAUSE_S
	var angle: float = randf() * TAU
	boy.walk_to(_post + Vector3(cos(angle), 0.0, sin(angle)) * STROLL_M)
