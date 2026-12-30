extends EventCountStepRunner
## listen: stay at a cast listening point until the talk there was heard (event "heard").


func _default_event() -> StringName:
	return &"heard"
