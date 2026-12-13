extends TestCase
## MonitorWall: page layout (6 district points + 3 pin places), one live screen, never two camera renders
## in one frame, stills in turns, enlarged view limits, plate rectangle needs a paused picture.

const WALL_SCENE: PackedScene = preload("res://ui/monitors/monitor_wall.tscn")
const FREE_SOUTH: Array[StringName] = [&"south_station_entrance", &"south_grocery_corner", &"south_basketball_court", &"south_street_9"]

var wall: MonitorWall = null


func before_each() -> void:
	CameraSystem.reset_state()
	CameraSystem.grant_cameras(FREE_SOUTH)
	wall = WALL_SCENE.instantiate() as MonitorWall
	wall.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(wall)
	SecurityCameraScreen.last_render_request_frame = -1


func after_each() -> void:
	wall.close()
	wall.free()
	CameraSystem.reset_state()
	SecurityCameraScreen.last_render_request_frame = -1


func test_page_shows_six_district_points_and_three_pin_places() -> void:
	CameraSystem.break_camera(FREE_SOUTH[3])
	wall.open()
	assert_eq(wall.pages, [0] as Array[int], "only the South Quarter page in chapter 0")
	assert_eq(wall.tiles.size(), Constants.CAMERA_WALL_SCREENS)
	var working: int = 0
	var broken: int = 0
	var empty: int = 0
	var pin_places: int = 0
	for tile: MonitorTile in wall.tiles:
		match tile.kind:
			MonitorTile.Kind.WORKING:
				working += 1
			MonitorTile.Kind.BROKEN:
				broken += 1
			MonitorTile.Kind.EMPTY_POINT:
				empty += 1
			MonitorTile.Kind.PIN_SLOT:
				pin_places += 1
	assert_eq([working, broken, empty, pin_places], [3, 1, 2, 3], "3 working, 1 broken, 2 free points, 3 pin places")
	assert_eq(CameraSystem.live_camera, FREE_SOUTH[0], "the first working screen is live")


func test_never_two_camera_renders_in_one_frame() -> void:
	wall.snapshot_interval_s = 0.0
	wall.open()
	wall._schedule_renders(1.0)
	wall._schedule_renders(1.0)
	wall._schedule_renders(1.0)
	assert_eq(wall.live_renders + wall.still_renders, 1, "one render in this frame, whatever is due")
	await get_tree().process_frame
	wall._schedule_renders(1.0)
	await get_tree().process_frame
	wall._schedule_renders(1.0)
	assert_eq(wall.live_renders + wall.still_renders, 3, "one more per frame")
	assert_true(wall.still_renders >= 1, "stills get frames even when the live screen is due every frame")
	assert_true(wall.live_renders >= 1)


func test_stills_take_turns_and_skip_the_live_screen() -> void:
	wall.open()
	var seen: Array[int] = []
	for i: int in 6:
		var tile: MonitorTile = wall._next_still_tile()
		assert_not_null(tile)
		seen.append(tile.slot_index)
	assert_false(seen.has(wall.selected_slot), "the live screen gets no still")
	assert_eq(seen.slice(0, 3), [1, 2, 3] as Array[int], "working screens in turn")
	assert_eq(seen[3], 1, "then around again")


func test_enlarged_view_limits_and_plate_needs_pause() -> void:
	wall.open()
	wall.enlarge()
	assert_true(wall.enlarged)
	wall.rotate_view(500.0, -500.0)
	assert_eq(wall.yaw_deg, Constants.CAMERA_MAX_YAW_DEG, "yaw stops at 90 degrees")
	assert_eq(wall.pitch_deg, -CameraSystem.settings.max_pitch_deg, "pitch stops at 20 degrees")
	wall.set_zoom(9.0)
	assert_eq(wall.zoom, Constants.CAMERA_MAX_ZOOM, "zoom stops at x4")
	assert_near(wall.get_live_fov(), rad_to_deg(2.0 * atan(tan(deg_to_rad(62.0) * 0.5) / 4.0)), 0.01, "zoom narrows the field of view")
	assert_true(wall.read_plate(Rect2(0.0, 0.0, 10.0, 10.0)).is_empty(), "no reading on a live picture")
	wall.return_to_grid()
	assert_false(wall.enlarged)
	assert_eq(wall.zoom, 1.0, "back to x1 on the grid")


func test_selecting_an_empty_point_keeps_nothing_live() -> void:
	wall.open()
	wall.select_slot(4)
	assert_eq(CameraSystem.live_camera, &"", "a free point has no live picture")
	wall.enlarge()
	assert_false(wall.enlarged, "a free point cannot be enlarged")
