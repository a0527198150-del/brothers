class_name ScreenWitness
extends StationScreen
## Talking to a passer-by (partE §5.7): a face, three questions, and what he is ready to say.

const FACE_SIZE: Vector2i = Vector2i(300, 360)

var talk: WitnessTalk = null
var look: HumanLook = null
var result_id: String = ""
var _answers: VBoxContainer = null
var _buttons: VBoxContainer = null


func get_screen_id() -> StringName:
	return &"witness_talk"


func get_title_key() -> String:
	return "WITNESS_TITLE"


func shows_money() -> bool:
	return false


func _build_body() -> void:
	_subtitle.text = tr("WITNESS_TRUST").format({"district": tr(CrimeSystem.get_district_name_key(talk.district)), "trust": tr(CrimeSystem.get_trust_tier_name_key(CrimeSystem.get_trust_tier(talk.district)))})
	_subtitle.visible = true
	var row: HBoxContainer = TabletKit.add_row(body, 18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var card: PanelContainer = TabletKit.add_card(row, Color(0.2, 0.23, 0.28), 6)
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var face: PortraitView = PortraitView.create(PortraitView.SCENE_PHOTO, FACE_SIZE)
	card.add_child(face)
	if look == null:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = talk.look_seed
		look = HumanLook.random_civilian(rng)
	face.show_look(look)
	var column: VBoxContainer = TabletKit.add_column(row, 12)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_answers = TabletKit.add_column(column, 10)
	_answers.size_flags_vertical = Control.SIZE_EXPAND_FILL
	TabletKit.add_paragraph(_answers, tr("WITNESS_HELLO_%d" % clampi(talk.tier, 0, 3)), TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE)
	_buttons = TabletKit.add_column(column, 8)


func refresh() -> void:
	TabletKit.clear_children(_buttons)
	if talk.is_done():
		var end_key: String = "WITNESS_END_MEET" if talk.scared else "WITNESS_END_USEFUL" if talk.get_points() > 0 else "WITNESS_END_NOTHING"
		TabletKit.add_paragraph(_buttons, tr(end_key), TabletKit.TEXT_SIZE, TabletKit.GOLD)
		var ok: Button = TabletKit.add_button(_buttons, tr("STATION_OK"), TabletKit.TEXT_SIZE)
		ok.pressed.connect(close)
		return
	for question: StringName in talk.get_questions():
		var button: Button = TabletKit.add_button(_buttons, tr("WITNESS_ASK_" + String(question).to_upper()), TabletKit.TEXT_SIZE)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.disabled = talk.asked.has(question)
		button.set_meta(&"question", question)
		button.pressed.connect(_ask.bind(question))


func _ask(question: StringName) -> void:
	var answer: String = talk.ask(question)
	TabletKit.add_text(_answers, tr("WITNESS_ASK_" + String(question).to_upper()), TabletKit.SMALL_SIZE, TabletKit.SILVER)
	TabletKit.add_paragraph(_answers, answer, TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE)
	refresh()
	focus_first.call_deferred()


func focus_first() -> void:
	var control: Control = find_focusable(_buttons)
	if is_open and control != null:
		control.grab_focus()


func _on_closing() -> void:
	result_id = CaseFiles.finish_witness_talk(talk)
