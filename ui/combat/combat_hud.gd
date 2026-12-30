class_name CombatHud
extends CanvasLayer
## Fighting and gear on the screen (partF §1): crosshair (opens with the weapon's unrest, turns grey over a man who
## gave up, shows why the trigger is blocked), the weapon with every magazine by itself under the status panel, the
## health and vest arcs round the minimap, where a hit came from, dark edges under fire, the grey picture and the
## clock while he waits for his partner, the frames of binoculars and evidence camera, forensic mode, the clock of a
## badly hurt man. One Control draws all shapes; texts are a few Labels. All Hebrew through tr().

const LAYER: int = 16
const PANEL_X: float = 18.0
const PANEL_WIDTH: float = 250.0
const PANEL_HEIGHT: float = 76.0
const PANEL_GAP: float = 10.0
const PANEL_FALLBACK_Y: float = 210.0
const NAVY: Color = Color(0.043, 0.075, 0.145, 0.72)
const WHITE: Color = Color(0.95, 0.97, 1.0)
const DIM: Color = Color(0.62, 0.66, 0.72)
const GREY: Color = Color(0.62, 0.64, 0.68)
const AMBER: Color = Color(1.0, 0.72, 0.25)
const GREEN: Color = Color(0.35, 0.82, 0.45)
const LOW_GREEN: Color = Color(0.93, 0.68, 0.25)
const BLUE: Color = Color(0.33, 0.62, 1.0)
const NOTE_S: float = 2.6
const HIT_RADIUS: float = 150.0
const ARC_WIDTH: float = 6.0
const ARC_GAP: float = 7.0
const REFRESH_S: float = 0.1
const VIEW_FADE: float = 8.0
const THUMB_SHOW_S: float = 3.4

var player: PlayerController = null
var world: Node = null
var canvas: Control = null
var view_rect: ColorRect = null
var wounded_rect: ColorRect = null
var weapon_name: Label = null
var ammo: Label = null
var mode_label: Label = null
var sign: Label = null
var sub_sign: Label = null
var note_label: Label = null
var view_label: Label = null
var view_info: Label = null
var down_label: Label = null
var down_timer: Label = null
var down_hint: Label = null
var severe_label: Label = null
var severe_hint: Label = null
## False while driving (the vehicle HUD has the place).
var on_foot: bool = true
## Photo just taken: slides in at the left.
var thumbnail: Texture2D = null

var _note_s: float = 0.0
var _refresh_s: float = 0.0
var _hits: Array[Dictionary] = []
var _view_material: ShaderMaterial = null
var _wounded_material: ShaderMaterial = null
var _view_strength: float = 0.0
var _flash: float = 0.0
var _shutter: float = 0.0
var _thumb_s: float = 0.0
var _photo_quality: int = 0
var _live_quality: int = 0
var _live_s: float = 0.0
var _heat_no_danger: bool = false
var _severe: SevereInjury = null
var _minimap_rect: Rect2 = Rect2()
var _spread_px: float = 0.0
var _arrow_target: Vector3 = Vector3.INF


func _ready() -> void:
	layer = LAYER
	name = "CombatHud"
	view_rect = _full_rect("res://shaders/combat_view.gdshader")
	_view_material = view_rect.material as ShaderMaterial
	wounded_rect = _full_rect("res://shaders/wounded_view.gdshader")
	_wounded_material = wounded_rect.material as ShaderMaterial
	canvas = Control.new()
	canvas.name = "Canvas"
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.layout_direction = Control.LAYOUT_DIRECTION_LTR
	canvas.draw.connect(_draw_all)
	add_child(canvas)
	weapon_name = _label(19, &"ui_bold", WHITE)
	ammo = _label(25, &"title", WHITE)
	ammo.text_direction = Control.TEXT_DIRECTION_LTR
	mode_label = _label(15, &"ui", DIM)
	sign = _label(21, &"ui_bold", AMBER, true)
	sub_sign = _label(16, &"ui", WHITE, true)
	note_label = _label(20, &"ui_bold", WHITE, true)
	view_label = _label(20, &"ui_bold", WHITE, true)
	view_info = _label(20, &"ui_bold", WHITE, true)
	down_label = _label(38, &"title", WHITE, true)
	down_timer = _label(30, &"title", WHITE, true)
	down_hint = _label(19, &"ui", WHITE, true)
	severe_label = _label(19, &"ui_bold", AMBER, true)
	severe_hint = _label(16, &"ui", Color.WHITE, true)
	severe_hint.text = tr("COMBAT_HUD_SEVERE_HINT")


## Connects the officer. [param game_world] may be null (test arenas).
func setup(for_player: PlayerController, game_world: Node = null) -> void:
	player = for_player
	world = game_world
	player.gear.note.connect(show_note)
	player.gear.injury.hit_taken.connect(_on_hit)
	player.gear.photo_done.connect(_on_photo)
	player.gear.trigger_blocked.connect(func(_reason: StringName) -> void: _refresh_s = 0.0)
	refresh()


## A short line above the prompts.
func show_note(text_key: String) -> void:
	note_label.text = tr(text_key)
	_note_s = NOTE_S


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	_note_s = maxf(0.0, _note_s - delta)
	_shutter = maxf(0.0, _shutter - delta * 5.0)
	_thumb_s = maxf(0.0, _thumb_s - delta)
	for i: int in range(_hits.size() - 1, -1, -1):
		_hits[i]["left"] = float(_hits[i]["left"]) - delta
		if float(_hits[i]["left"]) <= 0.0:
			_hits.remove_at(i)
	_refresh_s -= delta
	if _refresh_s <= 0.0:
		_refresh_s = REFRESH_S
		refresh()
	_update_screen(delta)
	_place_labels()
	canvas.queue_redraw()


## Reads weapon, ammunition and signs again.
func refresh() -> void:
	var loadout: PlayerLoadout = player.loadout
	var item: GearItemData = loadout.get_current_item()
	on_foot = player.visible or player.gear.view_mode != PlayerGear.View.NONE
	if world != null and world.get("driving") != null:
		on_foot = not bool(world.get("driving"))
	weapon_name.text = tr(item.name_key) if item != null else ""
	ammo.text = get_ammo_text()
	mode_label.text = ""
	if item != null and item.modes.size() > 1:
		mode_label.text = tr("GEAR_MODE_%s" % String(loadout.get_mode(item.item_id)).to_upper())
	elif player.gear.state == PlayerGear.State.RELOADING:
		mode_label.text = tr("COMBAT_HUD_RELOADING")
	elif item != null and item.magazine_size > 0 and loadout.get_loaded(item.item_id) <= 0:
		mode_label.text = tr("COMBAT_HUD_EMPTY")
	elif loadout.undercover:
		mode_label.text = tr("COMBAT_HUD_UNDERCOVER")
	_heat_no_danger = false
	if player.gear.aiming and item != null and item.is_lethal_firearm() and loadout.get_mode(item.item_id) != GearItemData.MODE_RUBBER:
		_heat_no_danger = not CombatState.is_in_danger(player.global_position, player.get_tree())
	_refresh_sign()
	_refresh_severe()
	_refresh_view()
	_find_minimap()


## "15 | 9 | 15" (partE §1.3: every magazine by itself, the one in the weapon first), "6 + 14" for tubes, or uses.
func get_ammo_text() -> String:
	var loadout: PlayerLoadout = player.loadout
	var item: GearItemData = loadout.get_current_item()
	if item == null:
		return ""
	if item.uses_tube():
		return "%d + %d" % [loadout.get_loaded(item.item_id), loadout.get_reserve(item.item_id)]
	if item.magazine_size > 0:
		var parts: PackedStringArray = PackedStringArray([str(loadout.get_loaded(item.item_id))])
		for count: Variant in loadout.get_spares(item.item_id):
			parts.append(str(int(count)))
		return " | ".join(parts)
	if item.uses_max > 0:
		return str(loadout.get_uses(item.item_id))
	return ""


## What the sign under the crosshair says now ("" = nothing).
func get_sign_text() -> String:
	return sign.text


func _refresh_sign() -> void:
	sign.text = ""
	sub_sign.text = ""
	var gear: PlayerGear = player.gear
	if gear.block_reason == LineOfFire.SURRENDERED:
		sign.text = tr("COMBAT_HUD_GAVE_UP")
		sign.modulate = GREY
	elif gear.block_reason != &"" and gear.aiming:
		sign.text = tr("COMBAT_HUD_BLOCKED")
		sub_sign.text = tr(LineOfFire.get_reason_key(gear.block_reason))
		sign.modulate = AMBER
	elif gear.state == PlayerGear.State.THROW_AIM and gear.throw_block != &"":
		sign.text = tr("COMBAT_HUD_BLOCKED")
		sub_sign.text = tr(LineOfFire.get_reason_key(gear.throw_block))
		sign.modulate = AMBER
	elif _heat_no_danger:
		sub_sign.text = tr("COMBAT_HUD_NO_DANGER")


func _refresh_severe() -> void:
	_severe = null
	var best: float = 90.0
	for node: Node in player.get_tree().get_nodes_in_group(SevereInjury.GROUP):
		var injury: SevereInjury = node as SevereInjury
		if injury == null or injury.over:
			continue
		var distance: float = injury.suspect.global_position.distance_to(player.global_position)
		if distance < best:
			best = distance
			_severe = injury
	severe_label.text = ""
	if _severe != null:
		severe_label.text = tr("COMBAT_HUD_SEVERE_STABLE" if _severe.is_stable else "COMBAT_HUD_SEVERE").format(
				{"seconds": str(ceili(_severe.time_left_s)), "distance": str(roundi(best))})


func _refresh_view() -> void:
	var gear: PlayerGear = player.gear
	view_label.text = ""
	view_info.text = ""
	match gear.view_mode:
		PlayerGear.View.BINOCULARS:
			view_label.text = tr("COMBAT_HUD_DISTANCE").format({"meters": str(roundi(gear.aim_distance))}) if gear.aim_distance < 290.0 else ""
			view_info.text = "\u200E×%s" % _short(gear.zoom)
			var plate: String = gear.read_plate()
			if not plate.is_empty():
				view_label.text += "    " + tr("COMBAT_HUD_PLATE").format({"plate": plate})
		PlayerGear.View.CAMERA:
			view_info.text = "\u200E×%s" % _short(gear.zoom)
			_live_s -= REFRESH_S
			if _live_s <= 0.0:
				_live_s = 0.25
				_live_quality = int(PhotoJudge.judge(player, player.camera, gear.zoom, gear.get_photo_blur())["quality"])
			if _live_quality <= 0:
				view_label.text = tr("COMBAT_HUD_PHOTO_NOTHING")
			elif gear.get_photo_blur() > 0.5:
				view_label.text = tr("COMBAT_HUD_PHOTO_BLUR")
			elif _live_quality < 45:
				view_label.text = tr("COMBAT_HUD_PHOTO_CLOSER")
			else:
				view_label.text = tr("COMBAT_HUD_PHOTO_GOOD")
		_:
			if gear.forensic_on:
				view_label.text = tr("COMBAT_HUD_FORENSIC")


func _find_minimap() -> void:
	_minimap_rect = Rect2()
	if world == null or world.get("extension_nodes") == null:
		return
	for node: Node in world.get("extension_nodes") as Array[Node]:
		if node is CityMap and (node as CityMap).minimap != null and (node as CityMap).minimap.is_visible_in_tree():
			_minimap_rect = (node as CityMap).minimap.get_global_rect()
			return


func _update_screen(delta: float) -> void:
	var gear: PlayerGear = player.gear
	var kind: int = 0
	if gear.view_mode == PlayerGear.View.BINOCULARS:
		kind = 1
	elif gear.view_mode == PlayerGear.View.CAMERA:
		kind = 2
	elif gear.forensic_on:
		kind = 3
	if kind > 0:
		_view_material.set_shader_parameter(&"kind", kind)
		_view_material.set_shader_parameter(&"aspect", canvas.size.x / maxf(canvas.size.y, 1.0))
	_view_strength = move_toward(_view_strength, 1.0 if kind > 0 else 0.0, delta * VIEW_FADE)
	view_rect.visible = _view_strength > 0.01
	_view_material.set_shader_parameter(&"strength", _view_strength)
	var injury: PlayerInjury = gear.injury
	var down: float = 1.0 if player.health.is_wounded else 0.0
	var low: float = clampf(1.0 - player.health.health / PlayerInjury.LOW_HEALTH, 0.0, 1.0) if down <= 0.0 else 1.0
	var pressure: float = clampf(injury.suppression / 70.0, 0.0, 1.0)
	var grey: float = maxf(down * 0.92, low * 0.45)
	var edge: float = clampf(maxf(down, maxf(low * 0.6, pressure * 0.7)), 0.0, 1.0)
	wounded_rect.visible = grey > 0.01 or edge > 0.03
	if wounded_rect.visible:
		_wounded_material.set_shader_parameter(&"grey", grey)
		_wounded_material.set_shader_parameter(&"edge", edge)
		_wounded_material.set_shader_parameter(&"beat", (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.0062)) * low)
	_flash = injury.blind_flash
	var wanted: float = 0.0
	if gear.aiming:
		wanted = tan(deg_to_rad(gear.get_spread_deg() * 0.7 + gear.get_sway_deg() * 0.45)) / tan(deg_to_rad(player.camera.fov * 0.5)) * canvas.size.y * 0.5
	_spread_px = lerpf(_spread_px, clampf(wanted, 4.0, 110.0), 1.0 - exp(-16.0 * delta))


func _place_labels() -> void:
	var size: Vector2 = canvas.size
	var center: Vector2 = size * 0.5
	var panel: Rect2 = get_weapon_rect()
	var shows_panel: bool = is_panel_visible()
	for label: Label in [weapon_name, ammo, mode_label]:
		label.visible = shows_panel
	_put(weapon_name, Rect2(panel.position + Vector2(104.0, 7.0), Vector2(panel.size.x - 114.0, 24.0)), HORIZONTAL_ALIGNMENT_RIGHT)
	_put(ammo, Rect2(panel.position + Vector2(104.0, 29.0), Vector2(panel.size.x - 114.0, 30.0)), HORIZONTAL_ALIGNMENT_RIGHT)
	_put(mode_label, Rect2(panel.position + Vector2(104.0, 55.0), Vector2(panel.size.x - 114.0, 18.0)), HORIZONTAL_ALIGNMENT_RIGHT)
	_fit(ammo, panel.size.x - 114.0, 25)
	_put(sign, Rect2(center + Vector2(-220.0, 46.0), Vector2(440.0, 28.0)))
	_put(sub_sign, Rect2(center + Vector2(-220.0, 74.0), Vector2(440.0, 24.0)))
	note_label.visible = _note_s > 0.0
	note_label.modulate.a = clampf(_note_s * 2.0, 0.0, 1.0)
	_put(note_label, Rect2(Vector2(center.x - 330.0, size.y * 0.665), Vector2(660.0, 28.0)))
	_put(view_label, Rect2(Vector2(center.x - 330.0, size.y * 0.86 if player.gear.view_mode != PlayerGear.View.NONE else 92.0), Vector2(660.0, 28.0)))
	_put(view_info, Rect2(Vector2(center.x - 60.0, size.y * 0.09), Vector2(120.0, 28.0)))
	var down: bool = player.health.is_wounded
	for label: Label in [down_label, down_timer, down_hint]:
		label.visible = down
	if down:
		down_label.text = tr("COMBAT_HUD_WOUNDED")
		down_timer.text = str(ceili(player.gear.injury.down_left_s))
		down_hint.text = tr("COMBAT_HUD_WAITING" if player.gear.injury.find_helper() != null else "COMBAT_HUD_NO_HELP")
		_put(down_label, Rect2(Vector2(center.x - 300.0, size.y * 0.30), Vector2(600.0, 48.0)))
		_put(down_timer, Rect2(Vector2(center.x - 60.0, center.y - 20.0), Vector2(120.0, 40.0)))
		_put(down_hint, Rect2(Vector2(center.x - 330.0, center.y + 62.0), Vector2(660.0, 28.0)))
	severe_label.visible = _severe != null and not down
	_put(severe_label, Rect2(Vector2(center.x - 150.0, 58.0), Vector2(300.0, 28.0)))
	severe_hint.visible = severe_label.visible and not _severe.is_stable
	_put(severe_hint, Rect2(Vector2(center.x - 150.0, 94.0), Vector2(300.0, 24.0)))


## True when the weapon panel shows (on foot, not in a view, something to say).
func is_panel_visible() -> bool:
	return on_foot and player.gear.view_mode == PlayerGear.View.NONE and not player.health.is_wounded \
			and (player.loadout.current != GearCatalog.HANDS or player.gear.aiming or player.gear.shield_up)


## Place of the weapon panel: top left, under the status panel.
func get_weapon_rect() -> Rect2:
	var y: float = PANEL_FALLBACK_Y
	if world != null and world.get("hud") is SliceHud:
		var status: SliceHud = world.get("hud") as SliceHud
		if status.panel != null and status.visible:
			y = status.panel.position.y + status.panel.size.y + PANEL_GAP
		elif not status.visible:
			y = PANEL_X
	return Rect2(Vector2(PANEL_X, y), Vector2(PANEL_WIDTH, PANEL_HEIGHT))


# --- drawing -------------------------------------------------------------------------------------------------------

func _draw_all() -> void:
	if player == null or not is_instance_valid(player):
		return
	if is_panel_visible():
		_draw_weapon_panel()
	if player.gear.view_mode == PlayerGear.View.NONE:
		_draw_health()
	_draw_hits()
	_draw_crosshair()
	if player.gear.view_mode == PlayerGear.View.BINOCULARS:
		_draw_reticle()
	elif player.gear.view_mode == PlayerGear.View.CAMERA:
		_draw_viewfinder()
	if player.health.is_wounded:
		_draw_down_ring()
	if _severe != null and not player.health.is_wounded:
		_draw_severe()
	if _note_s > 0.0:
		_draw_note_back()
	if _shutter > 0.0:
		canvas.draw_rect(Rect2(Vector2.ZERO, canvas.size), Color(1.0, 1.0, 1.0, _shutter * 0.75))
	if _thumb_s > 0.0:
		_draw_thumbnail()
	if _flash > 0.0:
		canvas.draw_rect(Rect2(Vector2.ZERO, canvas.size), Color(1.0, 1.0, 0.97, clampf(_flash * 1.4, 0.0, 0.96)))


func _draw_weapon_panel() -> void:
	var rect: Rect2 = get_weapon_rect()
	_draw_plate(rect, NAVY)
	var item: GearItemData = player.loadout.get_current_item()
	var icon: StringName = item.model_id if item != null else &"hands"
	var tint: Color = Color.WHITE
	if item != null and item.magazine_size > 0 and player.loadout.get_loaded(item.item_id) <= 0:
		tint = Color(1.0, 0.75, 0.45)
	GearIcons.draw(canvas, icon, rect.position + Vector2(54.0, rect.size.y * 0.5), 82.0 if icon != &"hands" else 70.0, tint)
	if player.gear.state == PlayerGear.State.RELOADING:
		var ratio: float = 1.0 - clampf(player.gear.state_left_s / maxf(player.gear.state_total_s, 0.01), 0.0, 1.0)
		canvas.draw_rect(Rect2(rect.position + Vector2(10.0, rect.size.y - 5.0), Vector2((rect.size.x - 20.0) * ratio, 3.0)), WHITE)


## Green = health, blue = vest, round the minimap (partF §1).
func _draw_health() -> void:
	if _minimap_rect.size.x <= 0.0:
		# No minimap (a test yard, a mission inside): the same two bars as arcs in the corner.
		_minimap_rect = Rect2(canvas.size - Vector2(186.0, 186.0), Vector2(168.0, 168.0))
	var center: Vector2 = _minimap_rect.get_center()
	var radius: float = _minimap_rect.size.x * 0.5 + ARC_GAP
	var health: float = player.health.get_ratio()
	# Left half from the bottom up: health. Right half: vest.
	_draw_arc_bar(center, radius, 97.0, 263.0, health, GREEN if health > 0.35 else LOW_GREEN)
	if player.loadout.vest != &"":
		_draw_arc_bar(center, radius, 83.0, -83.0, player.loadout.get_vest_ratio(), BLUE)


func _draw_arc_bar(center: Vector2, radius: float, from_deg: float, to_deg: float, ratio: float, color: Color) -> void:
	canvas.draw_arc(center, radius, deg_to_rad(from_deg), deg_to_rad(to_deg), 40, Color(0.02, 0.04, 0.08, 0.62), ARC_WIDTH + 2.0, true)
	if ratio > 0.005:
		canvas.draw_arc(center, radius, deg_to_rad(from_deg), deg_to_rad(lerpf(from_deg, to_deg, ratio)), 40, color, ARC_WIDTH, true)


# Where it came from: a soft amber wedge round the middle.
func _draw_hits() -> void:
	var center: Vector2 = canvas.size * 0.5
	var view: Vector2 = player.get_view_angles()
	for hit: Dictionary in _hits:
		var direction: Vector3 = hit["direction"] as Vector3
		var angle: float = atan2(-direction.x, -direction.z) - view.x
		var alpha: float = clampf(float(hit["left"]) / 1.1, 0.0, 1.0)
		var middle: float = -PI * 0.5 - angle
		canvas.draw_arc(center, HIT_RADIUS, middle - 0.26, middle + 0.26, 20, Color(AMBER, alpha * 0.75), 6.0, true)
		canvas.draw_arc(center, HIT_RADIUS + 7.0, middle - 0.13, middle + 0.13, 14, Color(AMBER, alpha * 0.6), 5.0, true)


func _draw_crosshair() -> void:
	var gear: PlayerGear = player.gear
	var item: GearItemData = player.loadout.get_current_item()
	if player.health.is_wounded or gear.view_mode != PlayerGear.View.NONE or item == null:
		return
	var center: Vector2 = canvas.size * 0.5
	if not gear.aiming:
		return
	var color: Color = WHITE
	if gear.block_reason == LineOfFire.SURRENDERED:
		color = GREY
	elif gear.block_reason != &"":
		color = AMBER
	elif _heat_no_danger:
		color = Color(1.0, 0.86, 0.6)
	var shadow: Color = Color(0.0, 0.0, 0.0, 0.45)
	canvas.draw_circle(center, 2.6, shadow)
	canvas.draw_circle(center, 1.7, color)
	if gear.block_reason != &"" and gear.block_reason != LineOfFire.SURRENDERED:
		# The clear sign: a barred circle.
		canvas.draw_arc(center, 17.0, 0.0, TAU, 36, shadow, 5.0, true)
		canvas.draw_arc(center, 17.0, 0.0, TAU, 36, color, 3.0, true)
		canvas.draw_line(center + Vector2(-11.0, -11.0), center + Vector2(11.0, 11.0), color, 3.0, true)
		return
	var gap: float = _spread_px + 3.0
	var length: float = 12.0
	for direction: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var from: Vector2 = center + direction * gap
		canvas.draw_line(from, from + direction * length, shadow, 4.0)
		canvas.draw_line(from, from + direction * length, color, 2.0)
	if item.kind == GearItemData.KIND_FIREARM and gear.get_breath_ratio() < 0.999:
		canvas.draw_arc(center, gap + length + 8.0, deg_to_rad(60.0), deg_to_rad(lerpf(60.0, 120.0, gear.get_breath_ratio())), 16, Color(WHITE, 0.75), 2.5, true)
	if gear.aim_target != null and PlayerGear.is_threat(gear.aim_target) and gear.block_reason == &"":
		for corner: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(-1.0, 1.0), Vector2(1.0, 1.0)]:
			var at: Vector2 = center + corner * (gap * 0.72 + 5.0)
			canvas.draw_circle(at, 1.6, Color(AMBER, 0.9))


func _draw_reticle() -> void:
	var center: Vector2 = canvas.size * 0.5
	var line: Color = Color(0.05, 0.07, 0.09, 0.75)
	canvas.draw_line(center + Vector2(-150.0, 0.0), center + Vector2(150.0, 0.0), line, 1.4)
	canvas.draw_line(center + Vector2(0.0, -70.0), center + Vector2(0.0, 70.0), line, 1.4)
	for i: int in range(-6, 7):
		var tall: float = 9.0 if i % 2 == 0 else 5.0
		canvas.draw_line(center + Vector2(float(i) * 24.0, -tall), center + Vector2(float(i) * 24.0, tall), line, 1.4)
	for i: int in range(-2, 3):
		canvas.draw_line(center + Vector2(-6.0, float(i) * 24.0), center + Vector2(6.0, float(i) * 24.0), line, 1.4)


func _draw_viewfinder() -> void:
	var size: Vector2 = canvas.size
	var inner: Rect2 = Rect2(size * 0.12, size * 0.76)
	var line: Color = Color(1.0, 1.0, 1.0, 0.75)
	var arm: float = 34.0
	for corner: Vector2 in [Vector2.ZERO, Vector2(1.0, 0.0), Vector2(0.0, 1.0), Vector2.ONE]:
		var at: Vector2 = inner.position + inner.size * corner
		var in_x: float = 1.0 if corner.x < 0.5 else -1.0
		var in_y: float = 1.0 if corner.y < 0.5 else -1.0
		canvas.draw_line(at, at + Vector2(arm * in_x, 0.0), line, 2.0)
		canvas.draw_line(at, at + Vector2(0.0, arm * in_y), line, 2.0)
	for i: int in [1, 2]:
		var x: float = inner.position.x + inner.size.x * float(i) / 3.0
		var y: float = inner.position.y + inner.size.y * float(i) / 3.0
		canvas.draw_line(Vector2(x, inner.position.y), Vector2(x, inner.end.y), Color(1.0, 1.0, 1.0, 0.13), 1.0)
		canvas.draw_line(Vector2(inner.position.x, y), Vector2(inner.end.x, y), Color(1.0, 1.0, 1.0, 0.13), 1.0)
	var good: bool = _live_quality >= 45
	var focus: Color = Color(0.45, 0.95, 0.55, 0.95) if good else line
	var half: float = 26.0
	var center: Vector2 = size * 0.5
	for corner: Vector2 in [Vector2(-1.0, -1.0), Vector2(1.0, -1.0), Vector2(-1.0, 1.0), Vector2(1.0, 1.0)]:
		var at: Vector2 = center + corner * half
		canvas.draw_line(at, at - Vector2(corner.x * 12.0, 0.0), focus, 2.0)
		canvas.draw_line(at, at - Vector2(0.0, corner.y * 12.0), focus, 2.0)
	# How good the picture would be.
	var bar: Rect2 = Rect2(Vector2(center.x - 90.0, inner.end.y + 14.0), Vector2(180.0, 5.0))
	canvas.draw_rect(bar, Color(1.0, 1.0, 1.0, 0.18))
	canvas.draw_rect(Rect2(bar.position, Vector2(bar.size.x * float(_live_quality) / 100.0, bar.size.y)), focus)


func _draw_down_ring() -> void:
	var center: Vector2 = canvas.size * 0.5
	var injury: PlayerInjury = player.gear.injury
	var ratio: float = clampf(injury.down_left_s / maxf(injury.down_total_s, 0.01), 0.0, 1.0)
	canvas.draw_circle(center, 46.0, Color(0.02, 0.04, 0.08, 0.55))
	canvas.draw_arc(center, 42.0, -PI * 0.5, PI * 1.5, 48, Color(1.0, 1.0, 1.0, 0.16), 6.0, true)
	canvas.draw_arc(center, 42.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 48, WHITE if ratio > 0.25 else AMBER, 6.0, true)


func _draw_severe() -> void:
	var width: float = 240.0
	var at: Vector2 = Vector2(canvas.size.x * 0.5 - width * 0.5, 88.0)
	canvas.draw_rect(Rect2(at, Vector2(width, 5.0)), Color(0.0, 0.0, 0.0, 0.5))
	canvas.draw_rect(Rect2(at, Vector2(width * _severe.get_ratio(), 5.0)), GREEN if _severe.is_stable else AMBER)


func _draw_note_back() -> void:
	var width: float = note_label.get_theme_font(&"font").get_string_size(note_label.text, HORIZONTAL_ALIGNMENT_CENTER, -1.0, 20).x + 34.0
	var rect: Rect2 = Rect2(Vector2(canvas.size.x * 0.5 - width * 0.5, note_label.position.y - 3.0), Vector2(width, 34.0))
	_draw_plate(rect, Color(NAVY, NAVY.a * clampf(_note_s * 2.0, 0.0, 1.0)))


func _draw_thumbnail() -> void:
	if thumbnail == null:
		return
	var slide: float = smoothstep(0.0, 0.35, minf(_thumb_s, THUMB_SHOW_S - _thumb_s))
	var size: Vector2 = Vector2(208.0, 117.0)
	var at: Vector2 = Vector2(lerpf(-240.0, 26.0, slide), canvas.size.y * 0.44)
	canvas.draw_rect(Rect2(at - Vector2(8.0, 8.0), size + Vector2(16.0, 30.0)), Color(0.94, 0.94, 0.92))
	canvas.draw_texture_rect(thumbnail, Rect2(at, size), false)
	var stars: int = 1 if _photo_quality < 45 else (2 if _photo_quality < 75 else 3)
	for i: int in 3:
		canvas.draw_circle(at + Vector2(size.x * 0.5 + 18.0 * float(i - 1), size.y + 11.0), 4.5, Color(0.16, 0.42, 0.75) if i < stars else Color(0.75, 0.76, 0.78))


func _draw_plate(rect: Rect2, color: Color) -> void:
	var style: StyleBoxFlat = _plate_style()
	style.bg_color = color
	canvas.draw_style_box(style, rect)


static var _style: StyleBoxFlat = null


static func _plate_style() -> StyleBoxFlat:
	if _style == null:
		_style = StyleBoxFlat.new()
		_style.set_corner_radius_all(10)
		_style.corner_detail = 5
	return _style


# --- events ----------------------------------------------------------------------------------------------------------

func _on_hit(amount: float, direction: Vector3) -> void:
	if amount <= 0.0:
		return
	_hits.append({"direction": direction, "left": 1.6})
	if _hits.size() > 5:
		_hits.remove_at(0)


func _on_photo(subjects: Array[StringName], quality: int) -> void:
	_shutter = 1.0
	_photo_quality = quality
	if subjects.is_empty():
		show_note("COMBAT_NOTE_PHOTO_EMPTY")
		return
	show_note("COMBAT_NOTE_PHOTO_GOOD" if quality >= 45 else "COMBAT_NOTE_PHOTO_WEAK")
	# The saved picture comes a frame or two later.
	for i: int in 20:
		await get_tree().process_frame
		var entries: Array = EvidenceLog.get_entries()
		if entries.is_empty():
			return
		var path: String = str((entries[entries.size() - 1] as Dictionary).get("photo", ""))
		if not path.is_empty():
			var image: Image = Image.load_from_file(path)
			if image != null:
				thumbnail = ImageTexture.create_from_image(image)
				_thumb_s = THUMB_SHOW_S
			return


# --- small helpers -----------------------------------------------------------------------------------------------------

func _full_rect(shader_path: String) -> ColorRect:
	var rect: ColorRect = ColorRect.new()
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.visible = false
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = load(shader_path) as Shader
	rect.material = material
	add_child(rect)
	return rect


func _label(font_size: int, font: StringName, color: Color, outlined: bool = false) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_override(&"font", UIManager.get_font(font))
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	if outlined:
		label.add_theme_constant_override(&"outline_size", 5)
		label.add_theme_color_override(&"font_outline_color", Color(0.0, 0.02, 0.05, 0.75))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.clip_text = false
	label.text_direction = Control.TEXT_DIRECTION_RTL
	canvas.add_child(label)
	return label


func _put(label: Label, rect: Rect2, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER) -> void:
	label.position = rect.position
	label.size = rect.size
	# In a right-to-left label "left" means the start of the line, on the right.
	label.horizontal_alignment = align


# Long magazine rows get a smaller font instead of running out of the panel.
func _fit(label: Label, width: float, normal_size: int) -> void:
	var font: Font = label.get_theme_font(&"font")
	var size: int = normal_size
	while size > 13 and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, size).x > width:
		size -= 1
	if label.get_theme_font_size(&"font_size") != size:
		label.add_theme_font_size_override(&"font_size", size)


static func _short(value: float) -> String:
	return str(roundi(value)) if is_equal_approx(value, roundf(value)) else "%.1f" % value
