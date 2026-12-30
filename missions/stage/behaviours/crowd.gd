class_name CrowdBehaviour
extends StageBehaviour
## A crowd to lead out (MissionScript.crowd): people stand about, frightened; E near them or a shout (G) within SHOUT_M
## sends the nearest ones to the safe place, a few at a time. Each one who arrives: event "evacuated" with
## "<crowd>_<n>". Example: crowd(&"shoppers", &"hall", 8, &"exit") with b.step(&"out").evacuate(&"shoppers", 8).

const SHOUT_M: float = 14.0
const GROUP_M: float = 6.0
const SAFE_M: float = 3.0
const SPREAD_M: float = 5.0
const MAX_PEOPLE: int = 14

var _people: Array[StagePerson] = []
var _left: Dictionary = {}
var _use: Interactable = null
var _safe: Vector3 = Vector3.ZERO


func begin() -> void:
	_safe = stage.place_position(entry.params["safe"] as StringName)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(entry.id)
	for i: int in mini(int(entry.params.get("count", 6)), MAX_PEOPLE):
		var id: StringName = StringName("%s_%d" % [entry.id, i + 1])
		if stage.is_resolved(id):
			continue
		var person: StagePerson = StagePerson.new()
		person.is_extra = true
		person.setup(id, StringName(str(entry.params.get("character", "resident"))))
		var angle: float = rng.randf() * TAU
		person.position = Vector3(cos(angle), 0.0, sin(angle)) * rng.randf_range(0.8, SPREAD_M)
		actor.add_child(person)
		person.set_stage_pose(&"crouch" if rng.randf() < 0.4 else &"stand")
		person.look_target = stage.world.player
		_people.append(person)
	_use = Interactable.new()
	_use.name = "Use"
	_use.prompt_key = str(entry.params.get("prompt", "STAGE_PROMPT_EVACUATE"))
	_use.range_m = SPREAD_M + 1.0
	_use.position.y = 1.0
	actor.add_child(_use)
	_use.interaction_completed.connect(func(_who: Node) -> void: send(GROUP_M + SPREAD_M))
	stage.world.player.shouted.connect(_on_shout)


func end() -> void:
	if stage.world.player.shouted.is_connected(_on_shout):
		stage.world.player.shouted.disconnect(_on_shout)


func _on_shout(_origin: Vector3, _radius: float, _line: String, _kneel: bool) -> void:
	send(SHOUT_M)


## Sends everybody within range of the player to safety.
func send(range_m: float) -> void:
	for person: StagePerson in _people:
		if _left.has(person.person_id) or person.global_position.distance_to(player_position()) > range_m:
			continue
		_left[person.person_id] = true
		person.set_stage_pose(&"stand")
		person.look_target = null
		person.walk_to(_safe, true)


func tick(_delta: float) -> void:
	for person: StagePerson in _people.duplicate():
		if not _left.has(person.person_id):
			continue
		var to_safe: Vector3 = person.global_position - _safe
		if Vector2(to_safe.x, to_safe.z).length() <= SAFE_M or not person.is_walking():
			_people.erase(person)
			stage.resolve(person.person_id, &"safe")
			person.queue_free()
			stage.report(&"evacuated", person.person_id)
	if _use != null:
		_use.enabled = _people.any(func(person: StagePerson) -> bool: return not _left.has(person.person_id))
