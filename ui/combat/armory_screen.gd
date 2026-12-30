class_name ArmoryScreen
extends CanvasLayer
## The gun locker of the station and the boot of a police car (partE §7.3). Locker: what he wears and what stays,
## what can be bought (price and rank from the economy tables), and "fill everything" (ammunition is paid from the
## station fund, the rest is free). Boot: a small stock (TrunkStock) of four pistol magazines, two spike strips, a
## first-aid kit, and the long gun he left in it. Cards with the real pictures; mouse, keyboard and pad.

signal opened(place: StringName)
signal closed

const LAYER: int = 34
const LOCKER: StringName = &"locker"
const BOOT: StringName = &"boot"
const COLUMNS: int = 5
const CARD_SIZE: Vector2 = Vector2(196.0, 148.0)
const NAVY: Color = Color(0.035, 0.06, 0.12, 0.97)
const CARD: Color = Color(0.085, 0.125, 0.205)
const CARD_WORN: Color = Color(0.10, 0.235, 0.36)
const CARD_LOCKED: Color = Color(0.06, 0.075, 0.105)
const GREEN: Color = Color(0.45, 0.86, 0.58)
const AMBER: Color = Color(1.0, 0.76, 0.35)
const DIM: Color = Color(0.6, 0.65, 0.72)
const SILVER: Color = Color(0.8, 0.84, 0.9)
const CONFIRM_S: float = 3.0
## The station room without which nothing is sold (partD: the armory, $5,000).
const ROOM: StringName = &"armory"
## Shown in this order.
const LOCKER_ITEMS: Array[StringName] = [GearCatalog.PISTOL, GearCatalog.TASER, GearCatalog.HANDCUFFS, GearCatalog.SPRAY,
	GearCatalog.BATON, GearCatalog.RUBBER_RIFLE, GearCatalog.SHOTGUN, GearCatalog.RIFLE, GearCatalog.SHIELD, GearCatalog.RAM,
	GearCatalog.VEST_1, GearCatalog.VEST_2, GearCatalog.VEST_3, GearCatalog.SMOKE, GearCatalog.STUN, GearCatalog.SPIKES,
	GearCatalog.BINOCULARS, GearCatalog.CAMERA, GearCatalog.FORENSIC_BASIC, GearCatalog.FORENSIC_ADVANCED, GearCatalog.LOCKPICK,
	GearCatalog.WEAPON_LIGHT, GearCatalog.RED_DOT, GearCatalog.EXTENDED_MAGAZINE, GearCatalog.DRONE]

var player: PlayerController = null
var world: Node = null
var place: StringName = LOCKER
var is_open: bool = false
var stock: TrunkStock = null
var root: Control = null
var grid: GridContainer = null
var title: Label = null
var funds: Label = null
var fill_button: Button = null
var close_button: Button = null
var message: Label = null

var _confirm_id: StringName = &""
var _confirm_s: float = 0.0
var _input_before: bool = true
var _mouse_before: Input.MouseMode = Input.MOUSE_MODE_VISIBLE


func _ready() -> void:
	layer = LAYER
	name = "ArmoryScreen"
	root = Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.layout_direction = Control.LAYOUT_DIRECTION_RTL
	root.theme = UIManager.build_theme()
	root.visible = false
	add_child(root)
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.0, 0.01, 0.03, 0.62)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)
	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	panel.add_theme_stylebox_override(&"panel", _box(NAVY, 16, 22.0, Color(0.75, 0.78, 0.83, 0.35)))
	root.add_child(panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 12)
	panel.add_child(column)
	var top: HBoxContainer = HBoxContainer.new()
	column.add_child(top)
	title = _label(top, 30, &"title", Color.WHITE)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	funds = _label(top, 20, &"ui_bold", GREEN)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(CARD_SIZE.x * float(COLUMNS) + 10.0 * float(COLUMNS - 1) + 14.0, CARD_SIZE.y * 3.0 + 26.0)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	grid = GridContainer.new()
	grid.columns = COLUMNS
	grid.add_theme_constant_override(&"h_separation", 10)
	grid.add_theme_constant_override(&"v_separation", 10)
	scroll.add_child(grid)
	message = _label(column, 18, &"ui", SILVER)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message.custom_minimum_size = Vector2(0.0, 26.0)
	var bottom: HBoxContainer = HBoxContainer.new()
	bottom.add_theme_constant_override(&"separation", 14)
	column.add_child(bottom)
	fill_button = Button.new()
	fill_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fill_button.pressed.connect(fill_all)
	bottom.add_child(fill_button)
	close_button = Button.new()
	close_button.custom_minimum_size = Vector2(220.0, 0.0)
	close_button.pressed.connect(close)
	bottom.add_child(close_button)


func setup(for_player: PlayerController, game_world: Node = null) -> void:
	player = for_player
	world = game_world


## Opens the station's locker.
func open_locker() -> void:
	_open(LOCKER, null)


## Opens the boot of [param car] (its stock is kept by plate / name in the save).
func open_boot(car: Node3D) -> void:
	_open(BOOT, TrunkStock.of(car))


func _open(where: StringName, boot: TrunkStock) -> void:
	if is_open or player == null:
		return
	place = where
	stock = boot
	is_open = true
	root.visible = true
	_confirm_id = &""
	message.text = tr("COMBAT_LOCKER_HELP" if where == LOCKER else "COMBAT_BOOT_HELP")
	message.modulate = SILVER
	_input_before = player.input_enabled
	player.input_enabled = false
	if world != null and world.has_method(&"set_gameplay_input_enabled"):
		world.call(&"set_gameplay_input_enabled", false)
	_mouse_before = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	UIManager.push_screen(&"armory")
	if where == LOCKER:
		player.loadout.refresh()
	rebuild()
	opened.emit(where)


func close() -> void:
	if not is_open:
		return
	is_open = false
	root.visible = false
	player.input_enabled = _input_before
	if world != null and world.has_method(&"set_gameplay_input_enabled"):
		world.call(&"set_gameplay_input_enabled", true)
	Input.mouse_mode = _mouse_before
	if UIManager.get_top_screen() == &"armory":
		UIManager.pop_screen()
	CombatAudio.play_ui(player, &"click")
	closed.emit()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"pause") or (event.is_action_pressed(&"interact") and not event is InputEventJoypadButton):
		get_viewport().set_input_as_handled()
		close()


func _process(delta: float) -> void:
	if _confirm_s > 0.0:
		_confirm_s -= delta / maxf(Engine.time_scale, 0.05)
		if _confirm_s <= 0.0:
			_confirm_id = &""
			rebuild()


# --- cards ---------------------------------------------------------------------------------------------------------

## Fills the grid again.
func rebuild() -> void:
	var focus_id: StringName = &""
	var focused: Control = get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if focused != null and focused.has_meta(&"card"):
		focus_id = focused.get_meta(&"card") as StringName
	for child: Node in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	title.text = tr("COMBAT_LOCKER_TITLE" if place == LOCKER else "COMBAT_BOOT_TITLE")
	funds.text = tr("COMBAT_LOCKER_FUNDS").format({"money": "$" + _thousands(EconomySystem.station_funds)})
	for entry: Dictionary in get_entries():
		grid.add_child(_make_card(entry))
	fill_button.text = tr("COMBAT_LOCKER_FILL").format({"money": "$" + _thousands(get_fill_cost())})
	fill_button.visible = place == LOCKER
	fill_button.disabled = not needs_fill()
	close_button.text = tr("COMBAT_LOCKER_CLOSE")
	var target: Control = null
	for child: Node in grid.get_children():
		if focus_id != &"" and child.get_meta(&"card") == focus_id:
			target = child as Control
	if target == null and grid.get_child_count() > 0:
		target = grid.get_child(0) as Control
	if target != null and is_inside_tree():
		_focus.call_deferred(target)


func _focus(card: Control) -> void:
	if is_instance_valid(card) and card.is_inside_tree() and is_open:
		card.grab_focus()


## The cards now: {id, icon, name_key, status, color, action, locked}. action: take, put_back, buy, stock, none.
func get_entries() -> Array[Dictionary]:
	return _boot_entries() if place == BOOT else _locker_entries()


func _locker_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var loadout: PlayerLoadout = player.loadout
	for id: StringName in LOCKER_ITEMS:
		var item: GearItemData = GearCatalog.get_item(id)
		if item == null:
			continue
		var entry: Dictionary = {"id": id, "icon": item.model_id, "name_key": item.name_key, "status": "", "color": SILVER, "action": &"none",
				"locked": false, "worn": false}
		var repeatable: bool = id == GearCatalog.SMOKE or id == GearCatalog.STUN
		if loadout.is_unlocked(id) and not repeatable:
			var has_place: bool = item.slot in [GearItemData.SLOT_BELT, GearItemData.SLOT_HAND, GearItemData.SLOT_VEST]
			entry["worn"] = loadout.has_item(id)
			if not has_place:
				entry["status"] = tr("COMBAT_LOCKER_READY")
				entry["color"] = GREEN
			elif loadout.has_item(id):
				entry["status"] = tr("COMBAT_LOCKER_ON_YOU")
				entry["color"] = GREEN
				entry["action"] = &"put_back"
			else:
				entry["status"] = tr("COMBAT_LOCKER_IN_LOCKER")
				entry["action"] = &"take"
		else:
			var reason: StringName = EconomySystem.get_purchase_block_reason(id)
			var row: ShopItemData = EconomySystem.get_item(id)
			if row == null:
				continue
			if repeatable and loadout.get_uses(id) > 0:
				entry["worn"] = true
			if reason == &"rank_too_low":
				entry["status"] = tr("COMBAT_LOCKER_RANK").format({"rank": tr(RankSystem.get_rank_name_key(row.rank_required))})
				entry["color"] = DIM
				entry["locked"] = true
			elif row.given and not repeatable:
				entry["status"] = tr("COMBAT_LOCKER_LATER")
				entry["color"] = DIM
				entry["locked"] = true
			elif reason != &"" and reason != &"not_enough_money":
				entry["status"] = tr("COMBAT_LOCKER_NEEDS_ROOM" if row.required_item == ROOM and reason == &"item_required" else EconomySystem.get_purchase_fail_key(reason))
				entry["color"] = DIM
				entry["locked"] = true
			else:
				entry["status"] = "$" + _thousands(row.price)
				if repeatable:
					entry["status"] = "\u200E×%d    $%s" % [loadout.get_uses(id), _thousands(row.price)]
				entry["color"] = AMBER if reason == &"" else Color(0.9, 0.5, 0.42)
				entry["action"] = &"buy"
		if _confirm_id == id:
			entry["status"] = tr("COMBAT_LOCKER_CONFIRM")
			entry["color"] = Color.WHITE
		out.append(entry)
	return out


func _boot_entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for part: StringName in TrunkStock.PARTS:
		var count: int = stock.get_count(part)
		out.append({"id": part, "icon": TrunkStock.ICONS[part], "name_key": TrunkStock.NAME_KEYS[part], "status": "\u200E×%d" % count,
				"color": GREEN if count > 0 else DIM, "action": &"stock", "locked": count <= 0, "worn": false})
	# The long guns: one rides in the boot while another is in his hands.
	for id: StringName in [GearCatalog.RUBBER_RIFLE, GearCatalog.SHOTGUN, GearCatalog.RIFLE, GearCatalog.SHIELD, GearCatalog.RAM]:
		if not player.loadout.is_unlocked(id):
			continue
		var item: GearItemData = GearCatalog.get_item(id)
		var worn: bool = player.loadout.has_item(id)
		out.append({"id": id, "icon": item.model_id, "name_key": item.name_key, "status": tr("COMBAT_LOCKER_ON_YOU" if worn else "COMBAT_BOOT_IN_BOOT"),
				"color": GREEN if worn else SILVER, "action": &"put_back" if worn else &"take", "locked": false, "worn": worn})
	return out


## A card was pressed (tests call it too). Returns true when something changed.
func use_card(id: StringName) -> bool:
	for entry: Dictionary in get_entries():
		if entry["id"] != id:
			continue
		match entry["action"] as StringName:
			&"take":
				if not player.loadout.take(id):
					_say("COMBAT_NOTE_NO_ROOM", AMBER)
					return false
				_say("COMBAT_LOCKER_TOOK", GREEN)
				CombatAudio.play_ui(player, &"click")
			&"put_back":
				player.loadout.put_back(id)
				_say("COMBAT_LOCKER_LEFT", SILVER)
				CombatAudio.play_ui(player, &"click")
			&"buy":
				return _buy(id)
			&"stock":
				if not stock.take(id, player.loadout):
					_say("COMBAT_BOOT_NOT_NEEDED" if stock.get_count(id) > 0 else "COMBAT_BOOT_EMPTY", AMBER)
					return false
				_say("COMBAT_LOCKER_TOOK", GREEN)
				CombatAudio.play_ui(player, &"shell_in")
			_:
				return false
		rebuild()
		return true
	return false


func _buy(id: StringName) -> bool:
	var reason: StringName = EconomySystem.get_purchase_block_reason(id)
	if reason != &"":
		_say(EconomySystem.get_purchase_fail_key(reason), AMBER)
		return false
	if _confirm_id != id:
		_confirm_id = id
		_confirm_s = CONFIRM_S
		_say("COMBAT_LOCKER_CONFIRM_LONG", Color.WHITE)
		rebuild()
		return false
	_confirm_id = &""
	_confirm_s = 0.0
	if not EconomySystem.purchase(id):
		return false
	_say("COMBAT_LOCKER_BOUGHT", GREEN)
	CombatAudio.play_ui(player, &"cuffs")
	rebuild()
	return true


## "Fill everything": magazines (paid), kits, ties, vest, and the boot of the car at the station.
func fill_all() -> void:
	var paid: int = player.loadout.refill_at_armory()
	paid += TrunkStock.refill_near(player, player.loadout)
	_say("COMBAT_LOCKER_FILLED", GREEN)
	CombatAudio.play_ui(player, &"reload_pistol")
	if paid > 0:
		message.text += "  $%s" % _thousands(paid)
	rebuild()


func get_fill_cost() -> int:
	return player.loadout.get_refill_cost() + TrunkStock.get_refill_cost_near(player)


func needs_fill() -> bool:
	return get_fill_cost() > 0 or player.loadout.needs_free_refill() or TrunkStock.needs_refill_near(player)


func _make_card(entry: Dictionary) -> Button:
	var card: Button = Button.new()
	card.custom_minimum_size = CARD_SIZE
	card.set_meta(&"card", entry["id"])
	card.disabled = false
	var base: Color = CARD_WORN if bool(entry["worn"]) else (CARD_LOCKED if bool(entry["locked"]) else CARD)
	card.add_theme_stylebox_override(&"normal", _box(base, 10, 6.0))
	card.add_theme_stylebox_override(&"hover", _box(base.lightened(0.10), 10, 6.0, Color(0.6, 0.76, 1.0, 0.7)))
	card.add_theme_stylebox_override(&"pressed", _box(base.lightened(0.16), 10, 6.0))
	card.add_theme_stylebox_override(&"focus", _box(Color(0.0, 0.0, 0.0, 0.0), 10, 6.0, Color(0.55, 0.75, 1.0), 2))
	var icon: Control = Control.new()
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var model: StringName = entry["icon"] as StringName
	var tint: Color = Color(1.0, 1.0, 1.0, 0.35) if bool(entry["locked"]) else Color.WHITE
	icon.draw.connect(func() -> void: GearIcons.draw(icon, model, Vector2(CARD_SIZE.x * 0.5, 52.0), 104.0 if model != &"medkit" else 78.0, tint))
	card.add_child(icon)
	_card_label(card, tr(entry["name_key"] as String), 17, 92.0, DIM if bool(entry["locked"]) else Color.WHITE, &"ui_bold")
	_card_label(card, entry["status"] as String, 16, 117.0, entry["color"] as Color, &"ui")
	card.pressed.connect(func() -> void: use_card(entry["id"] as StringName))
	return card


func _card_label(card: Button, text: String, font_size: int, y: float, color: Color, font: StringName) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	label.offset_left = 6.0
	label.offset_right = -6.0
	label.offset_top = y
	label.offset_bottom = y + 24.0
	label.clip_text = true
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override(&"font", UIManager.get_font(font))
	label.add_theme_color_override(&"font_color", color)
	var shown: int = font_size
	while shown > 12 and UIManager.get_font(font).get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, shown).x > CARD_SIZE.x - 14.0:
		shown -= 1
	label.add_theme_font_size_override(&"font_size", shown)
	card.add_child(label)
	return label


func _say(text_key: String, color: Color) -> void:
	message.text = tr(text_key)
	message.modulate = color


func _label(parent: Node, font_size: int, font: StringName, color: Color) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_override(&"font", UIManager.get_font(font))
	label.add_theme_font_size_override(&"font_size", font_size)
	label.modulate = color
	parent.add_child(label)
	return label


static func _box(color: Color, radius: int, margin: float, border: Color = Color(0.0, 0.0, 0.0, 0.0), border_width: int = 1) -> StyleBoxFlat:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(margin)
	if border.a > 0.0:
		box.set_border_width_all(border_width)
		box.border_color = border
		box.draw_center = color.a > 0.0
	return box


static func _thousands(value: int) -> String:
	var digits: String = str(absi(value))
	var out: String = ""
	for i: int in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += ","
		out += digits[i]
	return ("-" if value < 0 else "") + out
