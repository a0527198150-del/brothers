class_name SignAtlas
extends Node
## All Hebrew signs of the city on one texture: every text + style is drawn once into a big SubViewport, and the
## chunks' sign quads (street-name blades, shop boards) use their piece of it, so all signs of a square are one
## draw call. The node lives under the tree's root; SignAtlas.get_atlas(tree) makes it at the first call.

const NODE_NAME: String = "SignAtlas"
const META: StringName = &"sign_atlas"
const PAGE_PX: int = 2048
const GAP_PX: int = 4
const BLADE_PX_H: int = 68
const BOARD_PX_H: int = 104
const BLADE_STYLE: StringName = &"blade"

## style -> [background, letters, border (alpha 0 = none)]
const STYLES: Dictionary[StringName, Array] = {
	&"blade": [Color(0.02, 0.32, 0.17), Color(0.95, 0.97, 0.95), Color(0.9, 0.95, 0.9)],
	&"shop": [Color(0.09, 0.13, 0.2), Color(0.97, 0.93, 0.8), Color(0.75, 0.62, 0.3)],
	&"shop_red": [Color(0.42, 0.06, 0.05), Color(0.98, 0.94, 0.85), Color(0.9, 0.75, 0.4)],
	&"shop_green": [Color(0.05, 0.24, 0.13), Color(0.97, 0.95, 0.84), Color(0.85, 0.7, 0.3)],
	&"shop_white": [Color(0.88, 0.87, 0.83), Color(0.12, 0.13, 0.16), Color(0.3, 0.3, 0.32)],
	&"grocery": [Color(0.08, 0.22, 0.12), Color(0.98, 0.94, 0.8), Color(0.85, 0.7, 0.3)],
	&"works": [Color(0.93, 0.5, 0.06), Color(0.05, 0.05, 0.05), Color(0.05, 0.05, 0.05)],
	&"highway": [Color(0.02, 0.3, 0.16), Color(0.96, 0.97, 0.96), Color(0.95, 0.97, 0.95)],
	&"road": [Color(0.86, 0.86, 0.83), Color(0.05, 0.05, 0.06), Color(0.05, 0.05, 0.06)],
	&"police": [Color(0.05, 0.12, 0.3), Color(0.95, 0.96, 0.98), Color(0.75, 0.78, 0.82)],
	&"industrial": [Color(0.8, 0.62, 0.08), Color(0.07, 0.07, 0.07), Color(0.07, 0.07, 0.07)],
	&"wood": [Color(0.28, 0.18, 0.1), Color(0.95, 0.88, 0.7), Color(0.16, 0.1, 0.06)],
	&"stone": [Color(0.52, 0.49, 0.43), Color(0.12, 0.11, 0.1), Color(0.36, 0.33, 0.28)],
	&"neon_blue": [Color(0.02, 0.03, 0.06), Color(0.35, 0.75, 1.0), Color(0.2, 0.5, 0.95)],
	&"neon_red": [Color(0.05, 0.02, 0.02), Color(1.0, 0.35, 0.28), Color(0.95, 0.2, 0.15)],
}


class Page:
	var viewport: SubViewport
	var material: ShaderMaterial
	var x: int = 0
	var y: int = 0
	var row: int = 0


var pages: Array[Page] = []
var _regions: Dictionary[String, Vector4] = {}
var _page_of: Dictionary[String, int] = {}


## The atlas of [param tree] (made at the first call; usable at once, also while the tree is still busy).
static func get_atlas(tree: SceneTree) -> SignAtlas:
	if tree.root.has_meta(META):
		var known: Variant = tree.root.get_meta(META)
		if is_instance_valid(known):
			return known
	var node: SignAtlas = SignAtlas.new()
	node.name = NODE_NAME
	tree.root.set_meta(META, node)
	tree.root.add_child.call_deferred(node)
	return node


## Piece of the atlas for a text in a style: x, y, width, height in 0..1. [param aspect] = width / height of the board.
func region(text_key: String, style: StringName, aspect: float) -> Vector4:
	var h: int = BLADE_PX_H if style == BLADE_STYLE else BOARD_PX_H
	var w: int = clampi(roundi(float(h) * aspect), h, PAGE_PX / 2)
	var id: String = "%s|%s|%d" % [text_key, style, w]
	if _regions.has(id):
		return _regions[id]
	var page: Page = pages[pages.size() - 1] if not pages.is_empty() else _new_page()
	if page.x + w > PAGE_PX:
		page.x = 0
		page.y += page.row + GAP_PX
		page.row = 0
	if page.y + h > PAGE_PX:
		page = _new_page()
	_draw(page, text_key, style, Rect2i(page.x, page.y, w, h))
	var r: Vector4 = Vector4(float(page.x), float(page.y), float(w), float(h)) / float(PAGE_PX)
	_regions[id] = r
	_page_of[id] = pages.size() - 1
	page.x += w + GAP_PX
	page.row = maxi(page.row, h)
	page.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	return r


## Page number of a text in a style (after region()).
func page_of(text_key: String, style: StringName, aspect: float) -> int:
	var h: int = BLADE_PX_H if style == BLADE_STYLE else BOARD_PX_H
	return _page_of.get("%s|%s|%d" % [text_key, style, clampi(roundi(float(h) * aspect), h, PAGE_PX / 2)], 0)


func material_of(page: int) -> Material:
	return pages[page].material


func _new_page() -> Page:
	var p: Page = Page.new()
	p.viewport = SubViewport.new()
	p.viewport.name = "Page%d" % pages.size()
	p.viewport.size = Vector2i(PAGE_PX, PAGE_PX)
	p.viewport.disable_3d = true
	p.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(p.viewport)
	p.material = WorldMaterials.make_glow(Color.WHITE, Color(1.0, 0.96, 0.88), 0.0, 1.1, p.viewport.get_texture())
	pages.append(p)
	return p


func _draw(page: Page, text_key: String, style: StringName, r: Rect2i) -> void:
	var look: Array = STYLES.get(style, STYLES[&"shop"])
	var box: ColorRect = ColorRect.new()
	box.layout_direction = Control.LAYOUT_DIRECTION_LTR
	box.color = look[0]
	box.position = Vector2(r.position)
	box.size = Vector2(r.size)
	page.viewport.add_child(box)
	var frame: ReferenceRect = ReferenceRect.new()
	frame.layout_direction = Control.LAYOUT_DIRECTION_LTR
	frame.border_color = look[2]
	frame.border_width = 3.0
	frame.editor_only = false
	frame.position = Vector2(4.0, 4.0)
	frame.size = Vector2(r.size) - Vector2(8.0, 8.0)
	box.add_child(frame)
	var label: Label = Label.new()
	label.layout_direction = Control.LAYOUT_DIRECTION_LTR
	label.text_direction = Control.TEXT_DIRECTION_RTL
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = tr(text_key)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override(&"font_color", look[1])
	var font: Font = WorldSignFactory._font(self, &"ui_bold")
	var px: int = roundi(float(r.size.y) * 0.6)
	if font != null:
		label.add_theme_font_override(&"font", font)
		var wide: float = font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		if wide > float(r.size.x) - 28.0:
			px = maxi(12, floori(float(px) * (float(r.size.x) - 28.0) / wide))
	label.add_theme_font_size_override(&"font_size", px)
	label.size = Vector2(r.size)
	box.add_child(label)
