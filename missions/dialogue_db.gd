class_name DialogueDB
extends RefCounted
## Reads the two plain CSV tables of the radio and the missions (partG):
## res://data/dialogues.csv (dialogue_id, line_no, speaker, text_key) and
## res://data/voice/voice_lines.csv (line_id, text_key, speak_text, speaker).
## Both files are imported with the "keep" importer, so they are read with FileAccess, not as translations.

const DIALOGUES_PATH: String = "res://data/dialogues.csv"
const VOICE_LINES_PATH: String = "res://data/voice/voice_lines.csv"

## dialogue_id -> Array of { "line_no": int, "speaker": StringName, "text_key": String }, sorted by line_no.
var dialogues: Dictionary = {}
## text_key -> line_id (the voice line that speaks this subtitle).
var voice_line_by_key: Dictionary = {}
## line_id -> { "text_key": String, "speak_text": String, "speaker": StringName }.
var voice_lines: Dictionary = {}


## Loads both tables. Returns false if a file is missing.
func load_all() -> bool:
	var ok_dialogues: bool = load_dialogues(DIALOGUES_PATH)
	var ok_voice: bool = load_voice_lines(VOICE_LINES_PATH)
	return ok_dialogues and ok_voice


## Loads a dialogue table (header dialogue_id,line_no,speaker,text_key).
func load_dialogues(path: String) -> bool:
	dialogues.clear()
	var rows: Array[PackedStringArray] = read_csv(path)
	if rows.is_empty():
		return false
	for row: PackedStringArray in rows:
		if row.size() < 4:
			continue
		var dialogue_id: StringName = StringName(row[0].strip_edges())
		var entry: Dictionary = {
			"line_no": row[1].strip_edges().to_int(),
			"speaker": StringName(row[2].strip_edges()),
			"text_key": row[3].strip_edges(),
		}
		if not dialogues.has(dialogue_id):
			dialogues[dialogue_id] = []
		(dialogues[dialogue_id] as Array).append(entry)
	for key: Variant in dialogues.keys():
		(dialogues[key] as Array).sort_custom(_sort_by_line_no)
	return true


## Loads the voice line table (header line_id,text_key,speak_text,speaker).
func load_voice_lines(path: String) -> bool:
	voice_lines.clear()
	voice_line_by_key.clear()
	var rows: Array[PackedStringArray] = read_csv(path)
	if rows.is_empty():
		return false
	for row: PackedStringArray in rows:
		if row.size() < 4:
			continue
		var line_id: StringName = StringName(row[0].strip_edges())
		var text_key: String = row[1].strip_edges()
		voice_lines[line_id] = {"text_key": text_key, "speak_text": row[2], "speaker": StringName(row[3].strip_edges())}
		voice_line_by_key[text_key] = line_id
	return true


## Lines of one dialogue, in order. Empty if unknown.
func get_dialogue(dialogue_id: StringName) -> Array:
	if dialogues.has(dialogue_id):
		return dialogues[dialogue_id] as Array
	return []


## True if the dialogue exists.
func has_dialogue(dialogue_id: StringName) -> bool:
	return dialogues.has(dialogue_id)


## Voice line id for a subtitle key, or &"" if the line has no voice entry.
func get_voice_line_id(text_key: String) -> StringName:
	if voice_line_by_key.has(text_key):
		return voice_line_by_key[text_key] as StringName
	return &""


## Reads a UTF-8 CSV file and returns its rows without the header. Empty lines are skipped.
static func read_csv(path: String) -> Array[PackedStringArray]:
	var rows: Array[PackedStringArray] = []
	if not FileAccess.file_exists(path):
		push_warning("DialogueDB: file not found: %s" % path)
		return rows
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("DialogueDB: cannot open %s" % path)
		return rows
	var is_header: bool = true
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() == 0 or (row.size() == 1 and row[0].strip_edges().is_empty()):
			continue
		if is_header:
			is_header = false
			continue
		rows.append(row)
	return rows


static func _sort_by_line_no(a: Dictionary, b: Dictionary) -> bool:
	return int(a["line_no"]) < int(b["line_no"])
