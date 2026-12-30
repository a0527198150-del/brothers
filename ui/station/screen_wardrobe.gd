class_name ScreenWardrobe
extends StationScreen
## The locker room: the player in the mirror, uniforms, hats, glasses and watches to buy and wear, and (second page)
## where he lives, his own car and treats for the crew. Everything is paid from his own money.

const MIRROR_SIZE: Vector2i = Vector2i(300, 392)
const PAGES: Array[Dictionary] = [
	{"key": "WARDROBE_UNIFORMS", "categories": [&"uniform"]},
	{"key": "WARDROBE_ACCESSORIES", "categories": [&"accessory"]},
	{"key": "WARDROBE_HOME", "categories": [&"housing"]},
	{"key": "WARDROBE_CARS", "categories": [&"private_car"]},
	{"key": "WARDROBE_TREATS", "categories": [&"treat"]},
]

var list: ShopList = null
var mirror: PortraitView = null
var _page: int = 0
var _badge_label: Label = null
var _home_label: Label = null


func get_screen_id() -> StringName:
	return &"station_wardrobe"


func get_title_key() -> String:
	return "WARDROBE_TITLE"


func get_subtitle_key() -> String:
	return "WARDROBE_SUB"


func _build_body() -> void:
	var tabs: HBoxContainer = TabletKit.add_row(body, 8)
	var group: ButtonGroup = ButtonGroup.new()
	for index: int in PAGES.size():
		var button: Button = TabletKit.add_button(tabs, tr(str(PAGES[index]["key"])))
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = index == _page
		button.pressed.connect(_show_page.bind(index))
	var row: HBoxContainer = TabletKit.add_row(body, 16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var glass: PanelContainer = TabletKit.add_card(row, Color(0.2, 0.23, 0.28), 6)
	var glass_column: VBoxContainer = TabletKit.add_column(glass, 4)
	mirror = PortraitView.create(PortraitView.SCENE_MIRROR, MIRROR_SIZE)
	mirror.turn_speed = PortraitView.TURN_SPEED
	glass_column.add_child(mirror)
	_badge_label = TabletKit.add_text(glass_column, "", TabletKit.SMALL_SIZE, TabletKit.SILVER, &"ui_bold")
	_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_home_label = TabletKit.add_text(glass_column, "", TabletKit.TINY_SIZE, TabletKit.DIM)
	_home_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var column: VBoxContainer = TabletKit.add_scroll_column(row, 6)
	list = ShopList.new()
	list.buy_requested.connect(func(item_id: StringName) -> void: ask_purchase(item_id, _show_player))
	list.wear_requested.connect(_on_wear)
	column.add_child(list)
	_show_player()


func refresh() -> void:
	list.fill(PAGES[_page]["categories"] as Array)
	_badge_label.text = "%s – %s" % [tr(RankSystem.get_rank_name_key()), tr("CEREMONY_BADGE_%d" % RankSystem.rank)]
	_home_label.text = tr("WARDROBE_HOME_NOW").format({"home": tr("SHOP_" + String(StationOps.wardrobe.get_home()).to_upper())})


func _show_page(index: int) -> void:
	_page = index
	refresh()


func _on_wear(item_id: StringName) -> void:
	StationOps.wardrobe.wear(item_id)
	refresh()
	_show_player()
	focus_first.call_deferred()


## Dresses the man in the mirror (the player's own look when the world has him).
func _show_player() -> void:
	var look: HumanLook = null
	var player: Node = world.get(&"player") as Node if is_instance_valid(world) else null
	if is_instance_valid(player) and player.get(&"look") is HumanLook:
		look = (player.get(&"look") as HumanLook).duplicate() as HumanLook
	if look == null:
		look = HumanLook.police_officer()
	StationOps.wardrobe.apply_to_look(look, RankSystem.rank)
	look.medals = WardrobeMedals.get_colors(StationOps.get_medals())
	mirror.show_look(look)
