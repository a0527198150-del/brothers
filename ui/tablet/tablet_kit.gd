class_name TabletKit
extends RefCounted
## Look of the tablet and the map (partF palette: police navy, silver, gold, off-white, siren red / blue,
## steel grey frame) and small builders for its labels, cards, bars and buttons. Fonts come from
## UIManager (Heebo for text, Rubik for headers); the root layout is right-to-left.

const NAVY: Color = Color("#1B2A4A")
const SCREEN: Color = Color(0.055, 0.08, 0.14, 0.98)
const CARD: Color = Color(0.1, 0.14, 0.24, 0.96)
const CARD_LOCKED: Color = Color(0.09, 0.1, 0.13, 0.96)
const SILVER: Color = Color("#C0C6CE")
const GOLD: Color = Color("#D4A72C")
const OFF_WHITE: Color = Color("#F2F2EE")
const DIM: Color = Color(0.62, 0.66, 0.72)
const SIREN_RED: Color = Color("#C8102E")
const SIREN_BLUE: Color = Color("#1F5FD6")
const STEEL: Color = Color("#5A6270")
const FRAME_BLACK: Color = Color(0.03, 0.03, 0.04)
const GOOD: Color = Color("#3FA34D")
const WARN: Color = Color("#E07B2A")
const TRUST_BLUE: Color = Color(0.36, 0.6, 0.98)

const FRAME_BORDER_PX: int = 18
const FRAME_RADIUS: int = 26
const CARD_RADIUS: int = 10
const CARD_PADDING: int = 14
const ROW_PADDING: int = 8
const TEXT_SIZE: int = 22
const SMALL_SIZE: int = 18
const TINY_SIZE: int = 15
const TITLE_SIZE: int = 30
const BIG_SIZE: int = 40
const TAB_BUTTON_SIZE: int = 22
const BAR_HEIGHT: float = 16.0


## Flat box with rounded corners.
static func box(color: Color, radius: int = CARD_RADIUS, padding: int = CARD_PADDING) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(padding)
	return style


## The tablet's thick black frame with a steel edge.
static func frame_box() -> StyleBoxFlat:
	var style: StyleBoxFlat = box(SCREEN, FRAME_RADIUS, 10)
	style.border_color = FRAME_BLACK
	style.set_border_width_all(FRAME_BORDER_PX)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.6)
	style.shadow_size = 16
	style.expand_margin_left = 2.0
	style.expand_margin_right = 2.0
	return style


## A card (one row or block inside a tab).
static func add_card(parent: Control, color: Color = CARD, padding: int = CARD_PADDING) -> PanelContainer:
	var card: PanelContainer = PanelContainer.new()
	card.add_theme_stylebox_override(&"panel", box(color, CARD_RADIUS, padding))
	parent.add_child(card)
	return card


## A label with already-translated [param text].
static func add_text(parent: Control, text: String, size: int = TEXT_SIZE, color: Color = OFF_WHITE,
		kind: StringName = &"ui") -> Label:
	var label: Label = Label.new()
	label.text = text
	# Hebrew lines are right-to-left paragraphs even when they start with a number or a key name
	# (automatic detection would see the Latin first and flip the order).
	label.text_direction = Control.TEXT_DIRECTION_RTL
	label.add_theme_font_size_override(&"font_size", size)
	label.add_theme_color_override(&"font_color", color)
	var font: Font = UIManager.get_font(kind) if is_instance_valid(UIManager) else null
	if font != null:
		label.add_theme_font_override(&"font", font)
	parent.add_child(label)
	return label


## A label that wraps (long Hebrew sentences).
static func add_paragraph(parent: Control, text: String, size: int = SMALL_SIZE, color: Color = DIM) -> Label:
	var label: Label = add_text(parent, text, size, color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(120.0, 0.0)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


## A section header (Rubik).
static func add_header(parent: Control, text: String, color: Color = SILVER) -> Label:
	return add_text(parent, text, TITLE_SIZE, color, &"title")


## A number, money or "3 / 7" in its own left-to-right label (keeps digit order inside the RTL layout).
static func add_value(parent: Control, text: String, size: int = TEXT_SIZE, color: Color = OFF_WHITE,
		kind: StringName = &"ui_bold") -> Label:
	var label: Label = add_text(parent, text, size, color, kind)
	label.text_direction = Control.TEXT_DIRECTION_LTR
	return label


## Gives the choice to [param control] once this frame's layout is done (if its screen is still there).
static func focus_later(control: Control) -> void:
	_focus_now.call_deferred(weakref(control))


static func _focus_now(kept: WeakRef) -> void:
	var control: Control = kept.get_ref() as Control
	if control != null and control.is_inside_tree() and control.is_visible_in_tree() and control.focus_mode != Control.FOCUS_NONE:
		control.grab_focus()


## A button with already-translated [param text].
static func add_button(parent: Control, text: String, size: int = SMALL_SIZE) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.add_theme_font_size_override(&"font_size", size)
	button.focus_mode = Control.FOCUS_ALL
	var normal: StyleBoxFlat = box(Color(0.13, 0.19, 0.31), 8, 8)
	var hover: StyleBoxFlat = box(Color(0.18, 0.27, 0.45), 8, 8)
	var pressed: StyleBoxFlat = box(SIREN_BLUE.darkened(0.2), 8, 8)
	var disabled: StyleBoxFlat = box(Color(0.12, 0.13, 0.16), 8, 8)
	var focus: StyleBoxFlat = box(Color(0.0, 0.0, 0.0, 0.0), 8, 8)
	focus.draw_center = false
	focus.border_color = GOLD
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override(&"normal", normal)
	button.add_theme_stylebox_override(&"hover", hover)
	button.add_theme_stylebox_override(&"pressed", pressed)
	button.add_theme_stylebox_override(&"disabled", disabled)
	button.add_theme_stylebox_override(&"focus", focus)
	button.add_theme_color_override(&"font_disabled_color", Color(0.45, 0.48, 0.53))
	parent.add_child(button)
	return button


## A horizontal row (right to left).
static func add_row(parent: Control, separation: int = 10) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", separation)
	parent.add_child(row)
	return row


## A vertical column.
static func add_column(parent: Control, separation: int = 8) -> VBoxContainer:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override(&"separation", separation)
	parent.add_child(column)
	return column


## Stretchy empty space in a row.
static func add_spacer(parent: Control) -> Control:
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(spacer)
	return spacer


## A progress bar 0..1 that fills from the right (RTL), with [param color].
static func add_bar(parent: Control, fraction: float, color: Color, width: float = 260.0) -> TabletBar:
	var bar: TabletBar = TabletBar.new()
	bar.fraction = fraction
	bar.fill_color = color
	bar.custom_minimum_size = Vector2(width, BAR_HEIGHT)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(bar)
	return bar


## A scroll area that fills the tab, with a column inside.
static func add_scroll_column(parent: Control, separation: int = 10) -> VBoxContainer:
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override(&"separation", separation)
	scroll.add_child(column)
	return column


## Colour of a crime tier (partF crime-meter colours: red, orange, yellow, green, green).
static func tier_color(tier: int) -> Color:
	if is_instance_valid(CrimeSystem):
		return CrimeSystem.get_tier_color(tier)
	return DIM


## Frees every child of [param node] right away (rebuilding a list).
static func clear_children(node: Node) -> void:
	for child: Node in node.get_children():
		node.remove_child(child)
		child.queue_free()
