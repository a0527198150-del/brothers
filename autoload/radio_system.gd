extends Node
## RadioSystem (autoload, stub for stage 0): radio wheel, marks (T), message queue, yes / no requests
## (Y / N), units and their answers. Holds ids, text keys and positions, never world Nodes.
## Playback of recorded lines goes through AudioDirector.play_radio_wav() / play_voice_line().

@warning_ignore_start("unused_signal")
signal radio_message(speaker_id: StringName, text_key: String)
signal unit_status_changed(unit_id: StringName, status: StringName)
signal request_opened(request_id: int)
signal request_answered(request_id: int, accepted: bool)
signal mark_placed(mark_index: int, world_position: Vector3)
@warning_ignore_restore("unused_signal")

## How many marks (T) can exist at the same time.
const MARK_SLOTS: int = 3

## unit_id -> status id (for example &"free", &"busy").
var units: Dictionary = {}
## Waiting messages, each { "speaker_id": StringName, "text_key": String }.
var message_queue: Array[Dictionary] = []
## Mark positions in world space, at most MARK_SLOTS.
var marks: Array[Vector3] = []
