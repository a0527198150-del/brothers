extends MissionStepRunner
## command: an order on the radio wheel. target_id is "<recipient>:<command>"; an empty command = any order to him.
## An order to "all" or "partners" also counts for a single partner.


func _on_event(event_id: StringName, subject_id: StringName) -> void:
	if event_id != &"radio_command":
		return
	var wanted: PackedStringArray = String(step.target_id).split(":")
	var given: PackedStringArray = String(subject_id).split(":")
	if given.size() < 2 or wanted.is_empty():
		return
	var is_for_him: bool = given[0] == wanted[0] or given[0] == "all" or given[0] == "partners"
	var is_right: bool = wanted.size() < 2 or wanted[1].is_empty() or given[1] == wanted[1]
	if is_for_him and is_right:
		complete()
