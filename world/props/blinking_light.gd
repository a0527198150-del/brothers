class_name BlinkingLight
extends OmniLight3D
## An OmniLight3D (no shadows) that flashes on and off, for the patrol car light bar.

@export var rate_hz: float = 2.0
@export var phase: float = 0.0
@export var on_energy: float = 3.0

var _time: float = 0.0


func _process(delta: float) -> void:
	_time += delta
	light_energy = on_energy if fposmod(_time * rate_hz + phase, 1.0) < 0.5 else 0.0
