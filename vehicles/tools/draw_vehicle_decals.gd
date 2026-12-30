extends SceneTree
## Draws assets/vehicles/vehicle_decals.png (see VehicleDecals). Needs a renderer:
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy \
##       -s res://vehicles/tools/draw_vehicle_decals.gd

const WAIT_FRAMES: int = 6
## Drawn larger and scaled down (smooth edges; the Compatibility renderer has no 2D MSAA).
const SUPERSAMPLE: int = 2
const GLYPH_FONT_PX: int = 76


class Sheet:
	extends Node2D
	var bold: Font
	var black: Font

	func _draw() -> void:
		for i: int in 10:
			_glyph(i, str(i))
		_glyph(VehicleDecals.HYPHEN_INDEX, "-")
		for i: int in VehicleDecals.PLATE_LETTERS.length():
			_glyph(VehicleDecals.FIRST_LETTER_INDEX + i, VehicleDecals.PLATE_LETTERS[i])
		_plate()
		_badge()
		for id: StringName in VehicleDecals.TEXTS + VehicleDecals.SMALL_TEXTS:
			_text(tr("CAR_DECAL_" + String(id).to_upper()), VehicleDecals.text_pixels(id), Color.WHITE, black)

	func _glyph(index: int, text: String) -> void:
		var cell: Vector2 = VehicleDecals.GLYPH
		var at: Vector2 = Vector2(float(index % VehicleDecals.GLYPHS_PER_ROW) * cell.x,
				float(index / VehicleDecals.GLYPHS_PER_ROW) * cell.y)
		var w: float = bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, GLYPH_FONT_PX).x
		draw_string(bold, at + Vector2((cell.x - w) * 0.5, cell.y * 0.5 + float(GLYPH_FONT_PX) * 0.35), text,
				HORIZONTAL_ALIGNMENT_LEFT, -1, GLYPH_FONT_PX, Color.WHITE)

	## Text as large as fits in [param rect], centred.
	func _text(text: String, rect: Rect2, color: Color, font: Font, margin: float = 6.0) -> void:
		var size_px: int = 100
		var extent: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px)
		var ink_h: float = float(size_px) * 0.78
		var k: float = minf((rect.size.x - margin * 2.0) / extent.x, (rect.size.y - margin * 2.0) / ink_h)
		var fs: int = maxi(8, floori(float(size_px) * k))
		var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var base: Vector2 = Vector2(rect.position.x + (rect.size.x - w) * 0.5, rect.get_center().y + float(fs) * 0.35)
		draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)

	func _plate() -> void:
		var r: Rect2 = VehicleDecals.PLATE_RECT
		draw_rect(r, Color(0.1, 0.12, 0.2))
		draw_rect(r.grow(-4.0), Color(0.93, 0.94, 0.95))
		draw_rect(Rect2(r.position + Vector2(4, 4), Vector2(r.size.x - 8.0, 30.0)), Color(0.08, 0.2, 0.55))
		_text(tr("CAR_DECAL_CITY"), Rect2(r.position + Vector2(100, 3), Vector2(r.size.x - 200.0, 32.0)), Color.WHITE,
				bold, 3.0)

	## Silver shield, police cap on top, crossed rifle and pistol, the force's name on a navy ribbon.
	func _badge() -> void:
		var o: Vector2 = VehicleDecals.BADGE_RECT.position
		var shield: PackedVector2Array = PackedVector2Array([Vector2(40, 82), Vector2(84, 70), Vector2(128, 84),
				Vector2(172, 70), Vector2(216, 82), Vector2(218, 126), Vector2(206, 176), Vector2(176, 216),
				Vector2(128, 250), Vector2(80, 216), Vector2(50, 176), Vector2(38, 126)])
		_poly(o, shield, Color(0.4, 0.43, 0.48))
		var c: Vector2 = Vector2(128, 158)
		_poly(o, _scaled(shield, c, 0.94), Color(0.86, 0.88, 0.91))
		_poly(o, _scaled(shield, c, 0.86), Color(0.62, 0.65, 0.7))
		_poly(o, _scaled(shield, c, 0.82), Color(0.78, 0.8, 0.84))
		# Rays.
		for i: int in 12:
			var a: float = TAU * float(i) / 12.0
			var dir: Vector2 = Vector2.from_angle(a)
			var side: Vector2 = dir.orthogonal() * 7.0
			_poly(o, PackedVector2Array([c, c + dir * 64.0 + side, c + dir * 64.0 - side]), Color(0.86, 0.88, 0.91))
		# Rifle and pistol, crossed.
		draw_set_transform(o + c + Vector2(0, 2), deg_to_rad(-36.0))
		draw_rect(Rect2(-68, -4, 74, 8), Color(0.16, 0.17, 0.19))
		draw_rect(Rect2(-24, -7, 40, 14), Color(0.13, 0.14, 0.16))
		draw_rect(Rect2(-14, 6, 8, 18), Color(0.13, 0.14, 0.16))
		draw_colored_polygon(PackedVector2Array([Vector2(14, -6), Vector2(66, -8), Vector2(66, 14), Vector2(14, 6)]),
				Color(0.44, 0.25, 0.11))
		draw_set_transform(o + c + Vector2(0, 2), deg_to_rad(36.0))
		draw_rect(Rect2(-50, -7, 66, 14), Color(0.2, 0.21, 0.23))
		draw_rect(Rect2(-52, -2, 8, 5), Color(0.1, 0.1, 0.11))
		draw_colored_polygon(PackedVector2Array([Vector2(4, 5), Vector2(20, 5), Vector2(30, 36), Vector2(14, 38)]),
				Color(0.35, 0.2, 0.09))
		draw_set_transform(Vector2.ZERO, 0.0)
		# Ribbon with the name.
		var ribbon: Rect2 = Rect2(o + Vector2(48, 190), Vector2(160, 30))
		draw_rect(ribbon, Color(0.05, 0.08, 0.2))
		_text(tr("CAR_DECAL_FORCE"), ribbon, Color(0.95, 0.96, 0.98), bold, 3.0)
		# Police cap.
		_ellipse(o + Vector2(128, 44), Vector2(66, 30), Color(0.05, 0.08, 0.2))
		draw_rect(Rect2(o + Vector2(74, 52), Vector2(108, 16)), Color(0.03, 0.045, 0.1))
		draw_rect(Rect2(o + Vector2(74, 64), Vector2(108, 4)), Color(0.8, 0.82, 0.86))
		_ellipse(o + Vector2(128, 74), Vector2(62, 11), Color(0.015, 0.015, 0.02))
		_ellipse(o + Vector2(128, 48), Vector2(12, 14), Color(0.86, 0.88, 0.91))

	func _scaled(points: PackedVector2Array, center: Vector2, k: float) -> PackedVector2Array:
		var out: PackedVector2Array = PackedVector2Array()
		for p: Vector2 in points:
			out.append(center + (p - center) * k)
		return out

	func _poly(o: Vector2, points: PackedVector2Array, color: Color) -> void:
		var out: PackedVector2Array = PackedVector2Array()
		for p: Vector2 in points:
			out.append(o + p)
		draw_colored_polygon(out, color)

	func _ellipse(c: Vector2, r: Vector2, color: Color) -> void:
		var pts: PackedVector2Array = PackedVector2Array()
		for i: int in 32:
			pts.append(c + Vector2(cos(TAU * i / 32.0) * r.x, sin(TAU * i / 32.0) * r.y))
		draw_colored_polygon(pts, color)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var ui: Node = root.get_node("UIManager")
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(int(VehicleDecals.SIZE), int(VehicleDecals.SIZE)) * SUPERSAMPLE
	viewport.transparent_bg = true
	viewport.disable_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var sheet: Sheet = Sheet.new()
	sheet.scale = Vector2.ONE * float(SUPERSAMPLE)
	sheet.bold = ui.call(&"get_font", &"ui_bold")
	sheet.black = ui.call(&"get_font", &"ui_black")
	viewport.add_child(sheet)
	for i: int in WAIT_FRAMES:
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	image.fix_alpha_edges()
	image.resize(int(VehicleDecals.SIZE), int(VehicleDecals.SIZE), Image.INTERPOLATE_LANCZOS)
	var error: Error = image.save_png(VehicleDecals.ATLAS_PATH)
	print("VEHICLE_DECALS ", error, " ", image.get_size())
	quit(0 if error == OK else 1)
