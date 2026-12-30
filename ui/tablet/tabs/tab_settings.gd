class_name TabSettings
extends TabletTab
## Settings tab: what is chosen now, and the same settings screen as in the main menu, opened over the tablet.

signal settings_open_requested


func refresh() -> void:
	TabletKit.clear_children(self)
	var column: VBoxContainer = TabletKit.add_scroll_column(self, 10)
	TabletKit.add_header(column, tr("TABLET_SETTINGS_TITLE"))
	var card: PanelContainer = TabletKit.add_card(column)
	var rows: VBoxContainer = TabletKit.add_column(card, 8)
	_row(rows, "MENUS_DIFFICULTY", tr(["MENUS_DIFFICULTY_EASY", "MENUS_DIFFICULTY_NORMAL", "MENUS_DIFFICULTY_HARD"][clampi(GameState.difficulty, 0, 2)]))
	_row(rows, "MENUS_QUALITY", tr(["MENUS_QUALITY_LOW", "MENUS_QUALITY_MEDIUM", "MENUS_QUALITY_HIGH"][clampi(GameState.quality_level, 0, 2)]))
	_row(rows, "TABLET_SETTINGS_DEVICE", tr("TABLET_DEVICE_PAD" if GameState.last_input_device == "pad" else "TABLET_DEVICE_KEYS"))
	var open: Button = TabletKit.add_button(column, tr("TABLET_SETTINGS_OPEN"), TabletKit.TEXT_SIZE)
	open.pressed.connect(func() -> void: settings_open_requested.emit())
	TabletKit.add_paragraph(column, tr("TABLET_SETTINGS_NOTE"))


func _row(parent: Control, name_key: String, value: String) -> void:
	var row: HBoxContainer = TabletKit.add_row(parent, 12)
	TabletKit.add_text(row, tr(name_key), TabletKit.TEXT_SIZE, TabletKit.SILVER)
	TabletKit.add_spacer(row)
	TabletKit.add_text(row, value, TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE, &"ui_bold")
