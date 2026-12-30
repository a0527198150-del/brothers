class_name StationSounds
extends RefCounted
## Small sounds of the station and its screens, made in code (no files): the stamp on the desk, the cash drawer, a
## page, the hum of a recording that runs back, the chime of experience, the fanfare of a promotion.

const RATE: int = 22050
const HUM: StringName = &"hum"
const CLICK: StringName = &"click"
const STAMP: StringName = &"stamp"
const CASH: StringName = &"cash"
const PAPER: StringName = &"paper"
const CHIME: StringName = &"chime"
const FANFARE: StringName = &"fanfare"
const ALERT: StringName = &"alert"
const BREATH: StringName = &"breath"
const NOTES_FANFARE: Array[float] = [392.0, 523.25, 659.25, 783.99]
const VOLUME_DB: float = -9.0

static var _cache: Dictionary[StringName, AudioStreamWAV] = {}


static func get_sound(id: StringName) -> AudioStreamWAV:
	if not _cache.has(id):
		_cache[id] = _make(id)
	return _cache[id]


## Plays [param id] once under [param host] on [param bus]; the player goes away by itself.
static func play(host: Node, id: StringName, bus: StringName = Constants.BUS_UI, volume_db: float = VOLUME_DB) -> void:
	if host == null or not host.is_inside_tree():
		return
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.stream = get_sound(id)
	player.bus = bus
	player.volume_db = volume_db
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	host.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


static func _make(id: StringName) -> AudioStreamWAV:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(id)
	var seconds: float = {HUM: 0.5, CLICK: 0.05, STAMP: 0.28, CASH: 0.55, PAPER: 0.3, CHIME: 0.7, FANFARE: 2.2, ALERT: 0.35, BREATH: 1.3}.get(id, 0.2)
	var count: int = int(seconds * float(RATE))
	var data: PackedByteArray = PackedByteArray()
	data.resize(count * 2)
	var low: float = 0.0
	for index: int in count:
		var t: float = float(index) / float(RATE)
		var noise: float = rng.randf_range(-1.0, 1.0)
		low = lerpf(low, noise, 0.12)
		var v: float = 0.0
		match id:
			HUM:
				# Whole periods in half a second, so the loop has no seam.
				v = 0.28 * sin(TAU * 110.0 * t) + 0.16 * sin(TAU * 220.0 * t) + 0.1 * sin(TAU * 438.0 * t) * (0.6 + 0.4 * sin(TAU * 12.0 * t))
			CLICK:
				v = noise * exp(-t * 180.0) * 0.8 + sin(TAU * 1900.0 * t) * exp(-t * 130.0) * 0.4
			STAMP:
				v = sin(TAU * (78.0 - 60.0 * t) * t) * exp(-t * 22.0) * 0.95 + low * exp(-t * 45.0) * 1.4
			CASH:
				var ring: float = maxf(t - 0.1, 0.0)
				v = noise * exp(-t * 60.0) * 0.4 + (sin(TAU * 2093.0 * ring) + 0.6 * sin(TAU * 3136.0 * ring) + 0.3 * sin(TAU * 5274.0 * ring)) * exp(-ring * 8.0) * 0.26 * (1.0 if t > 0.1 else 0.0)
			PAPER:
				v = (noise - low) * 0.34 * sin(PI * t / seconds) * (0.5 + 0.5 * absf(sin(TAU * 7.0 * t)))
			CHIME:
				var second: float = maxf(t - 0.12, 0.0)
				v = 0.3 * sin(TAU * 880.0 * t) * exp(-t * 7.0) + (0.32 * sin(TAU * 1318.5 * second) * exp(-second * 5.0) if t > 0.12 else 0.0)
			FANFARE:
				for note: int in NOTES_FANFARE.size():
					var from: float = float(note) * 0.17
					if t < from:
						continue
					var local: float = t - from
					var gain: float = minf(local * 40.0, 1.0) * exp(-local * (1.1 if note == NOTES_FANFARE.size() - 1 else 3.2)) * 0.17
					for overtone: int in range(1, 6):
						v += gain / float(overtone) * sin(TAU * NOTES_FANFARE[note] * float(overtone) * local)
			ALERT:
				v = 0.4 * sin(TAU * (1250.0 if fmod(t, 0.16) < 0.08 else 940.0) * t) * minf((seconds - t) * 30.0, 1.0)
			BREATH:
				# In through the nose (higher, shorter), out through the mouth.
				var part: float = t / 0.5 if t < 0.5 else (t - 0.58) / 0.68
				if part > 0.0 and part < 1.0:
					v = (((noise - low) * 0.12 + low * 0.35) if t < 0.5 else (low * 0.95 + noise * 0.05)) * sin(PI * pow(part, 0.7)) * 0.8
		data.encode_s16(index * 2, int(clampf(v, -1.0, 1.0) * 32000.0))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = data
	if id == HUM:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = count
	return wav
