extends CallScene
## Call 18: two grown-ups spray a wall, sometimes over a street camera. Arrest them; the sprayed camera is wiped clean
## ($200 from the station when it is one of ours, otherwise the lens of a shop camera).

var men: Array[Suspect] = []
var camera_id: StringName = &""
var wipe: Interactable = null
var wiped: bool = false


func build() -> void:
	for i: int in 2:
		men.append(add_suspect(at(-0.9 + 2.2 * float(i), 0.0), {"courage": 0.2, "preferred_flight": &"foot", "yaw": dispatch_call.yaw + PI, "archetype": &"thief"}) as Suspect)
	var colors: Array[Color] = [Color(0.85, 0.1, 0.35), Color(0.1, 0.5, 0.85), Color(0.95, 0.75, 0.05)]
	add_prop(at(0.0, -1.42), dispatch_call.yaw, {&"a": colors[0], &"b": colors[1], &"c": colors[2]}, func(kit: VehicleMeshKit) -> void:
		var ids: Array[StringName] = [&"a", &"b", &"c"]
		for i: int in 14:
			var t: float = float(i) * 0.75
			kit.add_box(ids[i / 5 % 3], Vector3(0.62, 0.13, 0.012), Transform3D(Basis(Vector3.BACK, sin(t) * 1.2), Vector3(-1.9 + 0.29 * float(i), 1.35 + 0.35 * sin(t * 1.7), 0.0))))
	if rng.randf() < 0.45:
		camera_id = _camera_near()


func _camera_near() -> StringName:
	for id: StringName in CameraSystem.installed:
		if CameraSystem.get_point_position(id).distance_to(origin()) < 70.0:
			return id
	return &""


func arrive() -> void:
	hint("CALL_H_GRAFFITI")
	partner_says("CALL_S_GRAFFITI_PARTNER")
	if camera_id != &"":
		CameraSystem.break_camera(camera_id)
	wipe = add_point(at(3.6, 0.2), "CALL_P_WIPE_LENS", 3.0, func() -> void:
		wiped = true
		if camera_id != &"":
			CameraSystem.repair_camera(camera_id, false)
		speak("CALL_S_LENS_CLEAN", {}, &"dispatch"))
	add_prop(at(3.6, -1.3) + Vector3.UP * 2.6, dispatch_call.yaw, {&"white": Color(0.8, 0.8, 0.78), &"paint": Color(0.85, 0.1, 0.35)}, func(kit: VehicleMeshKit) -> void:
		kit.append_mesh(&"white", CarShapeBuilder.rounded_box(Vector3(0.12, 0.12, 0.3), 0.03), Transform3D(Basis(Vector3.RIGHT, 0.3), Vector3.ZERO))
		kit.add_cylinder(&"paint", 0.05, 0.03, Transform3D(Basis(Vector3.RIGHT, PI * 0.5 + 0.3), Vector3(0.0, -0.05, 0.16)), 10))


func tick(_delta: float) -> void:
	if suspects_settled() and not done:
		if wiped or for_unit or not caught_any():
			finish(caught_any())
		else:
			hint("CALL_H_GRAFFITI_LENS")


func get_bot_action() -> Dictionary:
	for man: Suspect in men:
		if is_instance_valid(man) and man.is_at_large():
			return {"do": &"arrest", "target": man}
	return {"do": &"interact", "target": wipe} if wipe.enabled else BOT_WAIT
