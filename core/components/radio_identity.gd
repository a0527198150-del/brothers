class_name RadioIdentity
extends Node
## Who this person is on the radio (CLAUDE.md §7.6): unit id, call sign and name as tr keys.

## Emitted when the call sign changes (e.g. promotion, new unit).
signal callsign_changed(callsign_key: String)

## Stable id used by RadioSystem (e.g. &"player", &"rafi", &"meir").
@export var unit_id: StringName = &""
## tr key of the call sign (e.g. "PLAYER_CALLSIGN" = Nesher 1).
@export var callsign_key: String = ""
## tr key of the name shown in subtitles.
@export var name_key: String = ""
## Role: &"officer", &"partner", &"dispatcher", &"suspect", &"civilian".
@export var role: StringName = &"officer"


## Sets a new call sign key and emits callsign_changed.
func set_callsign(key: String) -> void:
	if key == callsign_key:
		return
	callsign_key = key
	callsign_changed.emit(callsign_key)


## Call sign text for subtitles (translated).
func get_callsign_text() -> String:
	return tr(callsign_key) if not callsign_key.is_empty() else ""


## Name text for subtitles (translated).
func get_name_text() -> String:
	return tr(name_key) if not name_key.is_empty() else ""
