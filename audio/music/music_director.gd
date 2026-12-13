class_name MusicDirector
extends Node
## Adaptive instrumental music (CLAUDE.md §2: instrumental only). AudioDirector owns one as its child
## "MusicDirector" (process mode ALWAYS: the music keeps playing in the pause menu).
##
## States: off, menu (menu theme), station (inside the station), calm_day, calm_night, tension, chase.
## The four patrol pieces (calm day, calm night, tension, chase) are layers of ONE AudioStreamSynchronized:
## same tempo and length, always in sync; a state change only moves layer volumes, starting on the next beat
## (more intensity) or the next bar (less). Switching between patrol, station and menu waits for the next
## bar of the music that plays, then crossfades. A success sting (mission completed, arrest) plays on top
## while the rest ducks. Facts come from facts_provider (AudioDirector.collect_music_facts); every number
## is in AudioTuning. The pure functions (resolve_state, intensity_from, layer_targets_db, ...) are tested.

signal state_changed(state: StringName)
signal sting_played

const STATE_OFF: StringName = &"off"
const STATE_MENU: StringName = &"menu"
const STATE_STATION: StringName = &"station"
const STATE_CALM_DAY: StringName = &"calm_day"
const STATE_CALM_NIGHT: StringName = &"calm_night"
const STATE_TENSION: StringName = &"tension"
const STATE_CHASE: StringName = &"chase"
const GROUP_NONE: StringName = &"none"
const GROUP_PATROL: StringName = &"patrol"
const GROUP_STATION: StringName = &"station"
const GROUP_MENU: StringName = &"menu"
const INTENSITY_NONE: StringName = &"none"
const INTENSITY_TENSION: StringName = &"tension"
const INTENSITY_CHASE: StringName = &"chase"
const USEC_PER_SECOND: float = 1000000.0

## Callable() -> Dictionary of facts (see resolve_state). Empty = always STATE_OFF.
var facts_provider: Callable = Callable()
## Current state (the one the music is in or moving to).
var state: StringName = STATE_OFF
## Night flag used for the layer choice of tension and chase.
var night: bool = false

var _players: Dictionary = {}
var _gain: Dictionary = {GROUP_PATROL: 0.0, GROUP_STATION: 0.0, GROUP_MENU: 0.0}
var _gain_target: Dictionary = {GROUP_PATROL: 0.0, GROUP_STATION: 0.0, GROUP_MENU: 0.0}
var _silent_for: Dictionary = {GROUP_PATROL: 0.0, GROUP_STATION: 0.0, GROUP_MENU: 0.0}
var _started_usec: Dictionary = {GROUP_PATROL: 0, GROUP_STATION: 0, GROUP_MENU: 0}
var _patrol_stream: AudioStreamSynchronized = null
var _layer_db: Array[float] = []
var _layer_target: Array[float] = []
var _pending_state: StringName = &""
var _pending_left_s: float = 0.0
var _update_left_s: float = 0.0
var _last_usec: int = 0
var _sting_player: AudioStreamPlayer = null
var _sting_left_s: float = 0.0
var _sting_gap_left_s: float = 0.0
var _duck_db: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i: int in AudioTuning.PATROL_LAYER_COUNT:
		_layer_db.append(AudioTuning.SILENT_DB)
		_layer_target.append(AudioTuning.SILENT_DB)
	_last_usec = Time.get_ticks_usec()


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var real_delta: float = float(now - _last_usec) / USEC_PER_SECOND
	_last_usec = now
	step(real_delta)


## One update of [param seconds] real time (called by _process; tests call it directly).
func step(seconds: float) -> void:
	_update_left_s -= seconds
	if _update_left_s <= 0.0:
		_update_left_s = AudioTuning.UPDATE_INTERVAL_S
		_refresh_state()
	if _pending_state != &"":
		_pending_left_s -= seconds
		if _pending_left_s <= 0.0:
			_apply_state(_pending_state)
			_pending_state = &""
	_sting_left_s = maxf(_sting_left_s - seconds, 0.0)
	_sting_gap_left_s = maxf(_sting_gap_left_s - seconds, 0.0)
	var duck_target: float = AudioTuning.STING_DUCK_DB if _sting_left_s > 0.0 else 0.0
	_duck_db = move_toward(_duck_db, duck_target, AudioTuning.LAYER_FADE_UP_DB_PER_S * seconds)
	_move_gains(seconds)
	_move_layers(seconds)
	_apply_volumes()
	_stop_silent_players(seconds)


## Forces a state now (tests and the demo scene). Normal play goes through facts_provider.
func force_state(new_state: StringName) -> void:
	_pending_state = &""
	if new_state != state:
		state = new_state
		state_changed.emit(state)
	_apply_state(new_state)


## Plays the success sting on top (the other music ducks). Returns false while the last one is too recent
## or the music is off.
func play_sting() -> bool:
	if _sting_gap_left_s > 0.0 or state == STATE_OFF:
		return false
	var stream: AudioStream = _load_stream(AudioTuning.MUSIC_SUCCESS_STING_PATH)
	if stream == null:
		return false
	if _sting_player == null:
		_sting_player = _make_player("StingPlayer")
	_sting_player.stream = stream
	_sting_player.volume_db = AudioTuning.STING_TRIM_DB
	_sting_player.play()
	_sting_left_s = stream.get_length()
	_sting_gap_left_s = AudioTuning.STING_MIN_GAP_S
	sting_played.emit()
	return true


## Current volume (dB, before trims) of one patrol layer (AudioTuning.PATROL_LAYER_*).
func get_layer_db(layer: int) -> float:
	return _layer_db[layer] if layer < _layer_db.size() else AudioTuning.SILENT_DB


## Current crossfade gain (0..1) of a group (GROUP_PATROL, GROUP_STATION, GROUP_MENU).
func get_group_gain(group: StringName) -> float:
	return float(_gain.get(group, 0.0))


## True while the player of a group is playing.
func is_group_playing(group: StringName) -> bool:
	var player: AudioStreamPlayer = _players.get(group) as AudioStreamPlayer
	return player != null and player.playing


## The state the facts ask for. facts: {"mode": int, "in_menu": bool, "in_world": bool, "in_station": bool,
## "night": bool, "intensity": INTENSITY_*}.
static func resolve_state(facts: Dictionary) -> StringName:
	var mode: int = int(facts.get("mode", AudioTuning.MUSIC_MODE_ALL))
	if mode == AudioTuning.MUSIC_MODE_OFF:
		return STATE_OFF
	if not bool(facts.get("in_world", false)):
		return STATE_MENU if bool(facts.get("in_menu", false)) else STATE_OFF
	var intensity: StringName = facts.get("intensity", INTENSITY_NONE)
	if intensity == INTENSITY_CHASE:
		return STATE_CHASE
	if intensity == INTENSITY_TENSION:
		return STATE_TENSION
	if mode == AudioTuning.MUSIC_MODE_ACTION_ONLY:
		return STATE_OFF
	if bool(facts.get("in_station", false)):
		return STATE_STATION
	return STATE_CALM_NIGHT if bool(facts.get("night", false)) else STATE_CALM_DAY


## Intensity from the game: inputs {"radio_context": StringName, "step_type": StringName, "siren_on": bool,
## "speed_kmh": float, "hints": Array of INTENSITY_*}. Chase wins over tension.
static func intensity_from(inputs: Dictionary) -> StringName:
	var levels: Array[StringName] = []
	var context: StringName = inputs.get("radio_context", &"")
	if AudioTuning.CHASE_RADIO_CONTEXTS.has(context):
		levels.append(INTENSITY_CHASE)
	elif AudioTuning.TENSION_RADIO_CONTEXTS.has(context):
		levels.append(INTENSITY_TENSION)
	var step_type: StringName = inputs.get("step_type", &"")
	if AudioTuning.CHASE_STEP_TYPES.has(step_type):
		levels.append(INTENSITY_CHASE)
	elif AudioTuning.TENSION_STEP_TYPES.has(step_type):
		levels.append(INTENSITY_TENSION)
	if bool(inputs.get("siren_on", false)):
		var fast: bool = float(inputs.get("speed_kmh", 0.0)) >= AudioTuning.SIREN_CHASE_SPEED_KMH
		levels.append(INTENSITY_CHASE if fast else INTENSITY_TENSION)
	var hints: Array = inputs.get("hints", [])
	for hint: Variant in hints:
		levels.append(StringName(str(hint)))
	if levels.has(INTENSITY_CHASE):
		return INTENSITY_CHASE
	if levels.has(INTENSITY_TENSION):
		return INTENSITY_TENSION
	return INTENSITY_NONE


## Which player group a state uses.
static func group_of(music_state: StringName) -> StringName:
	match music_state:
		STATE_MENU:
			return GROUP_MENU
		STATE_STATION:
			return GROUP_STATION
		STATE_CALM_DAY, STATE_CALM_NIGHT, STATE_TENSION, STATE_CHASE:
			return GROUP_PATROL
	return GROUP_NONE


## Patrol layer volumes (dB, index AudioTuning.PATROL_LAYER_*) of a state; all silent for other states.
static func layer_targets_db(music_state: StringName, is_night: bool) -> Array[float]:
	match music_state:
		STATE_CALM_DAY:
			return AudioTuning.LAYERS_CALM_DAY.duplicate()
		STATE_CALM_NIGHT:
			return AudioTuning.LAYERS_CALM_NIGHT.duplicate()
		STATE_TENSION:
			return (AudioTuning.LAYERS_TENSION_NIGHT if is_night else AudioTuning.LAYERS_TENSION_DAY).duplicate()
		STATE_CHASE:
			return (AudioTuning.LAYERS_CHASE_NIGHT if is_night else AudioTuning.LAYERS_CHASE_DAY).duplicate()
	var silent: Array[float] = []
	for i: int in AudioTuning.PATROL_LAYER_COUNT:
		silent.append(AudioTuning.SILENT_DB)
	return silent


## Musical rank of a state (higher = more intense); a change upwards waits for the next beat only.
static func intensity_rank(music_state: StringName) -> int:
	match music_state:
		STATE_CHASE:
			return 3
		STATE_TENSION:
			return 2
		STATE_CALM_DAY, STATE_CALM_NIGHT, STATE_STATION, STATE_MENU:
			return 1
	return 0


## Seconds from [param position_s] to the next multiple of [param period_s] (0 when exactly on one).
static func time_to_next_boundary(position_s: float, period_s: float) -> float:
	if period_s <= 0.0:
		return 0.0
	var into: float = fposmod(position_s, period_s)
	if into < 0.001:
		return 0.0
	return period_s - into


func _refresh_state() -> void:
	var facts: Dictionary = facts_provider.call() if facts_provider.is_valid() else {}
	night = bool(facts.get("night", false))
	var wanted: StringName = resolve_state(facts)
	if wanted == state:
		if _pending_state == &"" and group_of(state) == GROUP_PATROL:
			_layer_target = layer_targets_db(state, night)
		return
	if wanted == _pending_state:
		return
	var old_state: StringName = state
	state = wanted
	state_changed.emit(state)
	_pending_state = wanted
	_pending_left_s = _wait_before_change(old_state, wanted)
	if _pending_left_s <= 0.0:
		_apply_state(wanted)
		_pending_state = &""


func _wait_before_change(old_state: StringName, new_state: StringName) -> float:
	var old_group: StringName = group_of(old_state)
	if old_group == GROUP_NONE or not is_group_playing(old_group):
		return 0.0
	var position: float = _group_position_s(old_group)
	if old_group == GROUP_PATROL and group_of(new_state) == GROUP_PATROL:
		var up: bool = intensity_rank(new_state) > intensity_rank(old_state)
		return time_to_next_boundary(position, AudioTuning.PATROL_BEAT_S if up else AudioTuning.PATROL_BAR_S)
	return time_to_next_boundary(position, _bar_of(old_group))


func _apply_state(new_state: StringName) -> void:
	var group: StringName = group_of(new_state)
	for key: StringName in [GROUP_PATROL, GROUP_STATION, GROUP_MENU]:
		_gain_target[key] = 1.0 if key == group else 0.0
	_layer_target = layer_targets_db(new_state, night)
	if group == GROUP_NONE:
		return
	var player: AudioStreamPlayer = _ensure_player(group)
	if player != null and not player.playing:
		if group == GROUP_PATROL:
			for i: int in _layer_db.size():
				_layer_db[i] = _layer_target[i]
			_push_layer_volumes()
		player.play()
		_started_usec[group] = Time.get_ticks_usec()
		_silent_for[group] = 0.0


func _move_gains(seconds: float) -> void:
	var rate: float = seconds / AudioTuning.CROSSFADE_S
	for key: StringName in _gain.keys():
		_gain[key] = move_toward(float(_gain[key]), float(_gain_target[key]), rate)


func _move_layers(seconds: float) -> void:
	if _patrol_stream == null:
		return
	var changed: bool = false
	for i: int in _layer_db.size():
		var target: float = _layer_target[i]
		var current: float = _layer_db[i]
		if is_equal_approx(current, target):
			continue
		var speed: float = AudioTuning.LAYER_FADE_UP_DB_PER_S if target > current else AudioTuning.LAYER_FADE_DOWN_DB_PER_S
		_layer_db[i] = move_toward(current, target, speed * seconds)
		changed = true
	if changed:
		_push_layer_volumes()


func _push_layer_volumes() -> void:
	if _patrol_stream == null:
		return
	for i: int in _layer_db.size():
		_patrol_stream.set_sync_stream_volume(i, _layer_db[i])


func _apply_volumes() -> void:
	for key: StringName in _players.keys():
		var player: AudioStreamPlayer = _players[key]
		var gain: float = float(_gain[key])
		player.volume_db = (linear_to_db(gain) if gain > 0.0 else AudioTuning.SILENT_DB) + _trim_of(key) + _duck_db


func _stop_silent_players(seconds: float) -> void:
	for key: StringName in _players.keys():
		var player: AudioStreamPlayer = _players[key]
		if not player.playing:
			continue
		if float(_gain[key]) <= 0.0 and float(_gain_target[key]) <= 0.0:
			_silent_for[key] = float(_silent_for[key]) + seconds
			if float(_silent_for[key]) >= AudioTuning.STOP_SILENT_AFTER_S:
				player.stop()
		else:
			_silent_for[key] = 0.0


func _ensure_player(group: StringName) -> AudioStreamPlayer:
	if _players.has(group):
		return _players[group]
	var stream: AudioStream = null
	match group:
		GROUP_PATROL:
			stream = _build_patrol_stream()
		GROUP_STATION:
			stream = _load_stream(AudioTuning.MUSIC_STATION_PATH)
		GROUP_MENU:
			stream = _load_stream(AudioTuning.MUSIC_MENU_PATH)
	if stream == null:
		return null
	var player: AudioStreamPlayer = _make_player("Music_%s" % group)
	player.stream = stream
	player.volume_db = AudioTuning.SILENT_DB
	_players[group] = player
	return player


func _build_patrol_stream() -> AudioStream:
	var paths: Array[String] = [AudioTuning.MUSIC_PATROL_DAY_PATH, AudioTuning.MUSIC_PATROL_NIGHT_PATH,
			AudioTuning.MUSIC_PATROL_TENSION_PATH, AudioTuning.MUSIC_PATROL_CHASE_PATH]
	var sync: AudioStreamSynchronized = AudioStreamSynchronized.new()
	sync.stream_count = AudioTuning.PATROL_LAYER_COUNT
	for i: int in paths.size():
		var layer: AudioStream = _load_stream(paths[i])
		if layer == null:
			return null
		sync.set_sync_stream(i, layer)
		sync.set_sync_stream_volume(i, AudioTuning.SILENT_DB)
	_patrol_stream = sync
	return sync


func _make_player(player_name: String) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.name = player_name
	player.bus = Constants.BUS_MUSIC
	add_child(player)
	return player


func _load_stream(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		push_warning("MusicDirector: missing %s" % path)
		return null
	return load(path) as AudioStream


func _group_position_s(group: StringName) -> float:
	return float(Time.get_ticks_usec() - int(_started_usec[group])) / USEC_PER_SECOND


func _bar_of(group: StringName) -> float:
	match group:
		GROUP_STATION:
			return AudioTuning.STATION_BAR_S
		GROUP_MENU:
			return AudioTuning.MENU_BAR_S
	return AudioTuning.PATROL_BAR_S


func _trim_of(group: StringName) -> float:
	match group:
		GROUP_STATION:
			return AudioTuning.STATION_TRIM_DB
		GROUP_MENU:
			return AudioTuning.MENU_TRIM_DB
	return AudioTuning.PATROL_TRIM_DB
