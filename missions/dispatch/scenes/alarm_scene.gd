extends CallScene
## Call 9: an alarm in a shop or a bank. The officer checks door, side window and back yard; sometimes it was a cat, and
## sometimes a burglar runs out.

const FALSE_CHANCE: float = 0.45

var false_alarm: bool = false
var where_is_he: int = 0
var checked: int = 0
var spots: Array[Interactable] = []
var lamp: OmniLight3D = null
var burglar: Suspect = null
var bell: AudioStreamPlayer3D = null


func build() -> void:
	false_alarm = rng.randf() < FALSE_CHANCE
	where_is_he = rng.randi_range(1, 2)
	lamp = OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.25, 0.1)
	lamp.omni_range = 9.0
	lamp.position = at(0.0, 0.3) + Vector3.UP * 3.0
	add_child(lamp)
	add_prop(at(0.0, -1.2) + Vector3.UP * 2.9, dispatch_call.yaw, {&"box": Color(0.75, 0.1, 0.06)}, func(kit: VehicleMeshKit) -> void:
		kit.append_mesh(&"box", CarShapeBuilder.rounded_box(Vector3(0.3, 0.36, 0.14), 0.04), Transform3D.IDENTITY))
	bell = AudioStreamPlayer3D.new()
	bell.bus = Constants.BUS_SFX
	bell.unit_size = 6.0
	bell.max_distance = 70.0
	if ResourceLoader.exists("res://audio/radio/radio_beep.wav"):
		bell.stream = load("res://audio/radio/radio_beep.wav") as AudioStream
	bell.position = lamp.position
	add_child(bell)


func step(delta: float) -> void:
	super(delta)
	lamp.light_energy = 2.2 if fmod(time_s, 1.0) < 0.5 and not done else 0.0
	if not done and not bell.playing and bell.stream != null and fmod(time_s, 1.0) < 0.1:
		bell.play()


func arrive() -> void:
	hint("CALL_H_ALARM", {"n": 0})
	var places: Array[Vector3] = [at(0.0, 0.4), at(-6.0, 0.4), at(6.5, 0.4)]
	var keys: Array[String] = ["CALL_P_CHECK_DOOR", "CALL_P_CHECK_WINDOW", "CALL_P_CHECK_YARD"]
	for i: int in 3:
		spots.append(add_point(places[i], keys[i], 1.2, _checked.bind(i, places[i])))
	if for_unit and not false_alarm:
		_run_out(places[where_is_he])


func _checked(index: int, place: Vector3) -> void:
	checked += 1
	hint("CALL_H_ALARM", {"n": checked})
	if not false_alarm and index == where_is_he:
		_run_out(place)
		return
	if checked >= 3:
		speak("CALL_S_ALARM_CAT", {}, &"rafi")
		finish(true)
	else:
		partner_says("CALL_S_NOTHING_HERE")


func _run_out(place: Vector3) -> void:
	for spot: Interactable in spots:
		spot.enabled = false
	burglar = add_suspect(place + (at(0.0, -1.0) - origin()) * 0.8, {"courage": 0.3, "preferred_flight": &"foot"}) as Suspect
	hint("CALL_H_ALARM_RUN")
	partner_says("CALL_S_FOUND_HIM", &"meir")


func tick(_delta: float) -> void:
	if burglar != null and suspects_settled():
		finish(caught_any())


func unit_jobs() -> Array[Dictionary]:
	return [{"at": at(0.0, 0.6), "s": 4.0, "face": at(0.0, -2.0)}, {"at": at(-6.0, 0.6), "s": 4.0, "face": at(-6.0, -2.0)}, {"at": at(6.5, 0.6), "s": 4.0, "face": at(6.5, -2.0)}]


func get_bot_action() -> Dictionary:
	if burglar != null:
		return {"do": &"arrest", "target": burglar} if is_instance_valid(burglar) and burglar.is_at_large() else BOT_WAIT
	for spot: Interactable in spots:
		if spot.enabled:
			return {"do": &"interact", "target": spot}
	return BOT_WAIT
