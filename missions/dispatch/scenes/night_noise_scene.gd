extends CallScene
## Call 19: loud music at night on the pavement. Talk to the group; the way he asks matters: politely, or with a warning.
## No arrest, the neighbour upstairs can sleep.

const TOO_LOUD_AGAIN_S: float = 6.0

var group: Array[SceneActor] = []
var box: Node3D = null
var music: AudioStreamPlayer3D = null
var asked: int = 0
var off: Interactable = null
var neighbour: SceneActor = null


func build() -> void:
	for i: int in 3:
		var angle: float = TAU * float(i) / 3.0
		var where: Vector3 = at(cos(angle) * 1.5, 0.6 + sin(angle) * 1.0)
		var man: SceneActor = add_man(where, facing_yaw(where, at(0.0, 0.6)))
		man.set_rest_pose(HumanModel.Pose.TALK if i != 1 else HumanModel.Pose.SHOUT)
		group.append(man)
	box = add_prop(at(0.0, -0.5), dispatch_call.yaw, {&"case": Color(0.06, 0.06, 0.07), &"cone": Color(0.2, 0.2, 0.22), &"light": Color(0.1, 0.65, 0.3)}, func(kit: VehicleMeshKit) -> void:
		kit.append_mesh(&"case", CarShapeBuilder.rounded_box(Vector3(0.7, 0.36, 0.24), 0.04), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.2, 0.0)))
		for side: float in [1.0, -1.0]:
			kit.add_cylinder(&"cone", 0.12, 0.03, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0.2 * side, 0.2, 0.125)), 16)
		kit.add_box(&"light", Vector3(0.1, 0.03, 0.01), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 0.125))))
	music = AudioStreamPlayer3D.new()
	music.bus = Constants.BUS_SFX
	music.unit_size = 5.0
	music.max_distance = 60.0
	music.position = at(0.0, -0.5)
	music.stream = _beat()
	add_child(music)
	if music.stream != null and DisplayServer.get_name() != "headless":
		music.play()


## A thump-thump loop made in code (instrumental, no voices).
static func _beat() -> AudioStreamWAV:
	var rate: int = 11025
	var length: int = rate * 2
	var data: PackedByteArray = PackedByteArray()
	data.resize(length * 2)
	for i: int in length:
		var t: float = float(i) / float(rate)
		var beat: float = fmod(t, 0.5)
		var kick: float = sin(TAU * (62.0 - 40.0 * beat) * beat) * exp(-beat * 9.0)
		var note: float = [110.0, 110.0, 146.8, 98.0][int(t / 0.5) % 4]
		var bass: float = signf(sin(TAU * note * t)) * 0.16 * exp(-fmod(t, 0.25) * 6.0)
		data.encode_s16(i * 2, int(clampf(kick * 0.7 + bass, -1.0, 1.0) * 26000.0))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = length
	return wav


func arrive() -> void:
	hint("CALL_H_NOISE")
	add_talk(group[0], "CALL_P_ASK_QUIET", _ask)


func _ask() -> void:
	asked += 1
	var trust: float = CrimeSystem.get_trust(dispatch_call.district)
	if asked == 1 and trust < 60.0 and not for_unit:
		speak("CALL_S_NOISE_LAUGH")
		hint("CALL_H_NOISE_WARN")
		add_talk(group[1], "CALL_P_WARN", _ask)
		return
	speak("CALL_S_NOISE_SORRY")
	hint("CALL_H_NOISE_OFF")
	off = add_point(at(0.0, 0.0), "CALL_P_TURN_OFF", 0.5, _quiet)
	if for_unit:
		_quiet()


func _quiet() -> void:
	music.stop()
	for i: int in group.size():
		group[i].set_rest_pose(HumanModel.Pose.LOCOMOTION)
		group[i].walk_to(at(-14.0 + 13.0 * float(i), 1.6))
	speak("CALL_S_NOISE_THANKS")
	finish(true)


func unit_jobs() -> Array[Dictionary]:
	return [{"at": at(1.8, 1.8), "s": 7.0, "pose": HumanModel.Pose.TALK, "face": at(0.0, 0.6), "then": func() -> void:
			asked = 1
			_ask()}]


func get_bot_action() -> Dictionary:
	if off != null:
		return {"do": &"interact", "target": off}
	var man: SceneActor = group[0] if asked == 0 else group[1]
	return {"do": &"interact", "target": man.talk} if man.talk != null and man.talk.enabled else BOT_WAIT
