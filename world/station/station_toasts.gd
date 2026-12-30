class_name StationToasts
extends CanvasLayer
## Short lines on the right side of the screen: an arrest, evidence, money, a room that is ready, a trophy, XP. And
## the big cards: a new chapter, a district that is clean. They wait while a screen is open and never pile up.

const LAYER: int = 24
const WIDTH: float = 360.0
const MARGIN: float = 22.0
const TOP: float = 250.0
const LIFE_S: float = 5.0
const FADE_S: float = 0.35
const MAX_SHOWN: int = 4
const QUEUE_MAX: int = 12
const REPEAT_S: float = 1.5
const XP_MERGE_S: float = 1.2
const CARD_S: float = 5.5
const CARD_FADE_S: float = 0.8
## Lines with a colour of their own (the rest are white).
const COLORS: Dictionary[String, Color] = {
	"NOTICE_DEBT": TabletKit.WARN, "HOTSPOT_ESCAPED": TabletKit.WARN, "HOTSPOT_NOBODY": TabletKit.WARN, "NOTICE_TROPHY": TabletKit.GOLD,
	"HOTSPOT_CLEANED": TabletKit.GOOD, "NOTICE_EVIDENCE": TabletKit.TRUST_BLUE, "NOTICE_ARREST": TabletKit.GOOD,
}
## First mission of a chapter -> its number.
const CHAPTERS: Dictionary[StringName, int] = {&"m_0_1": 0, &"m_1_1": 1, &"m_2_1": 2, &"m_3_1": 3, &"m_4_1": 4, &"m_5_1": 5}

var link: StationLink = null
var column: VBoxContainer = null
var card: TitleCard = null
## Lines that wait: {"text", "color"}.
var queue: Array[Dictionary] = []

var _last_text: String = ""
var _last_text_s: float = 0.0
var _xp_sum: int = 0
var _xp_left_s: float = 0.0
var _cards: Array[Dictionary] = []


func setup(station_link: StationLink) -> void:
	link = station_link
	StationOps.notice.connect(push_key)
	RankSystem.xp_gained.connect(_on_xp)
	RankSystem.xp_lost.connect(func(amount: int, total: int) -> void: _on_xp(-amount, total))
	RankSystem.rank_up.connect(func(rank: int) -> void: push(tr("TOAST_RANK_UP").format({"rank": tr(RankSystem.get_rank_name_key(rank))}), TabletKit.GOLD))
	MissionManager.mission_started.connect(_on_mission_started)
	StationOps.city.clean_morning.connect(_on_clean_morning)
	CaseFiles.lead_opened.connect(_on_lead_opened)
	CaseFiles.board.warrant_granted.connect(func(case_id: StringName, warrant: StringName) -> void:
		push(tr("TOAST_WARRANT_" + String(warrant).to_upper()).format({"boss": tr("BOSS_NICK_" + String(case_id).to_upper())}), TabletKit.GOLD))
	StationOps.inbox.message_added.connect(func(message: Dictionary) -> void: push(tr("TOAST_MESSAGE").format({"from": tr("SENDER_" + str(message["from"]).to_upper())}), TabletKit.SILVER))


func _init() -> void:
	layer = LAYER
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	column = VBoxContainer.new()
	column.layout_direction = Control.LAYOUT_DIRECTION_LTR
	column.anchor_left = 1.0
	column.anchor_right = 1.0
	column.offset_left = -WIDTH - MARGIN
	column.offset_right = -MARGIN
	column.offset_top = TOP
	column.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override(&"separation", 6)
	add_child(column)
	card = TitleCard.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)


## Adds a line by key. Args ending in _key are translated.
func push_key(text_key: String, args: Dictionary) -> void:
	var shown: Dictionary = StationInbox._translate_args(args)
	push(str(args["text"]) if text_key == "PERSON_SAYS" else tr(text_key).format(shown), COLORS.get(text_key, TabletKit.OFF_WHITE))


func push(text: String, color: Color = TabletKit.OFF_WHITE) -> void:
	if text == _last_text and _last_text_s > 0.0:
		return
	_last_text = text
	_last_text_s = REPEAT_S
	queue.append({"text": text, "color": color})
	if queue.size() > QUEUE_MAX:
		queue.pop_front()


## Texts on the screen now, oldest first.
func get_shown_texts() -> PackedStringArray:
	var texts: PackedStringArray = PackedStringArray()
	for child: Node in column.get_children():
		if child is Toast and not child.is_queued_for_deletion():
			texts.append((child as Toast).text)
	return texts


func _on_xp(amount: int, _total: int) -> void:
	_xp_sum += amount
	_xp_left_s = XP_MERGE_S


func _process(delta: float) -> void:
	var real: float = TabletContext.real_delta(delta)
	_last_text_s -= real
	if _xp_sum != 0:
		_xp_left_s -= real
		if _xp_left_s <= 0.0:
			if _xp_sum > 0:
				StationSounds.play(self, StationSounds.CHIME, Constants.BUS_UI, -16.0)
			push(tr("TOAST_XP_PLUS" if _xp_sum > 0 else "TOAST_XP_MINUS").format({"xp": TabletText.number_ltr(absi(_xp_sum))}), TabletKit.TRUST_BLUE if _xp_sum > 0 else TabletKit.WARN)
			_xp_sum = 0
	visible = UIManager.get_top_screen() == &"" and not get_tree().paused and not _is_scene_playing()
	if not visible:
		return
	if not queue.is_empty() and column.get_child_count() < MAX_SHOWN:
		var next: Dictionary = queue.pop_front()
		column.add_child(Toast.create(next["text"], next["color"]))
	if not _cards.is_empty() and not card.is_showing():
		var row: Dictionary = _cards.pop_front()
		card.show_card(row["over"], row["title"], row["under"], row["color"])


## A cut-scene of a mission has the screen for itself.
func _is_scene_playing() -> bool:
	var stage: MissionStage = get_tree().get_first_node_in_group(&"mission_stage") as MissionStage
	return stage != null and stage.scenes != null and stage.scenes.is_playing()


# --- big cards --------------------------------------------------------------------------------------

func show_card(over: String, title: String, under: String, color: Color = TabletKit.GOLD) -> void:
	_cards.append({"over": over, "title": title, "under": under, "color": color})


func _on_mission_started(mission_id: StringName) -> void:
	if not CHAPTERS.has(mission_id) or MissionManager.is_completed(mission_id):
		return
	var chapter: int = CHAPTERS[mission_id]
	if tr("STAGE_CHAPTER_%d" % chapter) != "STAGE_CHAPTER_%d" % chapter:
		# The opening scene of the mission shows the title of the chapter itself.
		return
	show_card(tr("CHAPTER_NUMBER_%d" % chapter), tr("CHAPTER_TITLE_%d" % chapter), tr("CHAPTER_LINE_%d" % chapter))


## The morning after a district became clean: the news, what changed, the grant.
func _on_clean_morning(district: int) -> void:
	show_card(tr(CrimeSystem.get_district_name_key(district)), tr("CLEAN_MORNING_TITLE"), tr("CLEAN_MORNING_%d" % district), TabletKit.GOOD)


func _on_lead_opened(spot_id: StringName, text_key: String) -> void:
	var spot: String = tr(str(StationOps.city.get_spot(spot_id).get("name_key", "")))
	push(tr("TOAST_LEAD").format({"spot": spot}), TabletKit.GOLD)
	if text_key != "" and tr(text_key) != text_key:
		push(tr(text_key).format({"spot": spot}), TabletKit.SILVER)


## One line on a dark card with a coloured edge.
class Toast:
	extends PanelContainer

	var text: String = ""
	var age_s: float = 0.0

	static func create(line: String, color: Color) -> Toast:
		var toast: Toast = Toast.new()
		toast.text = line
		toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var box: StyleBoxFlat = StyleBoxFlat.new()
		box.bg_color = Color(0.03, 0.045, 0.08, 0.82)
		box.set_corner_radius_all(6)
		box.content_margin_left = 12.0
		box.content_margin_right = 14.0
		box.content_margin_top = 7.0
		box.content_margin_bottom = 7.0
		box.border_width_right = 4
		box.border_color = color
		toast.add_theme_stylebox_override(&"panel", box)
		var label: Label = TabletKit.add_paragraph(toast, line, TabletKit.SMALL_SIZE, TabletKit.OFF_WHITE)
		label.text_direction = Control.TEXT_DIRECTION_RTL
		toast.modulate.a = 0.0
		return toast

	func _process(delta: float) -> void:
		age_s += TabletContext.real_delta(delta)
		modulate.a = minf(clampf(age_s / FADE_S, 0.0, 1.0), clampf((LIFE_S - age_s) / FADE_S, 0.0, 1.0))
		if age_s >= LIFE_S:
			queue_free()


## Three lines across the screen between two thin gold rules.
class TitleCard:
	extends Control

	var _over: String = ""
	var _title: String = ""
	var _under: String = ""
	var _color: Color = TabletKit.GOLD
	var _left_s: float = 0.0

	func is_showing() -> bool:
		return _left_s > 0.0

	func show_card(over: String, title: String, under: String, color: Color) -> void:
		_over = over
		_title = title
		_under = under
		_color = color
		_left_s = CARD_S
		queue_redraw()

	func _process(delta: float) -> void:
		if _left_s <= 0.0:
			return
		_left_s -= TabletContext.real_delta(delta)
		queue_redraw()

	func _draw() -> void:
		if _left_s <= 0.0:
			return
		var age: float = CARD_S - _left_s
		var alpha: float = minf(clampf(age / CARD_FADE_S, 0.0, 1.0), clampf(_left_s / CARD_FADE_S, 0.0, 1.0))
		var center_y: float = size.y * 0.36
		var spread: float = lerpf(180.0, 420.0, 1.0 - pow(1.0 - clampf(age / 1.4, 0.0, 1.0), 3.0))
		draw_rect(Rect2(0.0, center_y - 96.0, size.x, 200.0), Color(0.0, 0.0, 0.0, 0.5 * alpha))
		for y: float in [center_y - 60.0, center_y + 52.0]:
			draw_rect(Rect2(size.x * 0.5 - spread, y, spread * 2.0, 2.0), Color(_color, alpha))
		_line(_over, UIManager.get_font(&"ui_bold"), 22, center_y - 70.0, Color(TabletKit.SILVER, alpha))
		_line(_title, UIManager.get_font(&"title_black"), 58, center_y + 26.0, Color(_color, alpha))
		_line(_under, UIManager.get_font(&"ui"), 22, center_y + 86.0, Color(TabletKit.OFF_WHITE, alpha))

	func _line(text: String, font: Font, font_size: int, y: float, color: Color) -> void:
		var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
		draw_string(font, Vector2((size.x - width) * 0.5, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color, TextServer.JUSTIFICATION_NONE, TextServer.DIRECTION_RTL)
