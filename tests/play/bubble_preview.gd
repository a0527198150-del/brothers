extends Node
## Pictures of camera bubbles by day and night through ReplayStage, for looking at them.
## xvfb-run godot --path . res://tests/play/bubble_preview.tscn -- --out=/tmp/bubble.png --ids=a,b,c,d

const SMALL: Vector2i = Vector2i(640, 360)


func _ready() -> void:
	var out: String = "user://bubble.png"
	var ids: PackedStringArray = PackedStringArray(["south_station_entrance", "south_street_9", "south_grocery_corner", "ind_mack_diner"])
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			out = argument.trim_prefix("--out=")
		elif argument.begins_with("--ids="):
			ids = argument.trim_prefix("--ids=").split(",")
	var sheet: Image = Image.create(SMALL.x * 2, SMALL.y * 2, false, Image.FORMAT_RGB8)
	for index: int in mini(ids.size(), 4):
		var stage: ReplayStage = ReplayStage.new()
		stage.size = SMALL
		add_child(stage)
		var start: int = Time.get_ticks_msec()
		stage.set_camera(StringName(ids[index]))
		var built: int = Time.get_ticks_msec() - start
		for step: int in 5:
			stage.show_moment(24.0 + (13.3 if index % 2 == 0 else 22.4) + float(step) * 0.0016)
			stage.render()
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		print(ids[index], " built in ", built, " ms, things ", stage.entities.size(), ", draw calls ", _info(stage, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), ", triangles ", _info(stage, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME))
		var picture: Image = stage.get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(picture, Rect2i(Vector2i.ZERO, SMALL), Vector2i(SMALL.x * (index % 2), SMALL.y * floori(float(index) / 2.0)))
		stage.queue_free()
	sheet.save_png(out)
	get_tree().quit()


static func _info(stage: ReplayStage, what: RenderingServer.ViewportRenderInfo) -> int:
	return RenderingServer.viewport_get_render_info(stage.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, what)
