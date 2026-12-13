class_name TabOfficers
extends TabletTab
## Officers tab: the quota of the current rank (partD), recruiting ($2,000 from the station, $100 a day
## each), the two partners, and every officer with his unit number and status (on duty, arriving
## tomorrow morning, in hospital with days left).

const BAR_WIDTH: float = 320.0


func refresh() -> void:
	TabletKit.clear_children(self)
	var roster: OfficerRoster = context.roster
	var rank: int = RankSystem.rank
	var day: int = context.current_day()
	var quota: Dictionary = TabletModel.officer_quota(rank, roster.count())
	var column: VBoxContainer = TabletKit.add_scroll_column(self, 10)
	var card: PanelContainer = TabletKit.add_card(column)
	var card_column: VBoxContainer = TabletKit.add_column(card, 8)
	var quota_row: HBoxContainer = TabletKit.add_row(card_column, 14)
	TabletKit.add_text(quota_row, tr("TABLET_OFFICERS_QUOTA"), TabletKit.TEXT_SIZE, TabletKit.SILVER, &"ui_bold")
	TabletKit.add_value(quota_row, "%d / %d" % [int(quota["officers"]), int(quota["cap"])], TabletKit.TITLE_SIZE,
		TabletKit.OFF_WHITE)
	var cap: int = int(quota["cap"])
	TabletKit.add_bar(quota_row, float(quota["officers"]) / float(cap) if cap > 0 else 0.0, TabletKit.SIREN_BLUE, BAR_WIDTH)
	TabletKit.add_paragraph(card_column, tr("TABLET_OFFICERS_PARTNERS_NOTE"))
	var recruit_row: HBoxContainer = TabletKit.add_row(card_column, 12)
	var recruit_button: Button = TabletKit.add_button(recruit_row, tr("TABLET_OFFICERS_RECRUIT"), TabletKit.TEXT_SIZE)
	var item: ShopItemData = EconomySystem.get_item(OfficerRoster.RECRUIT_ITEM)
	var price: int = item.price if item != null else 0
	TabletKit.add_text(recruit_row, tr("TABLET_OFFICERS_RECRUIT_TERMS").format({
		"price": TabletText.money_ltr(price),
		"wage": TabletText.money_ltr(EconomySystem.config.officer_daily_wage)}), TabletKit.SMALL_SIZE, TabletKit.DIM)
	var reason: StringName = roster.get_recruit_block_reason(rank)
	recruit_button.disabled = reason != &""
	recruit_button.pressed.connect(_on_recruit)
	if reason != &"":
		TabletKit.add_paragraph(card_column, _block_text(reason), TabletKit.SMALL_SIZE, TabletKit.WARN)
	TabletKit.add_text(card_column, tr("TABLET_SHOP_WAGES").format({
		"money": TabletText.money_ltr(TabletModel.daily_wages(roster.count_paid()))}), TabletKit.SMALL_SIZE, TabletKit.DIM)
	_add_partner(column, "RADIO_NAME_RAFI", "RADIO_CALLSIGN_NESHER_2")
	_add_partner(column, "RADIO_NAME_MEIR", "RADIO_CALLSIGN_NESHER_3")
	if roster.count() == 0:
		TabletKit.add_paragraph(column, tr("TABLET_OFFICERS_EMPTY"))
	for officer: Dictionary in roster.officers:
		_add_officer(column, officer, day)


func _block_text(reason: StringName) -> String:
	var key: String = TabletModel.recruit_block_key(reason)
	if reason == TabletModel.RECRUIT_NO_QUOTA:
		var first: int = TabletModel.first_rank_with_quota()
		return tr(key).format({"rank": TabletText.number_ltr(first), "name": tr(RankSystem.get_rank_name_key(first))})
	return tr(key)


func _add_partner(parent: Control, name_key: String, call_sign_key: String) -> void:
	var card: PanelContainer = TabletKit.add_card(parent)
	var row: HBoxContainer = TabletKit.add_row(card, 14)
	TabletKit.add_text(row, tr(name_key), TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE, &"ui_bold")
	TabletKit.add_text(row, tr(call_sign_key), TabletKit.SMALL_SIZE, TabletKit.SILVER)
	TabletKit.add_spacer(row)
	TabletKit.add_text(row, tr("TABLET_OFFICERS_PARTNER"), TabletKit.SMALL_SIZE, TabletKit.GOLD)


func _add_officer(parent: Control, officer: Dictionary, day: int) -> void:
	var card: PanelContainer = TabletKit.add_card(parent)
	var row: HBoxContainer = TabletKit.add_row(card, 14)
	var keys: Array[String] = OfficerRoster.get_name_keys(officer)
	TabletKit.add_text(row, tr(keys[0]) + " " + tr(keys[1]), TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE, &"ui_bold")
	TabletKit.add_text(row, tr("TABLET_OFFICER_UNIT").format({"unit": TabletText.number_ltr(int(officer.get("unit", 0)))}),
		TabletKit.SMALL_SIZE, TabletKit.SILVER)
	var source_key: String = "TABLET_OFFICER_SOURCE_FREE" if str(officer.get("source", "")) == OfficerRoster.SOURCE_FREE else "TABLET_OFFICER_SOURCE_RECRUIT"
	TabletKit.add_text(row, tr(source_key), TabletKit.TINY_SIZE, TabletKit.DIM)
	TabletKit.add_spacer(row)
	var status: StringName = OfficerRoster.get_status(officer, day)
	var text: String = tr("TABLET_OFFICER_STATUS_ON_DUTY")
	var color: Color = TabletKit.GOOD
	if status == OfficerRoster.STATUS_ARRIVING:
		text = tr("TABLET_OFFICER_STATUS_ARRIVING")
		color = TabletKit.SILVER
	elif status == OfficerRoster.STATUS_HOSPITAL:
		var left: int = OfficerRoster.get_hospital_days_left(officer, day)
		text = tr("TABLET_OFFICER_STATUS_HOSPITAL_ONE") if left <= 1 else tr("TABLET_OFFICER_STATUS_HOSPITAL").format({
			"days": TabletText.number_ltr(left)})
		color = TabletKit.WARN
	TabletKit.add_text(row, text, TabletKit.SMALL_SIZE, color)


func _on_recruit() -> void:
	var officer: Dictionary = context.roster.recruit(RankSystem.rank, context.current_day())
	if officer.is_empty():
		notice_requested.emit(_block_text(context.roster.get_recruit_block_reason(RankSystem.rank)))
	else:
		context.roster.store_to_game_state()
		context.roster.sync_payroll()
		var keys: Array[String] = OfficerRoster.get_name_keys(officer)
		notice_requested.emit(tr("TABLET_OFFICERS_RECRUITED").format({"name": tr(keys[0]) + " " + tr(keys[1])}))
	refresh()
