class_name FireBehaviour
extends StageBehaviour
## A fire (MissionScript.fire): hold E near it to put it out (event "extinguished"). It grows; with the param burns =
## seconds it wins after that time (event "burnt_down"). Standing in it hurts a little.
## Example: fire(&"fire_desk", &"desk", 1.4).with({"burns": 90.0})

const HURT_PER_S: float = 6.0
const GROW_TO: float = 1.6

var _age_s: float = 0.0


func tick(delta: float) -> void:
	_age_s += delta
	var limit: float = float(entry.params.get("burns", 0.0))
	var size: float = float(entry.params.get("size", 1.5))
	actor.scale = Vector3.ONE * lerpf(1.0, GROW_TO, clampf(_age_s / maxf(limit, 60.0), 0.0, 1.0))
	if distance_to(player_position()) < size * 0.45 and not stage.world.driving:
		stage.world.player.health.take_damage(HURT_PER_S * delta)
	if limit > 0.0 and _age_s >= limit:
		is_done = true
		stage.report(&"burnt_down", entry.id)


func on_event(event_id: StringName, subject_id: StringName) -> void:
	if event_id == &"interacted" and subject_id == entry.id:
		is_done = true
		stage.report(&"extinguished", entry.id)
		stage.retire(entry.id)
