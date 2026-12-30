class_name ScreenCeremony
extends StationScreen
## The promotion ceremony (partD "טקס עלייה בדרגה"): in the lobby, in dress uniform, Graves (and after his arrest the
## Mayor) hands over the new badge, says one line, and a card shows what opened. Enter / E goes on.

const STAGE_SIZE: Vector2i = Vector2i(640, 404)
const BADGE_AT_S: float = 1.6
const LIST_AT_S: float = 2.8
const LARGE: Array[StringName] = [&"large", &"huge"]

var rank: int = 2
var stage: PortraitView = null
var speaker: HumanModel = null

var _elapsed: float = 0.0
var _pinned: bool = false
var _line: Label = null
var _card: VBoxContainer = null
var _confetti: Confetti = null


func get_screen_id() -> StringName:
	return &"station_ceremony"


func get_title_key() -> String:
	return "CEREMONY_TITLE"


func shows_money() -> bool:
	return false


## Who hands over the badge now: Graves until everybody knows who he is.
static func get_speaker() -> StringName:
	return &"mayor" if MissionManager.is_completed(&"m_5_7") or StationData.is_boss_arrested(&"shadow") else &"graves"


func _build_body() -> void:
	_elapsed = 0.0
	_pinned = false
	StationSounds.play(self, StationSounds.FANFARE, Constants.BUS_UI, -6.0)
	_subtitle.text = tr("CEREMONY_SUB").format({"rank": TabletText.number_ltr(rank)})
	_subtitle.visible = true
	var row: HBoxContainer = TabletKit.add_row(body, 18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left: VBoxContainer = TabletKit.add_column(row, 12)
	var glass: PanelContainer = TabletKit.add_card(left, Color(0.03, 0.04, 0.07), 4)
	glass.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	stage = PortraitView.create(PortraitView.SCENE_STAGE, STAGE_SIZE)
	glass.add_child(stage)
	stage.show_look(_player_look(rank - 1))
	speaker = stage.add_man(_speaker_look(), Vector3(-1.02, 0.0, 0.12), -0.95, HumanModel.Pose.STAND_WORK)
	stage.model.rotation.y = 0.5
	_confetti = Confetti.new()
	_confetti.clip_contents = true
	_confetti.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confetti.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_confetti)
	var column: VBoxContainer = TabletKit.add_column(row, 12)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	TabletKit.add_text(column, tr(RankSystem.get_rank_name_key(rank)), TabletKit.BIG_SIZE, TabletKit.GOLD, &"title_black")
	TabletKit.add_text(column, tr("SENDER_" + String(get_speaker()).to_upper()), TabletKit.SMALL_SIZE, TabletKit.SILVER, &"ui_bold")
	_line = TabletKit.add_paragraph(column, "\"%s\"" % tr("CEREMONY_LINE_%d" % rank), 23, TabletKit.OFF_WHITE)
	_card = TabletKit.add_column(column, 6)
	_card.modulate.a = 0.0
	TabletKit.add_text(_card, tr("CEREMONY_OPENED"), TabletKit.TEXT_SIZE, TabletKit.GOLD, &"ui_bold")
	_card_row("CEREMONY_NEW_BADGE", tr("CEREMONY_BADGE_%d" % rank))
	_card_row("CEREMONY_NEW_ITEM", tr("CEREMONY_ITEM_%d" % rank))
	_card_row("CEREMONY_NEW_PERK", tr("CEREMONY_PERK_%d" % rank))
	for unlock_id: StringName in RankSystem.get_unlocks_for_rank(rank):
		_card_row("CEREMONY_NEW_UNLOCK", tr(RankSystem.get_unlock_name_key(unlock_id)))
	var done: Button = TabletKit.add_button(left, tr("CEREMONY_THANKS"), TabletKit.TEXT_SIZE)
	done.pressed.connect(close)


func _card_row(name_key: String, value: String) -> void:
	var card: PanelContainer = TabletKit.add_card(_card, TabletKit.CARD, 6)
	var row: HBoxContainer = TabletKit.add_row(card, 10)
	var name: Label = TabletKit.add_text(row, tr(name_key), TabletKit.SMALL_SIZE, TabletKit.DIM)
	name.custom_minimum_size = Vector2(80.0, 0.0)
	TabletKit.add_paragraph(row, value, TabletKit.SMALL_SIZE, TabletKit.OFF_WHITE)


## The player in dress uniform (his own face), with the badge of [param badge_rank].
func _player_look(badge_rank: int) -> HumanLook:
	var look: HumanLook = null
	var player: Node = world.get(&"player") as Node if is_instance_valid(world) else null
	if is_instance_valid(player) and player.get(&"look") is HumanLook:
		look = (player.get(&"look") as HumanLook).duplicate() as HumanLook
	if look == null:
		look = HumanLook.police_officer()
	StationOps.wardrobe.apply_to_look(look, badge_rank)
	if RankSystem.get_ceremony_size(rank) in LARGE:
		look.outfit = HumanLook.Outfit.POLICE
		look.shirt_color = Color("#f1f1ec") if rank >= 20 else Color("#24367a")
		look.pants_color = look.shirt_color
		look.has_jacket = false
		look.gold_trim = true
		look.gold_hat = true
		look.hat = HumanLook.Hat.POLICE_CAP
		look.insignia_rank = badge_rank
	look.medals = WardrobeMedals.get_colors(StationOps.get_medals())
	return look


static func _speaker_look() -> HumanLook:
	if get_speaker() == &"mayor":
		return PeopleLooks.mayor()
	return PeopleLooks.graves()


func handle_screen_input(event: InputEvent) -> bool:
	if event.is_action_pressed(&"interact"):
		if _elapsed < LIST_AT_S:
			_elapsed = LIST_AT_S
		else:
			close()
		return true
	return false


func _live(real_delta: float) -> void:
	_elapsed += real_delta
	_line.visible_characters = int(_elapsed * 34.0) if _elapsed * 34.0 < float(_line.text.length()) else -1
	if not _pinned and _elapsed >= BADGE_AT_S:
		_pinned = true
		stage.show_look(_player_look(rank))
		stage.model.rotation.y = 0.5
		speaker.set_pose(HumanModel.Pose.LOCOMOTION)
		_confetti.active = RankSystem.get_ceremony_size(rank) in LARGE
		_flash = 0.4
	if _pinned:
		# He turns to the room with the new badge.
		stage.model.rotation.y = lerpf(stage.model.rotation.y, 0.0, clampf(real_delta * 2.0, 0.0, 1.0))
	_card.modulate.a = clampf((_elapsed - LIST_AT_S) / 0.5, 0.0, 1.0)
	_flash = maxf(_flash - real_delta, 0.0)
	stage.self_modulate = Color.WHITE.lerp(Color(1.7, 1.7, 1.7), _flash)


var _flash: float = 0.0


## Paper confetti in the city's colours, for the big ranks.
class Confetti:
	extends Control

	const COUNT: int = 90
	const COLORS: Array[Color] = [Color("#D4A72C"), Color("#1F5FD6"), Color("#F2F2EE"), Color("#C0C6CE")]

	var active: bool = false
	var _time: float = 0.0

	func _process(delta: float) -> void:
		if active:
			_time += TabletContext.real_delta(delta)
			queue_redraw()

	func _draw() -> void:
		if not active:
			return
		for index: int in COUNT:
			var x: float = fposmod(float(index) * 73.7, size.x)
			var y: float = _time * (70.0 + float(index % 7) * 16.0) - float(index % 13) * 34.0
			if y < 0.0 or y > size.y:
				continue
			var angle: float = _time * (2.0 + float(index % 5)) + float(index)
			draw_set_transform(Vector2(x + sin(_time * 1.7 + float(index)) * 14.0, y), angle, Vector2(1.0, absf(cos(angle)) * 0.9 + 0.1))
			draw_rect(Rect2(-4.0, -2.5, 8.0, 5.0), COLORS[index % COLORS.size()])
		draw_set_transform(Vector2.ZERO)
