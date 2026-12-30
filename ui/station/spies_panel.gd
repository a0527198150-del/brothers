class_name SpiesPanel
extends VBoxContainer
## The boys' network as cards: name and nickname, trust stars, cover (how often he was seen), what he does now and
## the task buttons. Below: yesterday's report, tonight's rumour and the freight train.

signal changed
signal notice(text: String)

const STARS: int = 5
const COVER_WARN: float = 70.0


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_theme_constant_override(&"separation", 8)


func _ready() -> void:
	if CaseFiles.spies.boys.is_empty():
		TabletKit.add_paragraph(self, tr("SPIES_NONE"), TabletKit.TEXT_SIZE)
	for spy_id: StringName in CaseFiles.spies.get_ids():
		_add_boy(spy_id)
	_add_report()


func _add_boy(spy_id: StringName) -> void:
	var info: Dictionary = CaseFiles.spies.get_info(spy_id)
	if not CaseFiles.spies.is_recruited(spy_id):
		return
	var boy: Dictionary = CaseFiles.spies.get_boy(spy_id)
	var card: PanelContainer = TabletKit.add_card(self, TabletKit.CARD, TabletKit.ROW_PADDING)
	var column: VBoxContainer = TabletKit.add_column(card, 4)
	var row: HBoxContainer = TabletKit.add_row(column, 10)
	TabletKit.add_text(row, "%s \"%s\"" % [tr(str(info["name_key"])), tr(str(info["nick_key"]))], TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE, &"ui_bold")
	var level: int = StationData.i(boy["level"])
	TabletKit.add_text(row, "★".repeat(level) + "☆".repeat(STARS - level), TabletKit.SMALL_SIZE, TabletKit.GOLD)
	TabletKit.add_text(row, tr(CrimeSystem.get_district_name_key(StationData.i(info["district"]))), TabletKit.SMALL_SIZE, TabletKit.DIM)
	TabletKit.add_spacer(row)
	TabletKit.add_text(row, tr("SPIES_COVER"), TabletKit.TINY_SIZE, TabletKit.DIM)
	var cover: float = StationData.f(boy["cover"])
	TabletKit.add_bar(row, cover / 100.0, TabletKit.WARN if cover >= COVER_WARN * 0.6 else TabletKit.GOOD, 120.0)
	TabletKit.add_paragraph(column, tr(str(info["special_key"])), TabletKit.TINY_SIZE)
	var task: Dictionary = StationData.dict(boy["task"])
	if not task.is_empty():
		TabletKit.add_text(column, tr("SPIES_BUSY").format({"task": tr("SPY_TASK_" + str(task["id"]).to_upper()), "time": TabletText.ltr(StationData.clock_text(StationData.f(task["ready_h"])))}), TabletKit.SMALL_SIZE, TabletKit.GOLD)
		return
	if StationData.b(boy["resting"]):
		TabletKit.add_text(column, tr("SPIES_RESTING"), TabletKit.SMALL_SIZE, TabletKit.WARN)
		return
	var tasks: HBoxContainer = TabletKit.add_row(column, 6)
	for value: Variant in CaseFiles.spies.get_tasks():
		var row_task: Dictionary = value
		var task_id: StringName = StringName(str(row_task["id"]))
		var district: int = StationData.i(info["district"])
		var block: StringName = CaseFiles.spies.get_task_block(spy_id, task_id, district)
		if block == SpyNetwork.BLOCK_ONCE:
			continue
		var button: Button = TabletKit.add_button(tasks, tr(str(row_task["name_key"])), TabletKit.TINY_SIZE)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.tooltip_text = tr(str(row_task["note_key"]))
		button.disabled = block != &""
		button.set_meta(&"spy_task", "%s:%s" % [spy_id, task_id])
		button.pressed.connect(func() -> void:
			if CaseFiles.spies.start_task(spy_id, task_id, district):
				notice.emit(tr("SPIES_SENT").format({"name": tr(str(info["name_key"]))}))
				changed.emit())
	var why: StringName = CaseFiles.spies.get_task_block(spy_id, &"observe", StationData.i(info["district"]))
	if why != &"":
		TabletKit.add_text(column, tr("SPIES_BLOCK_" + String(why).to_upper()), TabletKit.TINY_SIZE, TabletKit.WARN)


func _add_report() -> void:
	if CaseFiles.spies.reports.is_empty():
		return
	var report: Dictionary = CaseFiles.spies.reports[0]
	var card: PanelContainer = TabletKit.add_card(self, Color(0.96, 0.94, 0.86), 14)
	var column: VBoxContainer = TabletKit.add_column(card, 6)
	TabletKit.add_text(column, "%s · %s" % [tr("MSG_SPY_REPORT"), tr("TABLET_DAY").format({"day": TabletText.number_ltr(StationData.i(report["day"]))})], TabletKit.TEXT_SIZE, StationScreen.INK, &"title")
	for value: Variant in StationData.list(report["lines"]):
		var line: Dictionary = value
		TabletKit.add_paragraph(column, tr(str(line["key"])).format(StationInbox._translate_args(StationData.dict(line["args"]))), TabletKit.SMALL_SIZE, StationScreen.INK)
