extends EventCountStepRunner
## interact: use something with E (open the weapons locker, fix the power panel, sit at the monitor wall).
## Counts the event "interacted" with subjects starting with target_id.


func _default_event() -> StringName:
	return &"interacted"
