class_name CombatPictures
extends Node
## Stages honest in-game pictures of fighting and gear in the real game world (run_pictures.gd starts it):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy
##       --resolution 1280x720 -s res://tests/play/run_pictures.gd -- <name>[,<name>...] <folder>

signal finished

const SPOT: Vector3 = Vector3(1560.0, 0.3, 1893.0)

var world: GameWorld = null
var folder: String = "/tmp"


func run(names: PackedStringArray, out_folder: String) -> void:
	folder = out_folder
	GameState.set_flag(&"tutorial_seen", true)
	MissionManager.completed_missions.assign([&"m_0_1", &"m_0_2", &"m_0_3", &"m_0_4"])
	RankSystem.xp = RankSystem.get_xp_required(16)
	RankSystem.rank = 16
	EconomySystem.station_funds = 48250
	TimeWeather.set_hour(15.5)
	world = (load("res://world/game/game_world.tscn") as PackedScene).instantiate() as GameWorld
	world.show_briefing = false
	world.enable_autosave = false
	world.capture_mouse = false
	world.restore_saved_state = false
	world.stream_with_threads = false
	add_child(world)
	await _frames(5)
	for picture: String in names:
		await call("shot_" + picture)
	finished.emit()


func _frames(count: int) -> void:
	for i: int in count:
		await get_tree().process_frame


func _player() -> PlayerController:
	return world.player


func _save(picture: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	var path: String = folder.path_join("combat_%s.png" % picture)
	image.save_png(path)
	print("saved ", path, "  draw calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))


func _go(at: Vector3, yaw: float, pitch: float = -0.08) -> void:
	var player: PlayerController = _player()
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.set_facing_yaw(yaw)
	player.set_view(yaw, pitch)
	world.streamer.update_now()
	await _frames(6)


func _give(ids: Array[StringName]) -> void:
	for id: StringName in ids:
		_player().loadout.grant_temporary(id)


func _clear_people() -> void:
	for node: Node in get_tree().get_nodes_in_group(Suspect.GROUP):
		node.queue_free()
	CombatState.reset()
	CombatGroup.reset_all()
	await _frames(2)


func _man(at: Vector3, extra: Dictionary = {}) -> Suspect:
	var config: Dictionary = {"archetype": &"boss_guard", "armed": true, "may_shoot": true, "position": at, "yaw": 0.0, "look_seed": 31,
			"report_to_mission": false}
	config.merge(extra, true)
	return world.spawn_suspect(config) as Suspect


func _look(point: Vector3) -> void:
	var player: PlayerController = _player()
	for i: int in 6:
		var to_point: Vector3 = point - player.camera.global_position
		player.set_view(atan2(-to_point.x, -to_point.z), atan2(to_point.y, Vector2(to_point.x, to_point.z).length()))
		await _frames(1)


## Over the shoulder at a man with a gun in the street.
func shot_aim() -> void:
	await _go(SPOT, 0.0)
	_give([GearCatalog.PISTOL, GearCatalog.VEST_2])
	_player().loadout.equip(GearCatalog.PISTOL)
	var man: Suspect = _man(SPOT + Vector3(1.2, 0.0, -11.0), {"look_seed": 12, "yaw": PI})
	await _frames(4)
	man.combat.begin(_player())
	await _frames(12)
	Input.action_press(&"aim")
	await _frames(25)
	await _look(man.global_position + Vector3.UP * 1.15)
	await _save("aim")
	Input.action_release(&"aim")
	await _clear_people()


## Behind a crate, two men shooting.
func shot_cover() -> void:
	await _go(SPOT + Vector3(0.0, 0.0, 2.0), 0.0)
	_give([GearCatalog.PISTOL, GearCatalog.VEST_2])
	_player().loadout.equip(GearCatalog.PISTOL)
	BreakableCover.make(world.world_root, SPOT + Vector3(0.0, -0.15, 0.6), Vector3(1.7, 1.0, 0.8))
	await _frames(3)
	_player().toggle_cover()
	var one: Suspect = _man(SPOT + Vector3(-2.6, 0.0, -12.0), {"look_seed": 12})
	var two: Suspect = _man(SPOT + Vector3(3.0, 0.0, -14.0), {"look_seed": 19})
	await _frames(4)
	one.combat.begin(_player())
	two.combat.begin(_player())
	await _look(one.global_position + Vector3.UP * 1.0)
	await _frames(50)
	Input.action_press(&"aim")
	await _frames(20)
	await _look(one.global_position + Vector3.UP * 1.1)
	_player().gear.press_fire()
	await _frames(1)
	await _save("cover")
	Input.action_release(&"aim")
	await _clear_people()


func shot_wheel() -> void:
	await _go(SPOT, 0.4)
	_give([GearCatalog.PISTOL, GearCatalog.TASER, GearCatalog.SPRAY, GearCatalog.SHOTGUN, GearCatalog.RUBBER_RIFLE, GearCatalog.SHIELD,
			GearCatalog.SMOKE, GearCatalog.STUN, GearCatalog.SPIKES, GearCatalog.BATON, GearCatalog.RAM])
	_player().loadout.equip(GearCatalog.PISTOL)
	await _frames(4)
	var wheel: GearWheel = _wheel()
	wheel.open()
	wheel.point_at(GearCatalog.TASER)
	await _frames(4)
	await _save("wheel")
	wheel.close(false)


func shot_binoculars() -> void:
	await _go(SPOT, 0.0)
	_give([GearCatalog.BINOCULARS])
	var man: Suspect = _man(SPOT + Vector3(2.0, 0.0, -42.0), {"weapon": &"rifle", "yaw": PI * 0.7})
	await _frames(4)
	_player().gear.toggle_binoculars()
	_player().gear.change_zoom(3)
	await _frames(20)
	await _look(man.global_position + Vector3.UP * 1.1)
	await _frames(8)
	await _save("binoculars")
	_player().gear.set_view(PlayerGear.View.NONE)
	await _clear_people()


func shot_photo() -> void:
	await _go(SPOT, 0.0)
	_give([GearCatalog.CAMERA])
	var man: Suspect = _man(SPOT + Vector3(0.5, 0.0, -9.0), {"yaw": PI * 1.12, "look_seed": 8})
	await _frames(4)
	_player().gear.toggle_camera()
	for i: int in 6:
		_player().gear.change_zoom(1)
	await _frames(20)
	await _look(man.global_position + Vector3.UP * 1.0)
	await _frames(12)
	await _save("photo_view")
	_player().gear.take_photo()
	await _frames(9)
	await _save("photo_taken")
	_player().gear.set_view(PlayerGear.View.NONE)
	await _clear_people()


func shot_locker() -> void:
	_player().loadout.clear_temporary()
	for id: StringName in [&"armory", &"taser", &"rubber_rifle", &"shotgun", &"riot_shield", &"battering_ram", &"vest_2", &"pepper_spray"]:
		EconomySystem.owned_items[String(id)] = 1
	_player().loadout.refresh()
	await _go(world.get_location(&"loc_station_room_armory").origin + Vector3.UP * 0.2 if world.has_location(&"loc_station_room_armory") else world.station.get_player_start().origin, 0.0)
	_armory().open_locker()
	await _frames(6)
	await _save("locker")
	_armory().close()


func shot_down() -> void:
	await _go(SPOT, 0.3)
	_player().take_shot(900.0, null)
	await _frames(30)
	await _save("down")
	_player().revive(100.0)


func shot_hospital() -> void:
	var hospital: HospitalFlow = null
	for node: Node in world.hud_root.get_children():
		if node is HospitalFlow:
			hospital = node as HospitalFlow
	hospital.start()
	await get_tree().create_timer(5.5).timeout
	await _save("hospital")
	hospital.leave(&"patrol")
	await get_tree().create_timer(1.5).timeout


func shot_forensic() -> void:
	await _go(SPOT, 0.0, -0.5)
	EvidenceTrace.place(world.world_root, &"p1", EvidenceTrace.FOOTPRINT, SPOT + Vector3(0.4, -0.13, -2.2))
	EvidenceTrace.place(world.world_root, &"p2", EvidenceTrace.TIRE_TRACK, SPOT + Vector3(-0.9, -0.13, -2.8))
	EvidenceTrace.place(world.world_root, &"p3", EvidenceTrace.SHELL_CASE, SPOT + Vector3(0.0, -0.13, -1.7))
	_give([GearCatalog.FORENSIC_BASIC])
	_player().gear.toggle_forensic()
	await _frames(20)
	await _save("forensic")
	_player().gear.set_forensic(false)


func shot_throw() -> void:
	await _go(SPOT, 0.0, 0.05)
	_give([GearCatalog.SMOKE])
	SmokeCloud.spawn(world.world_root, SPOT + Vector3(-4.0, 0.0, -13.0), 5.0, 20.0)
	_player().loadout.equip(GearCatalog.SMOKE)
	await get_tree().create_timer(2.5).timeout
	_player().gear.press_fire()
	await _frames(10)
	await _save("throw")
	_player().gear.cancel_action()


func shot_ambulance() -> void:
	await _go(SPOT, -0.5)
	var man: Suspect = _man(SPOT + Vector3(2.5, 0.0, -7.0), {"armed": false})
	await _frames(4)
	man.take_hit(500.0)
	man.make_severe()
	var ambulance: Ambulance = Ambulance.send(world.world_root, man.global_position, world.life.traffic_graph.graph, 6.0)
	await ambulance.arrived
	await get_tree().create_timer(4.0).timeout
	var to_it: Vector3 = ambulance.global_position - _player().global_position
	_player().set_view(atan2(-to_it.x, -to_it.z) + 0.1, -0.12)
	await _frames(10)
	await _save("ambulance")


func shot_partner() -> void:
	await _go(SPOT, 0.0)
	_give([GearCatalog.PISTOL, GearCatalog.VEST_2])
	_player().loadout.equip(GearCatalog.PISTOL)
	var officer: Partner = world.spawn_partner(&"officer_3") as Partner
	officer.combat.armed_override = true
	officer.global_position = SPOT + Vector3(2.0, 0.0, -2.5)
	var man: Suspect = _man(SPOT + Vector3(-1.0, 0.0, -13.0), {"look_seed": 19})
	await _frames(4)
	man.combat.begin(_player())
	for i: int in 200:
		await _frames(1)
		if officer.combat.phase == PartnerCombat.Phase.PEEK:
			break
	await _frames(6)
	_player().set_view(-0.1, -0.05)
	await _frames(4)
	await _save("partner")
	await _clear_people()


func _wheel() -> GearWheel:
	for node: Node in world.hud_root.get_children():
		if node is GearWheel:
			return node as GearWheel
	return null


func _armory() -> ArmoryScreen:
	for node: Node in world.hud_root.get_children():
		if node is ArmoryScreen:
			return node as ArmoryScreen
	return null


## How many draw calls the combat HUD costs: the same view with it and without it.
func shot_calls() -> void:
	await _go(SPOT, 0.0)
	_give([GearCatalog.PISTOL, GearCatalog.VEST_2])
	_player().loadout.equip(GearCatalog.PISTOL)
	_player().gear.set_aiming(true)
	var layers: Array[CanvasLayer] = []
	for node: Node in world.hud_root.get_children():
		if node is CombatHud or node is GearWheel:
			layers.append(node as CanvasLayer)
	for shown: bool in [true, false, true, false]:
		for layer: CanvasLayer in layers:
			layer.visible = shown
		await _frames(6)
		print("combat HUD %s: %d draw calls" % ["on" if shown else "off", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	for layer: CanvasLayer in layers:
		layer.visible = true
	_wheel().open()
	await _frames(6)
	print("wheel open: %d draw calls" % RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	_wheel().close(false)
