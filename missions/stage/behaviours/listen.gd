class_name ListenBehaviour
extends StageBehaviour
## A listening point (MissionScript.listen_point): stay within the radius (crouching doubles nothing, but guards hear
## you) and the talk is heard line by line; leaving stops it and it starts again from the line you missed. Event
## "heard" with its id at the end. Progress is drawn by StageHud.
## Example: listen_point(&"window", &"cafe_window", &"m16_talk", 3.5) with b.step(&"listen").listen(&"window").

const SECONDS_PER_LINE: float = 3.6

## 0-1.
var progress: float = 0.0

var _lines: Array = []
var _index: int = 0
var _line_left_s: float = 0.0


func begin() -> void:
	_lines = RadioSystem.dialogue_db.get_dialogue(entry.params.get("dialogue", &"") as StringName)


func end() -> void:
	stage.clear_meter(self)


func tick(delta: float) -> void:
	if stage.current_step_target() != entry.id or _lines.is_empty():
		return
	stage.set_meter(entry.id, self)
	var is_near: bool = distance_to(player_position()) <= float(entry.params.get("radius", 4.0)) and not stage.world.driving
	if not is_near:
		return
	_line_left_s -= delta
	progress = (float(_index) - clampf(_line_left_s / SECONDS_PER_LINE, 0.0, 1.0)) / float(_lines.size())
	if _line_left_s > 0.0:
		return
	if _index >= _lines.size():
		is_done = true
		progress = 1.0
		stage.report(&"heard", entry.id)
		return
	var line: Dictionary = _lines[_index] as Dictionary
	RadioSystem.say(line["speaker"] as StringName, str(line["text_key"]), RadioSystem.PRIORITY_NORMAL, {}, RadioSystem.CHANNEL_VOICE)
	_index += 1
	_line_left_s = SECONDS_PER_LINE
