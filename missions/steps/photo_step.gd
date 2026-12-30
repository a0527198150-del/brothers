extends EventCountStepRunner
## photo: photograph count targets with the evidence camera (Z). Photos of these targets taken earlier in the mission
## count.


func _default_event() -> StringName:
	return &"photographed"

