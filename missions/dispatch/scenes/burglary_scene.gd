extends CallScene
## Call 3: a burglary in progress. A siren in the last street warns the burglars, so they run before he is there; without
## it they are still at the door with their bag, and a neighbour points at them.

const SIREN_WARN_M: float = 130.0

var neighbour: SceneActor = null
var warned: bool = false
var bag: Node3D = null


func build() -> void:
	neighbour = add_man(at(-9.0, 2.0), facing_yaw(at(-9.0, 2.0), at(0.0, 0.0)))
	for i: int in maxi(dispatch_call.suspects_count, 1):
		add_suspect(at(1.8 * float(i) - 0.4, -0.2), {"preferred_flight": &"foot", "courage": 0.35 + 0.1 * float(i), "yaw": dispatch_call.yaw + PI})
	bag = add_prop(at(1.0, 0.4), dispatch_call.yaw, {&"cloth": Color(0.12, 0.13, 0.12), &"strap": Color(0.05, 0.05, 0.05)}, func(kit: VehicleMeshKit) -> void:
		kit.append_mesh(&"cloth", CarShapeBuilder.rounded_box(Vector3(0.65, 0.32, 0.34), 0.1), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.17, 0.0)))
		kit.add_box(&"strap", Vector3(0.3, 0.03, 0.04), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.36, 0.0))))
	add_prop(at(0.2, -1.35), dispatch_call.yaw, {&"glass": Color(0.55, 0.65, 0.68)}, func(kit: VehicleMeshKit) -> void:
		for i: int in 9:
			kit.add_box(&"glass", Vector3(0.06 + 0.02 * float(i % 3), 0.006, 0.05), Transform3D(Basis(Vector3.UP, float(i)), Vector3(0.16 * float(i % 5) - 0.3, 0.01, 0.12 * float(i / 3)))))


func step(delta: float) -> void:
	super(delta)
	if warned or for_unit or done:
		return
	var ride: Node3D = director.get_player_vehicle()
	if ride != null and ride.has_method(&"is_siren_on") and ride.call(&"is_siren_on") == true and player_distance(origin()) < SIREN_WARN_M:
		warned = true
		partner_says("CALL_S_SIREN_WARNED")
		for node: Node3D in suspects:
			var man: Suspect = node as Suspect
			if man != null and is_instance_valid(man) and man.arrestable.state == ArrestableComponent.State.FREE:
				man.gather_facts(director.get_player_position())
				man.arrestable.force_state(ArrestableComponent.State.FLEEING)


func arrive() -> void:
	speak("CALL_S_NEIGHBOUR_THERE")
	hint("CALL_H_BURGLARY")


func tick(_delta: float) -> void:
	if suspects_settled():
		finish(caught_any())


func get_bot_action() -> Dictionary:
	for node: Node3D in suspects:
		if is_instance_valid(node) and (node as Suspect).is_at_large():
			return {"do": &"arrest", "target": node}
	return BOT_WAIT
