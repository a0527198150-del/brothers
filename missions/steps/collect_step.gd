extends EventCountStepRunner
## collect: pick up or load items (partC 0.3: the station gear). Counts distinct subjects of the event
## "collected" that start with target_id.


func _default_event() -> StringName:
	return &"collected"
