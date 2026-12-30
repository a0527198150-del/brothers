class_name TabletTab
extends VBoxContainer
## Base of a tablet tab: built from a TabletContext, rebuilt by refresh(), cheaply updated by
## live_update(). A tab never calls the tablet; it asks through its signals.

## Show a short line at the bottom of the tablet.
signal notice_requested(text: String)
## Close the tablet (e.g. after "to the briefing").
signal close_requested
## Switch to another tab.
signal tab_requested(tab_id: StringName)
## Show a world point on the map tab.
signal map_point_requested(world_position: Vector3)

var context: TabletContext = null
var tab_id: StringName = &""


## Gives the tab its context and builds it.
func setup(tablet_context: TabletContext, id: StringName) -> void:
	context = tablet_context
	tab_id = id
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override(&"separation", 10)
	refresh()


## Rebuilds the whole tab from the game state.
func refresh() -> void:
	pass


## Cheap update while the tab is shown (clock-driven values); default rebuilds nothing.
func live_update() -> void:
	pass


## The control that gets the focus when the tab opens (keyboard / pad).
func first_focus() -> Control:
	return _find_focusable(self)


## True when the tab uses the left stick itself (the map pans with it).
func uses_left_stick() -> bool:
	return false


## After a rebuild: the focus goes back to the button that carries [param value] in its meta [param key].
func focus_by_meta(key: StringName, value: Variant, node: Node = self) -> bool:
	for child: Node in node.get_children():
		if not child.is_queued_for_deletion() and child is Control and child.has_meta(key) and child.get_meta(key) == value and (child as Control).is_visible_in_tree():
			(child as Control).grab_focus.call_deferred()
			return true
		if focus_by_meta(key, value, child):
			return true
	return false


func _find_focusable(node: Node) -> Control:
	for child: Node in node.get_children():
		if child is Control and (child as Control).focus_mode == Control.FOCUS_ALL and (child as Control).is_visible_in_tree():
			if not (child is BaseButton and (child as BaseButton).disabled):
				return child as Control
		var inner: Control = _find_focusable(child)
		if inner != null:
			return inner
	return null
