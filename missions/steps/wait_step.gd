extends EventCountStepRunner
## wait: wait duration_s seconds, or for an event (partC 1.2: wait until the marked money changes hands).
## With event_id set the event decides; else the timer.


func _on_start() -> void:
	if step.event_id == &"" and step.duration_s <= 0.0:
		complete()


func _on_tick(_delta: float) -> void:
	if step.event_id == &"" and elapsed_s >= step.duration_s:
		complete()
