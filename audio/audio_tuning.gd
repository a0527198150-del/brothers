class_name AudioTuning
extends RefCounted
## Every number of the music and ambience directors (CLAUDE.md §6: no magic numbers). Files of the
## original synthesized sounds (made by audio/synth/synth_audio.py, see docs/handoff/audio.md).

# --- music files ------------------------------------------------------------------------------------------
const MUSIC_PATROL_DAY_PATH: String = "res://audio/music/patrol_day.wav"
const MUSIC_PATROL_NIGHT_PATH: String = "res://audio/music/patrol_night.wav"
const MUSIC_PATROL_TENSION_PATH: String = "res://audio/music/patrol_tension.wav"
const MUSIC_PATROL_CHASE_PATH: String = "res://audio/music/patrol_chase.wav"
const MUSIC_STATION_PATH: String = "res://audio/music/station.wav"
const MUSIC_MENU_PATH: String = "res://audio/music/menu_theme.wav"
const MUSIC_SUCCESS_STING_PATH: String = "res://audio/music/success_sting.wav"
const RADIO_BEEP_PATH: String = "res://audio/radio/radio_beep.wav"

## The four patrol layers play in sync (same length, same tempo); their order in the synchronized stream.
const PATROL_LAYER_DAY: int = 0
const PATROL_LAYER_NIGHT: int = 1
const PATROL_LAYER_TENSION: int = 2
const PATROL_LAYER_CHASE: int = 3
const PATROL_LAYER_COUNT: int = 4
## Tempo of the patrol family (120 BPM, 4/4): layer changes start on the next beat.
const PATROL_BEAT_S: float = 0.5
const PATROL_BAR_S: float = 2.0
## Station 90 BPM, menu 100 BPM (4/4): a switch to or from them waits for the next bar of the old music.
const STATION_BAR_S: float = 2.6666667
const MENU_BAR_S: float = 2.4

## Silence (layer off).
const SILENT_DB: float = -60.0
## Layer volumes per state, dB (index = PATROL_LAYER_*).
const LAYERS_CALM_DAY: Array[float] = [0.0, -60.0, -60.0, -60.0]
const LAYERS_CALM_NIGHT: Array[float] = [-60.0, 0.0, -60.0, -60.0]
const LAYERS_TENSION_DAY: Array[float] = [-7.0, -60.0, 0.0, -60.0]
const LAYERS_TENSION_NIGHT: Array[float] = [-60.0, -7.0, 0.0, -60.0]
const LAYERS_CHASE_DAY: Array[float] = [-12.0, -60.0, -4.0, 0.0]
const LAYERS_CHASE_NIGHT: Array[float] = [-60.0, -12.0, -4.0, 0.0]
## Layer fades: up (more intensity) is quick, down is slow (dB per second).
const LAYER_FADE_UP_DB_PER_S: float = 45.0
const LAYER_FADE_DOWN_DB_PER_S: float = 14.0
## Crossfade between the patrol family, the station and the menu (seconds).
const CROSSFADE_S: float = 1.8
## Overall music trims (dB) so every piece sits at the same loudness under the Music bus.
const PATROL_TRIM_DB: float = -3.0
const STATION_TRIM_DB: float = -3.0
const MENU_TRIM_DB: float = -2.0
const STING_TRIM_DB: float = -1.0
## While the success sting plays, the other music drops by this much.
const STING_DUCK_DB: float = -12.0
## Seconds before another sting may play (an arrest right after a mission end plays one sting).
const STING_MIN_GAP_S: float = 8.0
## A music player that stayed silent this long is stopped (saves CPU on the weak computer).
const STOP_SILENT_AFTER_S: float = 2.0
## The night layer replaces the day layer when TimeWeather.night_factor is above this.
const NIGHT_FACTOR_THRESHOLD: float = 0.5
## A police car with its siren on: chase above this speed, tension below.
const SIREN_CHASE_SPEED_KMH: float = 55.0
## How long a "hint" from another system (set_music_hint) lasts if it is never cleared (seconds).
const HINT_TIMEOUT_S: float = 90.0
## Mission step types that mean chase / tension (MissionStep.step_type).
const CHASE_STEP_TYPES: Array[StringName] = [&"chase_foot", &"chase_vehicle"]
const TENSION_STEP_TYPES: Array[StringName] = [&"stealth", &"observe", &"arrest"]
## RadioSystem.context values.
const CHASE_RADIO_CONTEXTS: Array[StringName] = [&"chase"]
const TENSION_RADIO_CONTEXTS: Array[StringName] = [&"stealth", &"combat"]
## Scenes counted as menus when no game world is bound (the menu theme plays there).
const MENU_SCENE_PREFIX: String = "res://ui/menus/"

# --- music modes (settings "audio/music_mode") --------------------------------------------------------------
const MUSIC_MODE_ALL: int = 0
## Only tension, chase and the menu theme; calm patrol and the station stay quiet.
const MUSIC_MODE_ACTION_ONLY: int = 1
const MUSIC_MODE_OFF: int = 2

# --- ambience ---------------------------------------------------------------------------------------------
const AMB_STREET_DAY_PATH: String = "res://audio/ambience/city_day_loop.wav"
const AMB_STREET_NIGHT_PATH: String = "res://audio/ambience/city_night_loop.wav"
const AMB_TRAFFIC_PATH: String = "res://audio/ambience/traffic_far_loop.wav"
const AMB_RAIN_PATH: String = "res://audio/ambience/rain_loop.wav"
const AMB_WIND_PATH: String = "res://audio/ambience/wind_loop.wav"
const AMB_STATION_PATH: String = "res://audio/ambience/station_room_loop.wav"
const AMB_LAYER_PATHS: Dictionary = {
	&"street_day": AMB_STREET_DAY_PATH,
	&"street_night": AMB_STREET_NIGHT_PATH,
	&"traffic": AMB_TRAFFIC_PATH,
	&"rain": AMB_RAIN_PATH,
	&"wind": AMB_WIND_PATH,
	&"station": AMB_STATION_PATH,
}
## Gain of each layer at full level (dB), to balance the loops against each other.
const AMB_LAYER_GAIN_DB: Dictionary = {
	&"street_day": -4.0,
	&"street_night": -3.0,
	&"traffic": -8.0,
	&"rain": -2.0,
	&"wind": -6.0,
	&"station": -5.0,
}
## Inside the station the street is heard through the walls (level factor, plus the low-pass below).
const AMB_INDOOR_OUTDOOR_FACTOR: float = 0.25
## Inside a car the street is a little quieter (the engine covers it).
const AMB_VEHICLE_FACTOR: float = 0.6
## Rain covers part of the street life.
const AMB_RAIN_MASKS_STREET: float = 0.4
## Traffic is quieter at night (fraction kept at full night).
const AMB_TRAFFIC_NIGHT_LEVEL: float = 0.45
## Rain heard from inside the station (factor).
const AMB_RAIN_INDOOR_FACTOR: float = 0.45
## Wind from rain (storm) and fog when TimeWeather.wind_strength is 0 (stage 0 has no wind value).
const AMB_WIND_FROM_RAIN: float = 0.5
const AMB_WIND_FROM_FOG: float = 0.25
## Level changes (linear units per second) – about two seconds from silence to full.
const AMB_FADE_PER_S: float = 0.5
## Low-pass on the Ambience bus while inside the station (Hz).
const AMB_INDOOR_LOWPASS_HZ: float = 900.0
## How often the directors read the world (seconds).
const UPDATE_INTERVAL_S: float = 0.25
## Station check radius around the footprint (meters): the doorway counts as inside.
const STATION_MARGIN_M: float = 0.5
## How often the world link looks for station buildings that streamed in (seconds).
const STATION_SCAN_INTERVAL_S: float = 3.0
