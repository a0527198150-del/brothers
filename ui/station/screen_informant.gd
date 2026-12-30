class_name ScreenInformant
extends StationScreen
## Jimmy "the Rat" in his corner (partB §4): three things to buy, his own words, no receipt.

const FACE_SIZE: Vector2i = Vector2i(300, 360)
const OFFERS: Array[StringName] = [&"small", &"medium", &"big"]

var district: int = 0
var _says: Label = null
var _offers: VBoxContainer = null


func get_screen_id() -> StringName:
	return &"informant"


func get_title_key() -> String:
	return "JIMMY_NAME"


func _build_body() -> void:
	CaseFiles.informant.known = true
	var row: HBoxContainer = TabletKit.add_row(body, 18)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var card: PanelContainer = TabletKit.add_card(row, Color(0.1, 0.1, 0.12), 6)
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var face: PortraitView = PortraitView.create(PortraitView.SCENE_PHOTO, FACE_SIZE)
	card.add_child(face)
	face.show_look(PeopleLooks.jimmy())
	face.key_light.light_energy = 1.2
	var column: VBoxContainer = TabletKit.add_column(row, 12)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_says = TabletKit.add_paragraph(column, tr("JIMMY_HELLO"), 26, TabletKit.OFF_WHITE)
	_offers = TabletKit.add_column(column, 8)


func refresh() -> void:
	TabletKit.clear_children(_offers)
	for offer: StringName in OFFERS:
		var card: PanelContainer = TabletKit.add_card(_offers)
		var row: HBoxContainer = TabletKit.add_row(card, 12)
		var names: VBoxContainer = TabletKit.add_column(row, 1)
		names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		TabletKit.add_text(names, tr("JIMMY_OFFER_" + String(offer).to_upper()), TabletKit.TEXT_SIZE, TabletKit.OFF_WHITE, &"ui_bold")
		TabletKit.add_paragraph(names, tr("JIMMY_OFFER_%s_NOTE" % String(offer).to_upper()), TabletKit.TINY_SIZE)
		var price: int = CaseFiles.informant.get_price(offer)
		TabletKit.add_value(row, TabletText.money(price) if price > 0 else tr("JIMMY_FREE"), TabletKit.TEXT_SIZE, TabletKit.GOLD)
		var button: Button = TabletKit.add_button(row, tr("JIMMY_BUY"), TabletKit.TEXT_SIZE)
		button.disabled = CaseFiles.informant.get_block(offer) != &""
		button.set_meta(&"offer", offer)
		button.pressed.connect(_buy.bind(offer))


func _buy(offer: StringName) -> void:
	var tip: Dictionary = CaseFiles.informant.buy(offer, district)
	if tip.is_empty():
		_says.text = tr("JIMMY_NO_MONEY" if CaseFiles.informant.get_block(offer) == &"not_enough_money" else "JIMMY_NOTHING")
		return
	_says.text = InformantTips.apply(tip)
	refresh()
	focus_first.call_deferred()
