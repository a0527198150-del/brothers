extends "res://missions/dispatch/scenes/burglary_scene.gd"
## Call 4: a villa on the hill at night. The owner is away; the burglars hide in the yard, so the officer looks behind the
## hedges with his torch before he can arrest them.

var spots: Array[Interactable] = []
var hedges: Array[Vector3] = []
var hidden_at: int = 0
var looked: int = 0


func build() -> void:
	neighbour = add_man(at(-10.0, 3.0), facing_yaw(at(-10.0, 3.0), at(0.0, 0.0)), old_man_look())
	hedges = [at(-5.5, 1.4), at(5.5, 1.4), at(9.5, 2.6)]
	hidden_at = rng.randi_range(0, 2)
	for where: Vector3 in hedges:
		add_prop(where, dispatch_call.yaw, {&"leaf": Color(0.07, 0.15, 0.06), &"dark": Color(0.04, 0.09, 0.04)}, func(kit: VehicleMeshKit) -> void:
			for i: int in 5:
				kit.append_mesh(&"leaf" if i % 2 == 0 else &"dark", CarShapeBuilder.rounded_box(Vector3(0.75, 1.15 + 0.1 * float(i % 3), 0.7), 0.25),
						Transform3D(Basis(Vector3.UP, 0.4 * float(i)), Vector3(0.55 * float(i) - 1.1, 0.6, 0.06 * float(i % 2)))))


func arrive() -> void:
	speak("CALL_S_VILLA_OWNER")
	hint("CALL_H_VILLA_SEARCH")
	for i: int in hedges.size():
		spots.append(add_point(hedges[i] + (at(0.0, 1.0) - origin()) * 1.2, "CALL_P_LOOK_BEHIND", 0.8, _look.bind(i)))
	if for_unit:
		_look(hidden_at)


func _look(index: int) -> void:
	looked += 1
	if index != hidden_at:
		partner_says("CALL_S_NOTHING_HERE")
		return
	for i: int in maxi(dispatch_call.suspects_count, 1):
		add_suspect(hedges[index] - (at(0.0, 1.0) - origin()) * (0.9 + 0.3 * float(i)) + Vector3(0.7 * float(i), 0.0, 0.0), {"courage": 0.35, "preferred_flight": &"foot"})
	hint("CALL_H_BURGLARY")
	partner_says("CALL_S_FOUND_HIM", &"meir")


func tick(_delta: float) -> void:
	if not suspects.is_empty() and suspects_settled():
		finish(caught_any())


func unit_jobs() -> Array[Dictionary]:
	var jobs: Array[Dictionary] = []
	for where: Vector3 in hedges:
		jobs.append({"at": where + (at(0.0, 1.0) - origin()) * 1.1, "s": 3.0, "face": where})
	return jobs


func get_bot_action() -> Dictionary:
	if suspects.is_empty():
		for spot: Interactable in spots:
			if spot.enabled:
				return {"do": &"interact", "target": spot}
	return super()
