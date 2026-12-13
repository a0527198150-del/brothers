extends EventCountStepRunner
## observe: watch and mark (partC 0.2: count the guards with the binoculars and mark each one with T).
## Counts distinct targets of the event "marked" (RadioSystem.target_marked is forwarded by MissionManager)
## whose id starts with target_id, for example "guard_".


func _default_event() -> StringName:
	return &"marked"
