class_name CombatArena
extends Node3D
## A small yard for simulated fire-fights (tests/play/run_combat.gd) and combat pictures: crates, a wall, a parked
## car, the real player with real keys (CombatBot presses them), partners and suspects with their real AI.

const SIZE_M: float = 90.0

var player: PlayerController = null
var bot: CombatBot = null
var partners: Array[Partner] = []
var enemies: Array[Suspect] = []
var kids: Array[KidBrain] = []
## Shots fired by anybody while a boy stood in the line (must stay empty).
var kid_line_shots: Array[String] = []
var shots: Dictionary = {}
var hits_on_player: int = 0
var enemy_hits: int = 0
var blocked: Dictionary = {}
var ambulances: Array[Ambulance] = []
## < 0 = the real 40-75 s.
var ambulance_s: float = -1.0
## False where the CombatDirector of the game world does it.
var sends_ambulances: bool = true
## Where actors are added.
var actors_root: Node = self
var log_lines: Array[String] = []
var time_s: float = 0.0


func _ready() -> void:
	CombatState.reset()
	CombatGroup.reset_all()
	build_place()
	_listen()


## The yard and the officer (CombatStreet uses the real game world instead).
func build_place() -> void:
	AIPlayground.make_ground(self, SIZE_M)
	# The yard: low crates and walls on both sides, a tall container, a car across the middle.
	AIPlayground.make_box(self, Vector3(0.0, 0.0, 6.0), Vector3(2.4, 1.05, 0.8))
	AIPlayground.make_box(self, Vector3(-5.0, 0.0, 5.0), Vector3(1.8, 1.05, 0.9))
	AIPlayground.make_box(self, Vector3(5.0, 0.0, 5.5), Vector3(2.0, 1.05, 0.9))
	AIPlayground.make_box(self, Vector3(-3.0, 0.0, -8.0), Vector3(2.0, 1.05, 0.9))
	AIPlayground.make_box(self, Vector3(3.5, 0.0, -9.0), Vector3(2.2, 1.05, 0.9))
	AIPlayground.make_box(self, Vector3(0.5, 0.0, -14.0), Vector3(3.0, 2.6, 1.2))
	AIPlayground.make_box(self, Vector3(-8.0, 0.0, -12.0), Vector3(1.6, 1.05, 1.0))
	AIPlayground.make_box(self, Vector3(9.0, 0.0, -13.0), Vector3(1.8, 1.05, 1.0))
	AIPlayground.make_box(self, Vector3(10.0, 0.0, -2.0), Vector3(1.0, 2.6, 4.0))
	# Walls round the yard.
	var half: float = SIZE_M * 0.5 - 1.0
	for side: float in [-1.0, 1.0]:
		AIPlayground.make_box(self, Vector3(side * half, 0.0, 0.0), Vector3(0.6, 3.0, SIZE_M - 2.0))
		AIPlayground.make_box(self, Vector3(0.0, 0.0, side * half), Vector3(SIZE_M - 2.0, 3.0, 0.6))
	player = AIPlayground.make_player(self, Vector3(0.0, 0.05, 7.4), true)
	player.capture_mouse = false
	player.make_camera_current = true
	player.loadout.auto_save = false


func _listen() -> void:
	var bus: CombatBus = CombatBus.get_bus()
	bus.shot_fired.connect(_on_shot)
	bus.player_hit.connect(func(_a: float, _d: Vector3) -> void: hits_on_player += 1)
	bus.suspect_neutralized.connect(func(suspect: Node3D, cause: StringName, _n: bool) -> void: note("%s down (%s)" % [(suspect as Suspect).suspect_id, cause]))
	bus.fighter_surrendered.connect(func(suspect: Node3D) -> void: note("%s gives up" % (suspect as Suspect).suspect_id))
	bus.ambulance_called.connect(func(at: Vector3) -> void:
		note("ambulance called")
		if sends_ambulances:
			ambulances.append(Ambulance.send(self, at, null, ambulance_s)))
	bus.ambulance_arrived.connect(func(_at: Vector3) -> void: note("ambulance arrived"))
	bus.severe_injury_started.connect(func(suspect: Node3D) -> void: note("%s badly hurt" % (suspect as Suspect).suspect_id))
	bus.first_aid_given.connect(func(_s: Node3D, by: Node3D) -> void: note("first aid by %s" % (by.name if by != null else "?")))
	bus.life_saved.connect(func(_s: Node3D) -> void: note("life saved"))
	bus.suspect_not_survived.connect(func(_s: Node3D) -> void: note("NOT SURVIVED"))
	bus.officer_injured.connect(func(id: StringName, level: StringName) -> void: note("%s to hospital (%s)" % [id, level]))
	bus.player_down.connect(func(_s: float) -> void: note("player down"))
	bus.player_helped_up.connect(func(_b: Node3D, h: float) -> void: note("player up again with %d" % int(h)))


func _physics_process(delta: float) -> void:
	time_s += delta
	CombatState.update()


## Gives the player everything he may hold at the end of the game (pistol ready).
func arm_player(items: Array[StringName] = [GearCatalog.PISTOL, GearCatalog.TASER, GearCatalog.VEST_2]) -> void:
	for id: StringName in items:
		player.loadout.grant_temporary(id)
	player.loadout.equip(items[0])


func add_partner(id: StringName, at: Vector3) -> Partner:
	var partner: Partner = ActorFactory.spawn_partner(id, actors_root, at)
	partner.combat.armed_override = true
	partners.append(partner)
	return partner


func add_enemy(config: Dictionary) -> Suspect:
	var full: Dictionary = {"armed": true, "may_shoot": true, "hostile": true, "hostile_range_m": 40.0, "yaw": PI,
			"report_to_mission": false, "group": &"yard", "id": StringName("man_%d" % (enemies.size() + 1)), "look_seed": 20 + enemies.size()}
	full.merge(config, true)
	var enemy: Suspect = ActorFactory.spawn_suspect(full, actors_root)
	enemy.arrested.connect(func(who: Suspect) -> void: note("%s arrested" % who.suspect_id))
	enemy.shot_fired.connect(func(who: Suspect, _f: Vector3, _t: Vector3, hit: bool) -> void:
		enemy_hits += 1 if hit else 0
		if hit:
			note("%s hits %s" % [who.suspect_id, who.combat.target.name if who.combat.target != null else "?"]))
	enemy.shot_blocked.connect(func(_w: Suspect, reason: StringName) -> void: blocked[reason] = int(blocked.get(reason, 0)) + 1)
	enemy.decided.connect(func(who: Suspect, choice: StringName) -> void: note("%s decides %s" % [who.suspect_id, choice]))
	enemies.append(enemy)
	return enemy


func add_bot() -> CombatBot:
	bot = CombatBot.new()
	bot.name = "Bot"
	bot.setup(self)
	add_child(bot)
	return bot


## Everybody is in cuffs, has given up, is on the ground or ran away.
func is_over() -> bool:
	for enemy: Suspect in enemies:
		if is_instance_valid(enemy) and enemy.is_at_large() and not PlayerGear.has_given_up(enemy) and not enemy.health.is_wounded \
				and enemy.mode != Suspect.Mode.FLEE_FOOT and enemy.mode != Suspect.Mode.TO_CAR:
			return false
	return true


func count_arrested() -> int:
	var count: int = 0
	for enemy: Suspect in enemies:
		if is_instance_valid(enemy) and enemy.arrestable.is_arrested():
			count += 1
	return count


func note(text: String) -> void:
	log_lines.append("%5.1f s  %s" % [time_s, text])


func _on_shot(shooter: Node3D, _danger: bool, from: Vector3, to: Vector3, _lethal: bool) -> void:
	var who: String = "player" if shooter == player else ("partner" if shooter is Partner else "suspect")
	shots[who] = int(shots.get(who, 0)) + 1
	for kid: KidBrain in kids:
		if is_instance_valid(kid) and KidSafety.is_point_near_line(kid.global_position + Vector3.UP, from, to, 0.75, 2.0):
			kid_line_shots.append("%s at %.1f s" % [who, time_s])
