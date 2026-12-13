class_name WorldSignFactory
extends RefCounted
## Hebrew signs as textures: a SubViewport with a Label (UIManager font, tr() text) renders once
## and its ViewportTexture goes on a quad (glow shader, so the letters light up at night).
## The emblem of the police (silver badge, cap, crossed pistol and rifle) is drawn the same way.

const SIGN_PIXELS_PER_METER: float = 160.0
const SIGN_FONT_KIND: StringName = &"ui_bold"
const TITLE_FONT_KIND: StringName = &"title_black"


## Creates a SubViewport under [param holder] that renders [param text_key] once and returns its texture.
static func make_text_texture(holder: Node, text_key: String, size_px: Vector2i, bg: Color, fg: Color,
		font_size: int, border: Color = Color(0, 0, 0, 0), font_kind: StringName = SIGN_FONT_KIND) -> Texture2D:
	var vp: SubViewport = SubViewport.new()
	vp.name = "SignViewport_%s" % text_key
	vp.size = size_px
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var panel: ColorRect = ColorRect.new()
	# The project lays Controls out right-to-left; inside the sign viewport keep plain coordinates.
	panel.layout_direction = Control.LAYOUT_DIRECTION_LTR
	panel.color = bg
	panel.size = Vector2(size_px)
	vp.add_child(panel)
	if border.a > 0.0:
		var inner: ReferenceRect = ReferenceRect.new()
		inner.layout_direction = Control.LAYOUT_DIRECTION_LTR
		inner.border_color = border
		inner.border_width = maxf(3.0, float(size_px.y) * 0.04)
		inner.editor_only = false
		var inset: float = float(size_px.y) * 0.07
		inner.position = Vector2(inset, inset)
		inner.size = Vector2(size_px) - Vector2(inset, inset) * 2.0
		vp.add_child(inner)
	var label: Label = Label.new()
	label.layout_direction = Control.LAYOUT_DIRECTION_LTR
	label.text_direction = Control.TEXT_DIRECTION_RTL
	label.text = holder.tr(text_key)
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size = Vector2(size_px)
	label.add_theme_color_override(&"font_color", fg)
	label.add_theme_font_size_override(&"font_size", font_size)
	var font: Font = _font(holder, font_kind)
	if font != null:
		label.add_theme_font_override(&"font", font)
	vp.add_child(label)
	holder.add_child(vp)
	return vp.get_texture()


## Emblem texture: silver shield badge, police cap on top, crossed pistol and rifle.
static func make_emblem_texture(holder: Node, size_px: int) -> Texture2D:
	var vp: SubViewport = SubViewport.new()
	vp.name = "EmblemViewport"
	vp.size = Vector2i(size_px, size_px)
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var drawing: WorldEmblemDrawing = WorldEmblemDrawing.new()
	drawing.layout_direction = Control.LAYOUT_DIRECTION_LTR
	drawing.size = Vector2(size_px, size_px)
	vp.add_child(drawing)
	holder.add_child(vp)
	return vp.get_texture()


## A quad that shows [param texture] (glowing a little at night). Faces +Z.
static func make_sign_quad(texture: Texture2D, size_m: Vector2, night_energy: float = 1.2,
		day_energy: float = 0.0, double_sided: bool = false) -> MeshInstance3D:
	var quad: QuadMesh = QuadMesh.new()
	quad.size = size_m
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat: ShaderMaterial = WorldMaterials.make_glow(Color.WHITE, Color(1.0, 0.95, 0.85), day_energy,
			night_energy, texture)
	mi.material_override = mat
	if double_sided:
		var back: MeshInstance3D = MeshInstance3D.new()
		back.mesh = quad
		back.material_override = mat
		back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		back.rotation = Vector3(0.0, PI, 0.0)
		back.name = "Back"
		mi.add_child(back)
	return mi


static func _font(_holder: Node, kind: StringName) -> Font:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	var ui: Node = tree.root.get_node_or_null(^"UIManager")
	if ui != null and ui.has_method(&"get_font"):
		var f: Variant = ui.call(&"get_font", kind)
		if f is Font:
			var font: Font = f
			return font
	return null
