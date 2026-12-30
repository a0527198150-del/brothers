class_name PlayerCondition
extends Node
## The player's stamina in the world (partE 3.5): a sprint costs, walking and standing bring it back, and under a fifth he
## only jogs and breathes hard until he has rested a little. Also the toughness of the high ranks. The bar shows only while
## it is not full. It works on the player's own tuning, so it needs no change in the player's code.

const STAND_MPS: float = 0.4
const BREATH_S: float = 1.5
const BREATH_DB: float = -13.0
const REFRESH_S: float = 0.5
const BASE_HEALTH: float = 100.0

var link: StationLink = null
var stamina: float = 100.0
## True from the moment he ran out until he has rested.
var tired: bool = false
var bar: StaminaBar = null

var _player: Node3D = null
var _tuning: Resource = null
var _sprint_mps: float = 0.0
var _breath_left_s: float = 0.0
var _refresh_left_s: float = 0.0


## A thin line at the bottom of the picture: silver, gold when it runs low.
class StaminaBar:
	extends Control

	const SIZE: Vector2 = Vector2(210.0, 7.0)
	const UP_PX: float = 46.0

	var share: float = 1.0
	var reach: float = 1.0
	var low: bool = false
	var alpha: float = 0.0

	func _draw() -> void:
		var at: Vector2 = Vector2((size.x - SIZE.x) * 0.5, size.y - UP_PX)
		draw_rect(Rect2(at - Vector2.ONE * 2.0, SIZE + Vector2.ONE * 4.0), Color(0.02, 0.03, 0.06, 0.62 * alpha))
		# The part that tiredness took is hatched dark; the line fills from the right, like every bar of the game.
		var full: float = SIZE.x * reach
		draw_rect(Rect2(at + Vector2(SIZE.x - full, 0.0), Vector2(full, SIZE.y)), Color(0.32, 0.36, 0.44, 0.55 * alpha))
		var now: float = full * share
		var color: Color = TabletKit.GOLD if low else TabletKit.SILVER
		draw_rect(Rect2(at + Vector2(SIZE.x - now, 0.0), Vector2(now, SIZE.y)), Color(color, alpha))


func setup(station_link: StationLink) -> void:
	link = station_link
	var layer: CanvasLayer = CanvasLayer.new()
	layer.name = "StaminaLayer"
	add_child(layer)
	bar = StaminaBar.new()
	bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bar)
	stamina = StationOps.form.get_max_stamina()
	RankSystem.rank_up.connect(func(_rank: int) -> void: _apply_toughness())
	StationOps.state_loaded.connect(func() -> void:
		stamina = StationOps.form.get_max_stamina()
		tired = false
		_apply_toughness())


## The player's own copy of his numbers, so a jog does not change anybody else.
func _take(player: Node3D) -> void:
	_player = player
	_tuning = null
	if player.get(&"tuning") is Resource and &"sprint_speed" in (player.get(&"tuning") as Resource):
		_tuning = (player.get(&"tuning") as Resource).duplicate()
		player.set(&"tuning", _tuning)
		_sprint_mps = float(_tuning.get(&"sprint_speed"))
	_apply_toughness()


func _apply_toughness() -> void:
	var health: HealthComponent = _player.get(&"health") as HealthComponent if is_instance_valid(_player) else null
	if health == null:
		return
	var most: float = BASE_HEALTH * RankPerks.get_factor(&"toughness")
	if not is_equal_approx(most, health.max_health):
		var share: float = health.health / maxf(health.max_health, 1.0)
		health.max_health = most
		if not health.is_wounded:
			health.health = most * share


func _physics_process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	var player: Node3D = link.get_player()
	if player == null:
		return
	if player != _player:
		_take(player)
	_refresh_left_s -= delta
	if _refresh_left_s <= 0.0:
		_refresh_left_s = REFRESH_S
		StationOps.form.at_station = link.is_in_station()
	var form: PlayerForm = StationOps.form
	var most: float = form.get_max_stamina()
	var velocity: Vector3 = player.get(&"velocity") if player.get(&"velocity") is Vector3 else Vector3.ZERO
	var speed: float = Vector2(velocity.x, velocity.z).length()
	if link.get_vehicle() != null:
		speed = 0.0
	if speed > STAND_MPS and player.get(&"sprinting") == true and not tired:
		stamina -= form.get_value("sprint_per_s") * delta
	else:
		stamina += form.get_value("stand_per_s" if speed <= STAND_MPS else "walk_per_s") * delta
	stamina = clampf(stamina, 0.0, most)
	if stamina < form.get_value("tired_below"):
		tired = true
	elif stamina >= minf(form.get_value("rested_above"), most):
		tired = false
	if _tuning != null:
		_tuning.set(&"sprint_speed", form.get_value("tired_speed_mps") if tired else _sprint_mps)
	_breathe(delta)
	_show_bar(delta, most)


func _breathe(delta: float) -> void:
	_breath_left_s -= delta
	if tired and _breath_left_s <= 0.0:
		_breath_left_s = BREATH_S
		StationSounds.play(self, StationSounds.BREATH, Constants.BUS_SFX, BREATH_DB)


func _show_bar(delta: float, most: float) -> void:
	var wanted: float = 1.0 if stamina < most - 0.5 and UIManager.get_top_screen() == &"" and link.get_vehicle() == null else 0.0
	var before: float = bar.alpha
	bar.alpha = move_toward(bar.alpha, wanted, delta * 3.0)
	if bar.alpha <= 0.0 and before <= 0.0:
		return
	bar.share = stamina / maxf(most, 1.0)
	bar.reach = clampf(most / StationOps.form.get_value("stamina"), 0.0, 1.0)
	bar.low = tired or stamina < StationOps.form.get_value("rested_above")
	bar.queue_redraw()
