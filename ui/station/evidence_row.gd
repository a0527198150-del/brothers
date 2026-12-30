class_name EvidenceRow
extends RefCounted
## One piece of evidence as a row (lab, tablet) and as a small picture (board, interrogation).

const KIND_COLORS: Dictionary = {
	"fingerprint": Color("#6fa8dc"), "clip": Color("#8fdcff"), "document": Color("#e0c27a"), "phone": Color("#b8a4e3"), "testimony": Color("#9fd4a3"),
	"photo": Color("#e8e4d8"), "object": Color("#d59a6a"),
}


## Adds the row of [param item]. [param on_test] (evidence id) is offered for what still needs the lab.
static func add(parent: Control, item: Dictionary, on_test: Callable = Callable()) -> PanelContainer:
	var card: PanelContainer = TabletKit.add_card(parent, TabletKit.CARD, TabletKit.ROW_PADDING)
	var row: HBoxContainer = TabletKit.add_row(card, 12)
	var icon: KindIcon = KindIcon.new()
	icon.kind = str(item["kind"])
	row.add_child(icon)
	var column: VBoxContainer = TabletKit.add_column(row, 1)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title: HBoxContainer = TabletKit.add_row(column, 8)
	TabletKit.add_text(title, StationData.text(str(item["name_key"])), TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE, &"ui_bold")
	if not StationData.b(item["read"]):
		TabletKit.add_text(title, StationData.text("TABLET_NEW"), TabletKit.TINY_SIZE, TabletKit.GOLD, &"ui_bold")
	TabletKit.add_paragraph(column, StationData.text(str(item["note_key"])), TabletKit.TINY_SIZE, TabletKit.SILVER)
	TabletKit.add_text(column, get_source_text(item), TabletKit.TINY_SIZE, TabletKit.DIM)
	var side: VBoxContainer = TabletKit.add_column(row, 3)
	side.custom_minimum_size = Vector2(170.0, 0.0)
	side.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if str(item["case"]) != "":
		TabletKit.add_text(side, StationData.text("EVIDENCE_CASE").format({"boss": StationData.text("BOSS_NICK_" + str(item["case"]).to_upper())}), TabletKit.TINY_SIZE, TabletKit.SILVER)
	match StringName(str(item["lab"])):
		EvidenceStore.LAB_WAITING:
			if on_test.is_valid():
				var button: Button = TabletKit.add_button(side, StationData.text("LAB_SEND"))
				button.set_meta(&"evidence", str(item["id"]))
				button.pressed.connect(on_test.bind(str(item["id"])))
				TabletKit.add_text(side, ScreenLab.get_time_text(CaseFiles.lab.get_test_hours(item)), TabletKit.TINY_SIZE, TabletKit.DIM)
			else:
				TabletKit.add_text(side, StationData.text("LAB_STATE_WAITING"), TabletKit.SMALL_SIZE, TabletKit.WARN)
		EvidenceStore.LAB_WORKING:
			TabletKit.add_text(side, StationData.text("LAB_STATE_WORKING"), TabletKit.SMALL_SIZE, TabletKit.GOLD)
		EvidenceStore.LAB_NO_MATCH:
			TabletKit.add_text(side, StationData.text("LAB_STATE_NO_MATCH"), TabletKit.SMALL_SIZE, TabletKit.DIM)
		_:
			TabletKit.add_text(side, StationData.text("EVIDENCE_POINTS").format({"points": TabletText.ltr("+%d" % StationData.i(item["points"]))}), TabletKit.SMALL_SIZE, TabletKit.GOOD, &"ui_bold")
	return card


## "kind · place · day · found by".
static func get_source_text(item: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray([StationData.text("EVIDENCE_KIND_" + str(item["kind"]).to_upper())])
	var place: String = EvidenceStore.get_place_text(item)
	if place != "":
		parts.append(place)
	parts.append(StationData.text("EVIDENCE_WHEN").format({"day": TabletText.number_ltr(StationData.i(item["day"])), "time": TabletText.ltr(StationData.clock_text(StationData.f(item["hour"])))}))
	parts.append(StationData.text("EVIDENCE_FINDER").format({"name": StationData.text(str(item["finder_key"]))}))
	if str(item["plate"]) != "":
		parts.append(StationData.text("EVIDENCE_PLATE").format({"plate": TabletText.ltr(str(item["plate"]))}))
	return "  ·  ".join(parts)


## Drawn picture of an evidence kind.
class KindIcon:
	extends Control

	var kind: String = "object"

	func _init() -> void:
		custom_minimum_size = Vector2(46.0, 46.0)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		EvidenceRow.draw_kind(self, Rect2(Vector2.ZERO, Vector2(46.0, 46.0)), kind)


## Draws the picture of [param kind] into [param rect] of [param canvas].
static func draw_kind(canvas: CanvasItem, rect: Rect2, kind: String) -> void:
	var color: Color = KIND_COLORS.get(kind, Color.WHITE)
	canvas.draw_rect(rect, color.darkened(0.72))
	canvas.draw_rect(rect, color.darkened(0.2), false, 1.5)
	var c: Vector2 = rect.get_center()
	var s: float = rect.size.x / 46.0
	match kind:
		"fingerprint":
			for ring: int in 5:
				canvas.draw_arc(c + Vector2(0.0, 4.0 * s), (4.0 + float(ring) * 3.6) * s, -PI * 1.1, PI * 0.15, 18, color, 1.8 * s, true)
		"clip":
			canvas.draw_rect(Rect2(c + Vector2(-15.0, -9.0) * s, Vector2(22.0, 17.0) * s), color)
			canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(8.0, -1.0) * s, c + Vector2(16.0, -8.0) * s, c + Vector2(16.0, 7.0) * s]), color)
		"document":
			canvas.draw_rect(Rect2(c + Vector2(-11.0, -15.0) * s, Vector2(22.0, 30.0) * s), color)
			for line: int in 5:
				canvas.draw_line(c + Vector2(-7.0, -9.0 + 4.6 * float(line)) * s, c + Vector2(7.0 if line < 4 else 1.0, -9.0 + 4.6 * float(line)) * s, color.darkened(0.6), 1.6 * s)
		"phone":
			canvas.draw_rect(Rect2(c + Vector2(-8.0, -15.0) * s, Vector2(16.0, 30.0) * s), color)
			canvas.draw_rect(Rect2(c + Vector2(-6.0, -11.0) * s, Vector2(12.0, 20.0) * s), color.darkened(0.65))
		"testimony":
			canvas.draw_rect(Rect2(c + Vector2(-15.0, -12.0) * s, Vector2(30.0, 18.0) * s), color)
			canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(-6.0, 5.0) * s, c + Vector2(4.0, 5.0) * s, c + Vector2(-8.0, 14.0) * s]), color)
			for dot: int in 3:
				canvas.draw_circle(c + Vector2(-7.0 + 7.0 * float(dot), -3.0) * s, 2.0 * s, color.darkened(0.6))
		"photo":
			canvas.draw_rect(Rect2(c + Vector2(-14.0, -15.0) * s, Vector2(28.0, 30.0) * s), color)
			canvas.draw_rect(Rect2(c + Vector2(-11.0, -12.0) * s, Vector2(22.0, 19.0) * s), Color(0.2, 0.24, 0.3))
			canvas.draw_circle(c + Vector2(0.0, -4.0) * s, 4.0 * s, Color(0.6, 0.64, 0.68))
			canvas.draw_rect(Rect2(c + Vector2(-7.0, 0.5) * s, Vector2(14.0, 6.0) * s), Color(0.6, 0.64, 0.68))
		_:
			canvas.draw_colored_polygon(PackedVector2Array([c + Vector2(-12.0, -8.0) * s, c + Vector2(12.0, -8.0) * s, c + Vector2(10.0, 14.0) * s, c + Vector2(-10.0, 14.0) * s]), color)
			canvas.draw_rect(Rect2(c + Vector2(-12.0, -13.0) * s, Vector2(24.0, 5.0) * s), color.darkened(0.35))
			canvas.draw_rect(Rect2(c + Vector2(-6.0, -2.0) * s, Vector2(12.0, 7.0) * s), Color(0.95, 0.95, 0.92))
