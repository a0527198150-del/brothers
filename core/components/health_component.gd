class_name HealthComponent
extends Node
## Health without death (CLAUDE.md §7.8, partE §2): at 0 the owner becomes "wounded", never dead.
## Regenerates slowly after a quiet time. A partner (or a mission) calls revive().

## Emitted when health changes.
signal health_changed(health: float, max_health: float)
## Emitted after damage was taken (actual amount after the multiplier).
signal damaged(amount: float, health: float)
## Emitted when health reaches 0 (wounded, waiting for help).
signal wounded
## Emitted when helped up with [param health].
signal revived(health: float)

## Full health (CLAUDE.md §7.8: 100).
@export var max_health: float = 100.0
## Regeneration per second after [member regen_delay_s] without damage (CLAUDE.md §7.8: 5 / s after 6 s).
@export var regen_per_s: float = 5.0
@export var regen_delay_s: float = 6.0
## Damage multiplier (difficulty, vest).
@export var damage_multiplier: float = 1.0
## Off for NPCs that should not heal by themselves.
@export var can_regen: bool = true

## Current health.
var health: float = 100.0
## True while wounded (health 0, waiting for a partner).
var is_wounded: bool = false

var _since_damage_s: float = 0.0


func _ready() -> void:
	health = max_health


func _physics_process(delta: float) -> void:
	tick(delta)


## Regeneration timer. Called every physics frame when in the tree.
func tick(delta: float) -> void:
	if is_wounded or not can_regen or health >= max_health:
		return
	_since_damage_s += delta
	var regen_time: float = minf(delta, maxf(0.0, _since_damage_s - regen_delay_s))
	if regen_time > 0.0:
		_set_health(minf(max_health, health + regen_per_s * regen_time))


## Takes [param amount] damage (times the multiplier). Returns the damage actually taken.
func take_damage(amount: float) -> float:
	if is_wounded or amount <= 0.0:
		return 0.0
	var taken: float = minf(health, amount * damage_multiplier)
	_since_damage_s = 0.0
	_set_health(health - taken)
	damaged.emit(taken, health)
	if health <= 0.0:
		is_wounded = true
		wounded.emit()
	return taken


## Adds health (first aid, pickups). Does nothing while wounded – use revive().
func heal(amount: float) -> void:
	if is_wounded or amount <= 0.0:
		return
	_set_health(minf(max_health, health + amount))


## Helps the wounded owner up with [param new_health] (partE §2.4: 60 / 40 / 25 by difficulty).
func revive(new_health: float) -> void:
	if not is_wounded:
		return
	is_wounded = false
	_since_damage_s = 0.0
	_set_health(clampf(new_health, 1.0, max_health))
	revived.emit(health)


## Health 0..1.
func get_ratio() -> float:
	if max_health <= 0.0:
		return 0.0
	return clampf(health / max_health, 0.0, 1.0)


func _set_health(value: float) -> void:
	if is_equal_approx(value, health):
		health = value
		return
	health = value
	health_changed.emit(health, max_health)
