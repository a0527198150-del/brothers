extends Node3D
## Automatic benchmark (CLAUDE.md §8.1, partG "built-in benchmark"): three runs (low, medium, high from
## Constants.BENCHMARK_RUN_LEVELS) of RUN_SECONDS each, a camera flying along the street's camera path
## (street.get_camera_path(), or the stand-in street). Night + rain come on part-way through each run and
## the security camera screen is on for the last CAMERA_LAST_SECONDS. fps cap and V-Sync are off while
## measuring. Then the results screen, the report in Constants.BENCHMARK_REPORT_PATH and copy-to-clipboard.
## Command line (after "--"): --bench-seconds=N (e.g. 5 for a quick test), --bench-autoquit (quit when done).

const SCREEN_NAME: StringName = &"benchmark"
## Length of one run. The lead can set it to 5.0 for a quick test (or pass --bench-seconds=5).
const RUN_SECONDS: float = Constants.BENCHMARK_RUN_SECONDS
const ARG_SECONDS_PREFIX: String = "--bench-seconds="
const ARG_AUTOQUIT: String = "--bench-autoquit"
## Share of each run after which night and rain are switched on.
const NIGHT_RAIN_START_FRACTION: float = 0.45
## The security camera screen is on for the last CAMERA_LAST_SECONDS of each run (at most this share).
const CAMERA_LAST_SECONDS: float = 10.0
const CAMERA_MAX_FRACTION: float = 1.0 / 6.0
## Warm-up before each run (not measured): Constants.BENCHMARK_WARMUP_SECONDS, at most this share of a run.
const WARMUP_MAX_FRACTION: float = 0.2
const LOOK_AHEAD_M: float = 12.0
const LOOK_DOWN_M: float = 3.0
const CAMERA_SCREEN_MARGIN_PX: float = 16.0
const HUD_MARGIN_PX: float = 20.0
const USEC_PER_SECOND: float = 1000000.0
const BYTES_PER_MB: float = 1048576.0
const FALLBACK_PATH_LENGTH_M: float = 200.0
const FALLBACK_PATH_HEIGHT_M: float = 8.0

enum Phase { WARMUP, RUN, DONE }

var run_seconds: float = RUN_SECONDS
var auto_quit: bool = false
var street: Node3D = null
var fly_camera: Camera3D = null
var camera_path: Curve3D = null
var camera_screen: SecurityCameraScreen = null
var results: Array[Dictionary] = []
var system_info: Dictionary = {}
var report_text: String = ""

var _phase: Phase = Phase.WARMUP
var _run_index: int = 0
var _phase_time: float = 0.0
var _last_usec: int = 0
var _frame_times: PackedFloat32Array = []
var _draw_calls_total: float = 0.0
var _draw_calls_max: float = 0.0
var _primitives_total: float = 0.0
var _primitives_max: float = 0.0
var _video_mem_max: float = 0.0
var _static_mem_max: float = 0.0
var _night_rain_on: bool = false
var _hud_label: Label = null
var _layer: CanvasLayer = null
var _results_screen: BenchmarkResultsScreen = null
var _saved_quality: int = Constants.QUALITY_DEFAULT
var _saved_vsync: DisplayServer.VSyncMode = DisplayServer.VSYNC_ENABLED


func _ready() -> void:
	UIManager.push_screen(SCREEN_NAME)
	_read_arguments()
	_saved_quality = GameState.quality_level
	_saved_vsync = DisplayServer.window_get_vsync_mode()
	_load_street()
	_build_camera()
	_build_ui()
	_start_run(0)


func _exit_tree() -> void:
	_restore_settings()
	if UIManager.get_top_screen() == SCREEN_NAME:
		UIManager.pop_screen()


func _process(delta: float) -> void:
	if _phase == Phase.DONE:
		return
	var now: int = Time.get_ticks_usec()
	var frame_time: float = float(now - _last_usec) / USEC_PER_SECOND
	_last_usec = now
	_phase_time += delta
	_move_camera()
	if _phase == Phase.WARMUP:
		if _phase_time >= _warmup_seconds():
			_phase = Phase.RUN
			_phase_time = 0.0
			_last_usec = Time.get_ticks_usec()
		_update_hud()
		return
	_sample(frame_time)
	if not _night_rain_on and _phase_time >= run_seconds * NIGHT_RAIN_START_FRACTION:
		_set_night_rain(true)
	var camera_seconds: float = minf(CAMERA_LAST_SECONDS, run_seconds * CAMERA_MAX_FRACTION)
	if not camera_screen.live and _phase_time >= run_seconds - camera_seconds:
		camera_screen.set_live(true)
	_update_hud()
	if _phase_time >= run_seconds:
		_finish_run()


func _unhandled_input(event: InputEvent) -> void:
	if _phase != Phase.DONE and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		_go_back()


func _read_arguments() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(ARG_SECONDS_PREFIX):
			var value: float = argument.trim_prefix(ARG_SECONDS_PREFIX).to_float()
			if value > 0.0:
				run_seconds = value
		elif argument == ARG_AUTOQUIT:
			auto_quit = true


func _load_street() -> void:
	if ResourceLoader.exists(Constants.STAGE0_STREET_SCENE_PATH):
		var packed: PackedScene = load(Constants.STAGE0_STREET_SCENE_PATH) as PackedScene
		if packed != null:
			street = packed.instantiate() as Node3D
	if street == null:
		street = Stage0FallbackStreet.new()
	street.name = "Street"
	add_child(street)
	if street.has_method(&"get_camera_path"):
		var path_value: Variant = street.call(&"get_camera_path")
		if path_value is Curve3D:
			camera_path = path_value
	if camera_path == null or camera_path.point_count < 2:
		camera_path = Curve3D.new()
		camera_path.add_point(Vector3(0.0, FALLBACK_PATH_HEIGHT_M, FALLBACK_PATH_LENGTH_M * 0.5))
		camera_path.add_point(Vector3(0.0, FALLBACK_PATH_HEIGHT_M, -FALLBACK_PATH_LENGTH_M * 0.5))


func _build_camera() -> void:
	fly_camera = Camera3D.new()
	fly_camera.name = "FlyCamera"
	fly_camera.cull_mask = Constants.PLAYER_CAMERA_CULL_MASK
	add_child(fly_camera)
	fly_camera.make_current()


func _build_ui() -> void:
	_layer = CanvasLayer.new()
	add_child(_layer)
	camera_screen = SecurityCameraScreen.new()
	_layer.add_child(camera_screen)
	camera_screen.place_top_left(CAMERA_SCREEN_MARGIN_PX)
	if street.has_method(&"get_security_camera_transform"):
		var camera_value: Variant = street.call(&"get_security_camera_transform")
		if camera_value is Transform3D:
			var camera_transform: Transform3D = camera_value
			camera_screen.set_camera_transform(camera_transform)
	var panel: PanelContainer = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	panel.offset_left = HUD_MARGIN_PX
	panel.offset_top = HUD_MARGIN_PX
	_layer.add_child(panel)
	_hud_label = Label.new()
	_hud_label.add_theme_font_size_override(&"font_size", Constants.UI_FONT_SIZE_LARGE)
	panel.add_child(_hud_label)


func _start_run(index: int) -> void:
	_run_index = index
	_phase = Phase.WARMUP
	_phase_time = 0.0
	_last_usec = Time.get_ticks_usec()
	_frame_times = PackedFloat32Array()
	_draw_calls_total = 0.0
	_draw_calls_max = 0.0
	_primitives_total = 0.0
	_primitives_max = 0.0
	_video_mem_max = 0.0
	_static_mem_max = 0.0
	var level: int = Constants.BENCHMARK_RUN_LEVELS[index]
	GameState.apply_quality_level(level)
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_call_street(&"set_shadows", true)
	_set_night_rain(false)
	camera_screen.set_live(false)


func _sample(frame_time: float) -> void:
	_frame_times.append(frame_time)
	var draw_calls: float = Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	var primitives: float = Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	_draw_calls_total += draw_calls
	_draw_calls_max = maxf(_draw_calls_max, draw_calls)
	_primitives_total += primitives
	_primitives_max = maxf(_primitives_max, primitives)
	_video_mem_max = maxf(_video_mem_max, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED))
	_static_mem_max = maxf(_static_mem_max, Performance.get_monitor(Performance.MEMORY_STATIC))


func _finish_run() -> void:
	var stats: Dictionary = BenchmarkReport.compute_run_stats(_frame_times)
	var frames: float = maxf(1.0, float(_frame_times.size()))
	var level: int = Constants.BENCHMARK_RUN_LEVELS[_run_index]
	stats["level"] = level
	stats["seconds"] = run_seconds
	stats["draw_calls_avg"] = _draw_calls_total / frames
	stats["draw_calls_max"] = _draw_calls_max
	stats["primitives_avg"] = _primitives_total / frames
	stats["primitives_max"] = _primitives_max
	stats["video_mem_max"] = _video_mem_max
	stats["video_mem_max_mb"] = _video_mem_max / BYTES_PER_MB
	stats["static_mem_max"] = _static_mem_max
	results.append(stats)
	print("Benchmark run %d (%s): %.1f fps avg, %.1f 1%% low, %d frames" % [_run_index + 1,
			Constants.QUALITY_IDS[level], BenchmarkReport.num(stats, "avg_fps"), BenchmarkReport.num(stats, "low_1_fps"),
			BenchmarkReport.whole(stats, "frames")])
	if _run_index + 1 < Constants.BENCHMARK_RUN_LEVELS.size():
		_start_run(_run_index + 1)
		return
	_finish_all()


func _finish_all() -> void:
	_phase = Phase.DONE
	camera_screen.set_live(false)
	_set_night_rain(false)
	_restore_settings()
	system_info = BenchmarkReport.collect_system_info()
	report_text = BenchmarkReport.build_report(results, system_info, BenchmarkReport.read_voice_section())
	var error: Error = BenchmarkReport.save_report(report_text)
	print("Benchmark report saved to %s: %s" % [ProjectSettings.globalize_path(Constants.BENCHMARK_REPORT_PATH),
			error_string(error)])
	# Settings > graphics > "automatic, by the check of the computer" means this level.
	if GameSettings.get_current().save_auto_level(BenchmarkReport.recommend_level(results)) == OK:
		GameSettings.get_current().apply_graphics(get_tree())
		_saved_quality = GameState.quality_level
	if auto_quit:
		get_tree().quit(0 if error == OK else 1)
		return
	_hud_label.get_parent().queue_free()
	street.visible = false
	_results_screen = BenchmarkResultsScreen.new()
	_layer.add_child(_results_screen)
	_results_screen.show_results(results, system_info)
	if error == OK:
		_results_screen.set_status(tr(&"REPORT_SAVED").format({"path": BenchmarkReport.ltr(ProjectSettings.globalize_path(Constants.BENCHMARK_REPORT_PATH))}))
	_results_screen.copy_requested.connect(_on_copy_requested)
	_results_screen.save_requested.connect(_on_save_requested)
	_results_screen.run_again_requested.connect(_on_run_again_requested)
	_results_screen.back_requested.connect(_go_back)


func _restore_settings() -> void:
	GameState.apply_quality_level(_saved_quality)
	DisplayServer.window_set_vsync_mode(_saved_vsync)
	TimeWeather.set_rain(false, true)
	TimeWeather.set_fog(false, true)


func _set_night_rain(enabled: bool) -> void:
	_night_rain_on = enabled
	TimeWeather.set_night(enabled)
	TimeWeather.set_rain(enabled, true)
	TimeWeather.set_wetness_immediate(1.0 if enabled else 0.0)
	_call_street(&"set_night", enabled)
	_call_street(&"set_rain", enabled)


func _call_street(method: StringName, enabled: bool) -> void:
	if street != null and street.has_method(method):
		street.call(method, enabled)


func _warmup_seconds() -> float:
	return minf(Constants.BENCHMARK_WARMUP_SECONDS, run_seconds * WARMUP_MAX_FRACTION)


func _move_camera() -> void:
	var length: float = camera_path.get_baked_length()
	var progress: float = 0.0
	if _phase == Phase.RUN:
		progress = clampf(_phase_time / run_seconds, 0.0, 1.0)
	var offset: float = progress * length
	var here: Vector3 = camera_path.sample_baked(offset)
	var ahead: Vector3 = camera_path.sample_baked(minf(offset + LOOK_AHEAD_M, length))
	if offset + LOOK_AHEAD_M > length:
		ahead = here + (here - camera_path.sample_baked(maxf(offset - LOOK_AHEAD_M, 0.0)))
	fly_camera.global_position = here
	var target: Vector3 = ahead + Vector3.DOWN * LOOK_DOWN_M
	if not target.is_equal_approx(here):
		fly_camera.look_at(target, Vector3.UP)


func _update_hud() -> void:
	var lines: PackedStringArray = [
		tr(&"BENCH_RUN_X_OF_Y").format({"index": _run_index + 1, "count": Constants.BENCHMARK_RUN_LEVELS.size()})
				+ " · " + BenchmarkReport.level_name(Constants.BENCHMARK_RUN_LEVELS[_run_index]),
	]
	if _phase == Phase.WARMUP:
		lines.append(tr(&"TOOLS_BENCH_WARMUP"))
	else:
		lines.append(tr(&"BENCH_SECONDS_LEFT").format({"seconds": ceili(maxf(run_seconds - _phase_time, 0.0))}))
	lines.append(tr(&"HUD_FPS").format({"fps": roundi(Engine.get_frames_per_second())}))
	lines.append(tr(&"BENCH_PRESS_TO_STOP").format({"key": GameState.get_action_prompt(&"pause")}))
	_hud_label.text = "\n".join(lines)


func _on_copy_requested() -> void:
	DisplayServer.clipboard_set(report_text)
	_results_screen.set_status(tr(&"REPORT_COPIED"))


func _on_save_requested() -> void:
	var error: Error = BenchmarkReport.save_report(report_text)
	if error == OK:
		_results_screen.set_status(tr(&"REPORT_SAVED").format({"path": BenchmarkReport.ltr(ProjectSettings.globalize_path(Constants.BENCHMARK_REPORT_PATH))}))
	else:
		_results_screen.set_status(tr(&"REPORT_SAVE_FAILED"))


func _on_run_again_requested() -> void:
	get_tree().reload_current_scene()


func _go_back() -> void:
	get_tree().change_scene_to_file(Constants.MAIN_MENU_SCENE_PATH)
