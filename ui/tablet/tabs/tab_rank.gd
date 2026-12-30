class_name TabRank
extends TabletTab
## Rank tab: the rank and its number, XP with a bar to the next rank, what the next rank opens (from
## RankSystem data), the weekly salary and the officer quota.

const BADGE_SIZE: int = 44
const BAR_WIDTH: float = 560.0


func refresh() -> void:
	TabletKit.clear_children(self)
	var column: VBoxContainer = TabletKit.add_scroll_column(self, 12)
	var info: Dictionary = TabletModel.rank_info()
	var rank: int = int(info["rank"])
	TabletKit.add_header(column, tr("TABLET_RANK_CURRENT"))
	var card: PanelContainer = TabletKit.add_card(column)
	var card_column: VBoxContainer = TabletKit.add_column(card, 10)
	var name_row: HBoxContainer = TabletKit.add_row(card_column, 16)
	TabletKit.add_value(name_row, str(rank), BADGE_SIZE, TabletKit.GOLD, &"title_black")
	TabletKit.add_text(name_row, tr(str(info["name_key"])), TabletKit.BIG_SIZE, TabletKit.OFF_WHITE, &"title")
	var xp_row: HBoxContainer = TabletKit.add_row(card_column, 12)
	TabletKit.add_text(xp_row, tr("TABLET_RANK_XP"), TabletKit.TEXT_SIZE, TabletKit.SILVER)
	var xp_text: String = TabletText.number(int(info["xp"]))
	if not bool(info["is_max"]):
		xp_text += " / " + TabletText.number(int(info["next_xp"]))
	TabletKit.add_value(xp_row, xp_text, TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE)
	var bar: TabletBar = TabletKit.add_bar(card_column, float(info["progress"]), TabletKit.GOLD, BAR_WIDTH)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if bool(info["is_max"]):
		TabletKit.add_text(card_column, tr("TABLET_RANK_MAX"), TabletKit.TEXT_SIZE, TabletKit.GOLD)
	else:
		TabletKit.add_text(card_column, tr("TABLET_RANK_TO_NEXT").format({
			"xp": TabletText.number_ltr(int(info["xp_to_next"]))}), TabletKit.SMALL_SIZE, TabletKit.OFF_WHITE)
	var money_card: PanelContainer = TabletKit.add_card(column)
	var money_column: VBoxContainer = TabletKit.add_column(money_card, 6)
	TabletKit.add_text(money_column, tr("TABLET_RANK_SALARY").format({
		"money": TabletText.money_ltr(EconomySystem.compute_salary(rank))}), TabletKit.SMALL_SIZE, TabletKit.OFF_WHITE)
	TabletKit.add_text(money_column, tr("TABLET_RANK_OFFICER_CAP").format({
		"count": TabletText.number_ltr(RankSystem.get_officer_cap(rank))}), TabletKit.SMALL_SIZE, TabletKit.OFF_WHITE)
	if bool(info["is_max"]):
		_add_ladder(column, rank)
		return
	TabletKit.add_header(column, tr("TABLET_RANK_NEXT").format({"name": tr(str(info["next_name_key"]))}))
	var next_card: PanelContainer = TabletKit.add_card(column)
	var next_column: VBoxContainer = TabletKit.add_column(next_card, 6)
	TabletKit.add_text(next_column, tr("TABLET_RANK_NEXT_UNLOCKS"), TabletKit.SMALL_SIZE, TabletKit.SILVER, &"ui_bold")
	for key: String in info["next_unlock_keys"] as Array:
		var line: HBoxContainer = TabletKit.add_row(next_column, 8)
		TabletKit.add_text(line, "•", TabletKit.TEXT_SIZE, TabletKit.GOLD)
		TabletKit.add_text(line, tr(key), TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE)
	TabletKit.add_text(next_column, tr("TABLET_RANK_NEXT_ALSO").format({
		"money": TabletText.money_ltr(EconomySystem.compute_salary(int(info["next_rank"])))}), TabletKit.SMALL_SIZE,
		TabletKit.DIM)
	_add_ladder(column, rank)


## The whole ladder: badge number, name, experience and what every rank opens.
func _add_ladder(parent: Control, rank: int) -> void:
	TabletKit.add_header(parent, tr("TABLET_RANK_LADDER"))
	for number: int in range(1, RankSystem.get_max_rank() + 1):
		var passed: bool = number <= rank
		var card: PanelContainer = TabletKit.add_card(parent, TabletKit.CARD.lightened(0.06) if number == rank else (TabletKit.CARD if passed else TabletKit.CARD_LOCKED), 7)
		card.focus_mode = Control.FOCUS_ALL
		var row: HBoxContainer = TabletKit.add_row(card, 12)
		var badge: Label = TabletKit.add_value(row, str(number), TabletKit.TEXT_SIZE, TabletKit.GOLD if passed else TabletKit.DIM, &"title_black")
		badge.custom_minimum_size = Vector2(36.0, 0.0)
		var name_label: Label = TabletKit.add_text(row, tr(RankSystem.get_rank_name_key(number)), TabletKit.SMALL_SIZE, TabletKit.OFF_WHITE if passed else TabletKit.DIM, &"ui_bold")
		name_label.custom_minimum_size = Vector2(170.0, 0.0)
		var opens: PackedStringArray = PackedStringArray()
		for key: String in _unlock_keys(number):
			opens.append(tr(key))
		var text: Label = TabletKit.add_paragraph(row, ", ".join(opens), TabletKit.TINY_SIZE, TabletKit.SILVER if passed else TabletKit.DIM)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		TabletKit.add_value(row, TabletText.number(RankSystem.get_xp_required(number)), TabletKit.TINY_SIZE, TabletKit.DIM)


static func _unlock_keys(number: int) -> Array[String]:
	var keys: Array[String] = []
	for unlock_id: StringName in RankSystem.get_unlocks_for_rank(number):
		keys.append(RankSystem.get_unlock_name_key(unlock_id))
	return keys
