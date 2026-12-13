class_name BenchmarkReport
extends RefCounted
## Benchmark numbers and the text report (CLAUDE.md §8.1, partG "built-in benchmark"): per-run statistics
## from frame times, the recommended quality level, the machine description, and the report text
## (Hebrew labels + numbers) that "copy report" puts on the clipboard and that is saved to
## Constants.BENCHMARK_REPORT_PATH. Static functions only, so the unit tests can call them directly.

## Voice-test section written by the voice test screen and appended to the benchmark report.
const VOICE_REPORT_PATH: String = Constants.VOICE_DIR + "/voice_report.txt"
## 1% low must reach this share of the target fps for a level to be recommended. [proposal]
const LOW_1_TARGET_RATIO: float = 0.66
const MS_PER_SECOND: float = 1000.0
const BYTES_PER_MB: float = 1048576.0
const BYTES_PER_GB: float = 1073741824.0
const SEPARATOR: String = "------------------------------"


## Statistics of one run from its frame times in seconds: frames, avg_fps, low_1_fps (average fps of
## the slowest Constants.BENCHMARK_LOW_PERCENTILE of frames), max_frame_ms, avg_frame_ms.
static func compute_run_stats(frame_times_s: PackedFloat32Array) -> Dictionary:
	var stats: Dictionary = {"frames": 0, "avg_fps": 0.0, "low_1_fps": 0.0, "max_frame_ms": 0.0, "avg_frame_ms": 0.0}
	var count: int = frame_times_s.size()
	if count == 0:
		return stats
	var total: float = 0.0
	var worst: float = 0.0
	for frame_time: float in frame_times_s:
		total += frame_time
		worst = maxf(worst, frame_time)
	var sorted_times: PackedFloat32Array = frame_times_s.duplicate()
	sorted_times.sort()
	var low_count: int = maxi(1, ceili(float(count) * Constants.BENCHMARK_LOW_PERCENTILE))
	var low_total: float = 0.0
	for i: int in low_count:
		low_total += sorted_times[count - 1 - i]
	stats["frames"] = count
	stats["avg_frame_ms"] = total / float(count) * MS_PER_SECOND
	stats["avg_fps"] = float(count) / total if total > 0.0 else 0.0
	var low_mean: float = low_total / float(low_count)
	stats["low_1_fps"] = 1.0 / low_mean if low_mean > 0.0 else 0.0
	stats["max_frame_ms"] = worst * MS_PER_SECOND
	return stats


## Number from a Dictionary of results / system info (Variant-safe, for static typing).
static func num(source: Dictionary, key: String, fallback: float = 0.0) -> float:
	var value: float = type_convert(source.get(key, fallback), TYPE_FLOAT)
	return value


## Whole number from a Dictionary (Variant-safe).
static func whole(source: Dictionary, key: String, fallback: int = 0) -> int:
	var value: int = type_convert(source.get(key, fallback), TYPE_INT)
	return value


## Boolean from a Dictionary (Variant-safe).
static func flag(source: Dictionary, key: String) -> bool:
	var value: bool = type_convert(source.get(key, false), TYPE_BOOL)
	return value


## Highest quality level whose run reached Constants.AUTO_QUALITY_TARGET_FPS on average and
## LOW_1_TARGET_RATIO of it in the 1% low. Constants.QUALITY_LOW when none did (weak machine).
static func recommend_level(results: Array[Dictionary]) -> int:
	var best: int = Constants.QUALITY_LOW
	for result: Dictionary in results:
		var avg_ok: bool = num(result, "avg_fps", 0.0) >= Constants.AUTO_QUALITY_TARGET_FPS
		var low_ok: bool = num(result, "low_1_fps", 0.0) >= Constants.AUTO_QUALITY_TARGET_FPS * LOW_1_TARGET_RATIO
		var level: int = whole(result, "level", Constants.QUALITY_LOW)
		if avg_ok and low_ok and level > best:
			best = level
	return best


## True when even the low level stayed under the target (the report then suggests the 60 % scale).
static func is_weak_machine(results: Array[Dictionary]) -> bool:
	for result: Dictionary in results:
		if whole(result, "level", -1) == Constants.QUALITY_LOW:
			return num(result, "avg_fps", 0.0) < Constants.AUTO_QUALITY_TARGET_FPS
	return false


## GPU, CPU, memory, OS and screen of this machine.
static func collect_system_info() -> Dictionary:
	var memory: Dictionary = OS.get_memory_info()
	var screen: Vector2i = DisplayServer.screen_get_size()
	var window: Vector2i = DisplayServer.window_get_size()
	return {
		"gpu": RenderingServer.get_video_adapter_name(),
		"gpu_vendor": RenderingServer.get_video_adapter_vendor(),
		"gpu_api": RenderingServer.get_video_adapter_api_version(),
		"renderer": RenderingServer.get_current_rendering_method(),
		"cpu": OS.get_processor_name(),
		"cpu_count": OS.get_processor_count(),
		"ram_total_bytes": whole(memory, "physical", -1),
		"ram_available_bytes": whole(memory, "available", -1),
		"os": OS.get_name(),
		"os_version": OS.get_version(),
		"screen": "%d×%d" % [screen.x, screen.y],
		"window": "%d×%d" % [window.x, window.y],
		"engine": str(Engine.get_version_info().get("string", "")),
		"date": Time.get_datetime_string_from_system(false, true),
	}


## The whole report as text: header, machine, one block per run, recommendation and the voice section.
static func build_report(results: Array[Dictionary], system: Dictionary, voice_section: String) -> String:
	var lines: PackedStringArray = []
	lines.append(_t("GAME_TITLE") + " – " + _t("REPORT_TITLE"))
	lines.append(_t("GAME_VERSION_LABEL").format({"version": Constants.GAME_VERSION}) + " · " + str(system.get("date", "")))
	lines.append(SEPARATOR)
	lines.append(_t("TOOLS_REPORT_SECTION_SYSTEM"))
	lines.append(report_line("BENCH_GPU", gpu_text(system)))
	lines.append(report_line("BENCH_RENDERER", "%s · %s" % [system.get("renderer", ""), system.get("gpu_api", "")]))
	lines.append(report_line("BENCH_CPU", _t("TOOLS_REPORT_CPU_VALUE").format(
			{"name": system.get("cpu", ""), "count": system.get("cpu_count", 0)})))
	lines.append(report_line("BENCH_SYSTEM_RAM", _t("TOOLS_REPORT_RAM_VALUE").format({
		"total": gb_text(whole(system, "ram_total_bytes", -1)),
		"available": gb_text(whole(system, "ram_available_bytes", -1)),
	})))
	lines.append(report_line("BENCH_OS", "%s %s" % [system.get("os", ""), system.get("os_version", "")]))
	lines.append(report_line("BENCH_RESOLUTION", _t("TOOLS_REPORT_SCREEN_VALUE").format(
			{"screen": system.get("screen", ""), "window": system.get("window", "")})))
	lines.append(report_line("TOOLS_REPORT_ENGINE", str(system.get("engine", ""))))
	lines.append(SEPARATOR)
	lines.append(_t("TOOLS_REPORT_SECTION_RESULTS"))
	for result: Dictionary in results:
		lines.append(report_line("BENCH_LEVEL", level_name(whole(result, "level", 0))
				+ " · " + _t("TOOLS_REPORT_SECONDS").format({"seconds": "%.0f" % num(result, "seconds", 0.0)})))
		lines.append("  " + report_line("BENCH_AVG_FPS", "%.1f" % num(result, "avg_fps", 0.0)))
		lines.append("  " + report_line("BENCH_LOW_1", "%.1f" % num(result, "low_1_fps", 0.0)))
		lines.append("  " + report_line("BENCH_FRAME_TIME_MAX", "%.1f" % num(result, "max_frame_ms", 0.0)))
		lines.append("  " + report_line("BENCH_DRAW_CALLS", _t("TOOLS_REPORT_AVG_MAX").format(
				{"avg": whole(result, "draw_calls_avg", 0), "max": whole(result, "draw_calls_max", 0)})))
		lines.append("  " + report_line("TOOLS_BENCH_PRIMITIVES", _t("TOOLS_REPORT_AVG_MAX").format(
				{"avg": whole(result, "primitives_avg", 0), "max": whole(result, "primitives_max", 0)})))
		lines.append("  " + report_line("BENCH_VRAM", "%.0f" % (num(result, "video_mem_max", 0) / BYTES_PER_MB)))
		lines.append("  " + report_line("BENCH_RAM", "%.0f" % (num(result, "static_mem_max", 0) / BYTES_PER_MB)))
		lines.append("  " + report_line("TOOLS_REPORT_FRAMES", str(whole(result, "frames", 0))))
	lines.append(SEPARATOR)
	lines.append(_t("BENCH_RECOMMENDED").format({"level": level_name(recommend_level(results))}))
	if is_weak_machine(results):
		lines.append(_t("TOOLS_BENCH_WEAK_MACHINE"))
	lines.append(SEPARATOR)
	lines.append(_t("TOOLS_REPORT_SECTION_VOICE"))
	lines.append(voice_section if not voice_section.strip_edges().is_empty() else _t("TOOLS_REPORT_VOICE_NOT_RUN"))
	return "\n".join(lines) + "\n"


## Wraps Latin text (a path, a GPU or CPU name) in a left-to-right isolate (U+2066 ... U+2069), so a label
## in the right-to-left UI keeps its characters in order. For on-screen labels, not for the report file.
static func ltr(text: String) -> String:
	return "\u2066" + text + "\u2069"


## GPU name with its vendor, or "unknown" (the headless dummy renderer reports no adapter).
static func gpu_text(system: Dictionary) -> String:
	var gpu: String = str(system.get("gpu", "")).strip_edges()
	var vendor: String = str(system.get("gpu_vendor", "")).strip_edges()
	if gpu.is_empty():
		return _t("COMMON_UNKNOWN")
	return gpu if vendor.is_empty() else "%s (%s)" % [gpu, vendor]


## Saves [param text] as UTF-8. Returns OK or the error.
static func save_report(text: String, path: String = Constants.BENCHMARK_REPORT_PATH) -> Error:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(text)
	file.close()
	return OK


## The voice test's report section, "" if the voice test has not been run on this machine.
static func read_voice_section() -> String:
	if not FileAccess.file_exists(VOICE_REPORT_PATH):
		return ""
	return FileAccess.get_file_as_string(VOICE_REPORT_PATH)


## Translated name of a quality level (from Constants.QUALITY_NAME_KEYS).
static func level_name(level: int) -> String:
	if not Constants.is_valid_quality_level(level):
		return _t("COMMON_UNKNOWN")
	return _t(Constants.QUALITY_NAME_KEYS[level])


static func _t(key: String) -> String:
	return String(TranslationServer.translate(StringName(key)))


## "label: value" with a translated label.
static func report_line(label_key: String, value: String) -> String:
	return _t("TOOLS_REPORT_LINE").format({"label": _t(label_key), "value": value})


## Bytes as gigabytes with one decimal, or "unknown".
static func gb_text(bytes: int) -> String:
	if bytes < 0:
		return _t("COMMON_UNKNOWN")
	return "%.1f" % (float(bytes) / BYTES_PER_GB)
