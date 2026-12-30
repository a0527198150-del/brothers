class_name TabMap
extends TabletTab
## Map tab: the city map (CityMapView), a legend of the icons, and "to me" / "clear waypoint" buttons.

const LEGEND: Array[Dictionary] = [
	{"kind": &"player", "key": "MAP_LEGEND_PLAYER"},
	{"kind": &"car", "key": "MAP_LEGEND_CAR"},
	{"kind": MapMarkers.KIND_STATION, "key": "MAP_LEGEND_STATION"},
	{"kind": MapMarkers.KIND_STORY, "key": "MAP_LEGEND_STORY"},
	{"kind": MapMarkers.KIND_SIDE, "key": "MAP_LEGEND_SIDE"},
	{"kind": MapMarkers.KIND_DISPATCH, "key": "MAP_LEGEND_DISPATCH"},
	{"kind": MapMarkers.KIND_UNIT, "key": "MAP_LEGEND_UNIT"},
	{"kind": MapMarkers.KIND_CAMERA, "key": "MAP_LEGEND_CAMERA"},
	{"kind": MapLayers.KIND_HOT_SPOT, "key": "MAP_LEGEND_HOT_SPOT"},
	{"kind": MapLayers.KIND_MEETING, "key": "MAP_LEGEND_MEETING"},
	{"kind": MapLayers.KIND_MARKED_CAR, "key": "MAP_LEGEND_MARKED_CAR"},
	{"kind": MapMarkers.KIND_WAYPOINT, "key": "MAP_LEGEND_WAYPOINT"},
]

var view: CityMapView = null
var _clear_button: Button = null
var _hint: Label = null


func refresh() -> void:
	if view != null:
		_update_buttons()
		return
	view = CityMapView.new()
	view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(view)
	view.setup(context.painter, context.map_settings, context.probe)
	UnitOrdersPanel.attach(self, view)
	view.waypoint_set.connect(func(_p: Vector3) -> void:
		notice_requested.emit(tr("MAP_WAYPOINT_SET"))
		_update_buttons())
	view.marked.connect(func(_p: Vector3, index: int) -> void:
		notice_requested.emit(tr("OFF_MAP_MARKED").format({"letter": ["A", "B", "C"][clampi(index, 0, 2)]})))
	view.waypoint_cleared.connect(func() -> void:
		notice_requested.emit(tr("MAP_WAYPOINT_CLEARED"))
		_update_buttons())
	var layers: HBoxContainer = TabletKit.add_row(self, 8)
	TabletKit.add_text(layers, tr("MAP_LAYERS"), TabletKit.TINY_SIZE, TabletKit.DIM)
	for layer: StringName in MapLayers.LAYERS:
		var toggle: Button = TabletKit.add_button(layers, tr("MAP_LAYER_" + String(layer).to_upper()), TabletKit.TINY_SIZE)
		toggle.toggle_mode = true
		toggle.button_pressed = MapLayers.is_on(layer)
		toggle.set_meta(&"layer", layer)
		toggle.toggled.connect(func(on: bool) -> void:
			MapLayers.set_on(layer, on)
			view.queue_redraw())
	var bottom: HBoxContainer = TabletKit.add_row(self, 10)
	var legend: HFlowContainer = HFlowContainer.new()
	legend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	legend.add_theme_constant_override(&"h_separation", 14)
	bottom.add_child(legend)
	for item: Dictionary in LEGEND:
		var chip: HBoxContainer = TabletKit.add_row(legend, 4)
		var icon: LegendIcon = LegendIcon.new()
		icon.kind = item["kind"] as StringName
		icon.font = context.painter.bold_font
		chip.add_child(icon)
		TabletKit.add_text(chip, tr(str(item["key"])), TabletKit.TINY_SIZE, TabletKit.SILVER)
	var me: Button = TabletKit.add_button(bottom, tr("MAP_CENTER_ON_ME"))
	me.pressed.connect(view.center_on_player)
	_clear_button = TabletKit.add_button(bottom, tr("MAP_CLEAR_WAYPOINT"))
	_clear_button.pressed.connect(_on_clear)
	_hint = TabletKit.add_text(self, "", TabletKit.TINY_SIZE, TabletKit.DIM)
	_update_buttons()


func live_update() -> void:
	if view == null:
		return
	var pad: bool = GameState.last_input_device == "pad"
	view.show_cross = pad or view.pick_mode
	_hint.text = tr("MAP_HINT_PAD") if pad else tr("MAP_HINT_MOUSE")
	_update_buttons()


func first_focus() -> Control:
	return view


func uses_left_stick() -> bool:
	return view != null and view.has_focus()


## Shows a world point (e.g. "mark on map" of a mission).
func show_point(world_position: Vector3) -> void:
	if view != null:
		view.center_on(world_position)


func _update_buttons() -> void:
	if _clear_button != null:
		_clear_button.disabled = not MapMarkers.has_waypoint()


func _on_clear() -> void:
	MapMarkers.clear_waypoint()
	notice_requested.emit(tr("MAP_WAYPOINT_CLEARED"))
	_update_buttons()


## One legend icon (same drawing as on the map).
class LegendIcon:
	extends Control

	const ICON_SIZE: float = 22.0
	const ICON_RADIUS: float = 7.0

	var kind: StringName = &""
	var font: Font = null

	func _ready() -> void:
		custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var at: Vector2 = size * 0.5
		if kind == &"player":
			MapIcons.draw_player(self, at, ICON_RADIUS, 0.0)
		elif kind == &"car":
			MapIcons.draw_police_car(self, at, ICON_RADIUS, 0.0)
		else:
			var label: String = "1" if kind == MapMarkers.KIND_UNIT else ""
			MapIcons.draw_marker(self, kind, at, ICON_RADIUS, label, font)
