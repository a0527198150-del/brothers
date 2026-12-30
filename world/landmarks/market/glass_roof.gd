class_name GlassRoof
extends Node
## The glass roof of the old market hall (MarketRoofs): the iron beams carry the officer, the glass does not. A step on
## the glass cracks it (event "glass_cracked"), whoever stays on it falls onto a stall (event "glass_broke"; he gets up
## and limps, nobody is hurt). Going over the roof at all is the event "glass_crossed". Broken fields are replaced when
## nobody is near for a while.

const HOLD_S: float = 1.1
const HEAL_RATE: float = 0.6
const LEVEL_M: float = 0.5
const REPAIR_M: float = 60.0
const REPAIR_S: float = 90.0
const CHECK_S: float = 1.0
const CRACK_SOUND: String = "res://audio/sfx/glass_crack.wav"
const BREAK_SOUND: String = "res://audio/sfx/glass_break.wav"

var roof: MarketRoofs = null
## Seconds each field was stood on.
var load_s: Dictionary[StringName, float] = {}
var broken: Array[StringName] = []

var _is_over: bool = false
var _last: StringName = &""
var _away_s: float = 0.0


func _ready() -> void:
	# A roof that was built again (he was away, a loaded game) remembers its broken fields.
	for col: int in MarketRoofs.PANE_COLS:
		for row: int in MarketRoofs.PANE_ROWS:
			var id: StringName = MarketRoofs.pane_id(col, row)
			if not bool(roof.get_state(StringName("set:%s" % id), true)):
				broken.append(id)


func _physics_process(delta: float) -> void:
	var player: PlayerController = _find_player()
	if player == null:
		return
	var local: Vector3 = roof.to_local(player.global_position)
	_repair(delta, player.global_position.distance_to(roof.global_position))
	step(local, player.is_on_floor(), delta)


func _find_player() -> PlayerController:
	return get_tree().get_first_node_in_group(&"player") as PlayerController


## One moment of somebody at [param local] (the roof's frame).
func step(local: Vector3, is_standing: bool, delta: float) -> void:
	var pane: Vector2i = MarketRoofs.pane_at(local)
	var is_here: bool = pane.x >= 0 and absf(local.y - MarketRoofs.GLASS_Y) < LEVEL_M
	if is_here and is_standing and not _is_over:
		_is_over = true
		_report(&"glass_crossed")
	elif pane.x < 0:
		_is_over = false
	var id: StringName = MarketRoofs.pane_id(pane.x, pane.y) if is_here and is_standing and not MarketRoofs.is_on_beam(local) else &""
	for other: StringName in load_s.keys():
		if other != id:
			load_s[other] = maxf(0.0, load_s[other] - delta * HEAL_RATE)
	if id == &"" or broken.has(id):
		_last = &""
		return
	if _last != id:
		_last = id
		_report(&"glass_cracked")
		KitServices.play_at(roof, CRACK_SOUND, roof.to_global(local))
	load_s[id] = float(load_s.get(id, 0.0)) + delta
	if load_s[id] >= HOLD_S:
		break_pane(id, local)


## The field gives way.
func break_pane(id: StringName, local: Vector3 = Vector3.ZERO) -> void:
	if broken.has(id):
		return
	broken.append(id)
	roof.set_state(StringName("set:%s" % id), false)
	_report(&"glass_broke")
	KitServices.play_at(roof, BREAK_SOUND, roof.to_global(local), 40.0)


## New glass everywhere.
func repair() -> void:
	for id: StringName in broken:
		roof.set_state(StringName("set:%s" % id), true)
	broken.clear()
	load_s.clear()


func _repair(delta: float, distance: float) -> void:
	_away_s = _away_s + delta if distance > REPAIR_M and not broken.is_empty() else 0.0
	if _away_s > REPAIR_S:
		repair()


func _report(event_id: StringName) -> void:
	var missions: Node = KitServices.node(&"MissionManager")
	if missions != null:
		missions.call(&"report_event", event_id, &"market_roofs")
