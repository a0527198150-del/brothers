extends EventCountStepRunner
## evacuate: count people of the crowd target_id reached safety (event "evacuated", subjects "<crowd>_<n>").


func _default_event() -> StringName:
	return &"evacuated"
