extends Node
## Pictures of the station screens for a human eye (not in the exported game):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy
##     --resolution 1280x720 res://tests/play/station_preview.tscn -- --screens=booking,board --out=/tmp/shots
## Every screen is opened by the same open() as in the game, on a prepared save (rank 9, chapter 2).

const NEW_GAME: GDScript = preload("res://ui/menus/new_game.gd")
const SETTLE_FRAMES: int = 24

var out_dir: String = "/tmp/shots"
var screens: PackedStringArray = PackedStringArray()


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--screens="):
			screens = arg.trim_prefix("--screens=").split(",")
		elif arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var back: ColorRect = ColorRect.new()
	back.color = Color(0.36, 0.4, 0.45)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	_prepare()
	_run.call_deferred()


## A game that is well on its way.
func _prepare() -> void:
	NEW_GAME.apply_new_game("יוסף חיים", "שגיא")
	TimeWeather.set_clock_paused(true)
	RadioSystem.skip_all()
	for mission: StringName in [&"m_0_1", &"m_0_2", &"m_0_3", &"m_0_4", &"m_1_1", &"m_1_2", &"m_1_3", &"m_1_4", &"m_1_5", &"m_1_6", &"m_1_7", &"m_1_8", &"m_1_9", &"spy_2", &"spy_3", &"spy_4"]:
		MissionManager.completed_missions.append(mission)
		MissionManager.mission_completed.emit(mission)
	RankSystem.add_xp(&"debug", RankSystem.get_xp_required(9))
	GameState.set_chapter(1)
	EconomySystem.add_income(&"station", 68000, &"weekly_budget")
	EconomySystem.add_income(&"personal", 9000, &"salary")
	for item: StringName in [&"armory", &"garage", &"cells_1", &"interrogation_room", &"youth_club"]:
		StationOps.buy(item)
	StationOps.rooms.tick(INF)
	for item: StringName in [&"new_cruiser", &"taser", &"handcuffs", &"flashlight", &"pepper_spray", &"team_pizza", &"clinic"]:
		StationOps.buy(item)
	EconomySystem.paid_officers = 5
	EconomySystem.pay_expense(&"station", 500, &"officer_wages")
	StationOps.fleet.report_damage(StationOps.fleet.active_id, 2)
	StationOps.fleet.vehicles[1]["job"] = {}
	for n: int in 5:
		var id: int = StationOps.booking.add_arrest({"call": ["shoplifting", "burglary", "street_fight", "illegal_weapon", "car_theft"][n], "look_seed": 4431 + n * 977, "district": n % 2})
		StationOps.booking.load_in_car(id)
		StationOps.booking.deliver_car()
		if n < 3:
			StationOps.booking.auto_book(id, StationOps.rooms.get_cell_capacity())
	StationOps.booking.empty_cells(8)
	StationOps.booking.hold_court()
	for n: int in 4:
		var id: int = StationOps.booking.add_arrest({"call": ["shoplifting", "burglary", "protection_money", "illegal_weapon"][n], "look_seed": 991 + n * 3119, "district": n % 2})
		StationOps.booking.load_in_car(id)
		StationOps.booking.deliver_car()
		if n < 3:
			StationOps.booking.auto_book(id, StationOps.rooms.get_cell_capacity())
	for def: StringName in [&"fingerprint", &"shell", &"clip", &"testimony", &"stolen_goods"]:
		CaseFiles.add_evidence(def, {"case": "snake", "place": tr("HOTSPOT_0_1")})
	CaseFiles.lab.start_test(str(CaseFiles.evidence.get_lab_queue()[0]["id"]))
	CaseFiles.link_cards(&"snake", &"eddie", &"warehouse", &"manages")
	CaseFiles.link_cards(&"snake", &"notebook", &"grocery", &"listed_in")
	CaseFiles.link_cards(&"snake", &"franco", &"pawnshop", &"manages")
	CaseFiles.link_cards(&"snake", &"marcus", &"boss", &"works_for")
	StationOps.visitors._write_note(3)
	StationOps.visitors._write_note(14)
	StationOps.visitors._write_note(7)
	StationOps.city.clean_spot(&"hs_0_2")
	CaseFiles.spies.make_report(TimeWeather.day)
	StationOps.wardrobe.wear(&"day_uniform")


## A tab of the tablet ("tab_board", "tab_station-cameras") or the monitor wall ("wall", "wall-back").
func _shoot_tablet(id: String) -> void:
	var tablet: Tablet = (load("res://ui/tablet/tablet.tscn") as PackedScene).instantiate() as Tablet
	add_child(tablet)
	await get_tree().process_frame
	var parts: PackedStringArray = id.trim_prefix("tab_").split("-")
	var tab_id: StringName = StringName(parts[0])
	if tab_id == TabletModel.TAB_CAMERAS:
		_open_camera_room()
	tablet.open(tab_id)
	var tab: TabletTab = tablet.get_tab(tab_id)
	if parts.size() > 1:
		match parts[0]:
			"station":
				(tab as TabStation).page = StringName(parts[1])
				tab.refresh()
			"board":
				if parts[1] == "list":
					(tab as TabBoard).show_list = true
					tab.refresh()
				else:
					(tab as TabBoard)._on_pair(&"watch", &"pawnshop")
			"shop":
				TabShop.ask_to_buy(tab, &"pepper_spray")
			"cameras":
				(tab as TabCameras).choose_watcher()
			"guide":
				(tab as TabGuide).show_topic(StringName(parts[1]))
	for _n: int in SETTLE_FRAMES:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, id])
	tablet.close()
	tablet.queue_free()
	await get_tree().process_frame


func _open_camera_room() -> void:
	GameState.set_chapter(3)
	if not CameraSystem.has_camera_room():
		RankSystem.add_xp(&"debug", RankSystem.get_xp_required(12))
		EconomySystem.owned_items[&"camera_room"] = 1
	CameraSystem.grant_cameras([&"south_station_entrance", &"south_grocery_corner", &"south_basketball_court", &"south_street_9", &"south_rail_bridge"] as Array[StringName])
	CameraSystem.break_camera(&"south_rail_bridge")
	CameraSystem.add_wanted_plate("4KDR291")


func _shoot_wall(id: String) -> void:
	_open_camera_room()
	TimeWeather.day = 3
	TimeWeather.set_hour(14.5)
	CameraSystem.recorder.add_mark(&"south_grocery_corner", StationData.now_hours() - 6.2, "CAM_MARK_STOLEN")
	CameraSystem.recorder.add_mark(&"south_grocery_corner", StationData.now_hours() - 15.0, "CAM_SIGHT_1")
	var wall: MonitorWall = (load("res://ui/monitors/monitor_wall.tscn") as PackedScene).instantiate() as MonitorWall
	add_child(wall)
	wall.open()
	wall.snapshot_interval_s = 0.05
	wall.select_slot(1)
	if id != "wall":
		wall.enlarge()
		wall.seek(StationData.now_hours() - (15.2 if id == "wall-night" else 4.03))
		wall.set_paused(true)
	for _n: int in SETTLE_FRAMES * 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, id])
	wall.close()
	wall.queue_free()
	await get_tree().process_frame


func _shoot_clip(id: String) -> void:
	_open_camera_room()
	var clip: Dictionary = CameraSystem.save_clip(&"south_grocery_corner", StationData.now_hours() - 3.0)
	var host: Control = Control.new()
	host.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(host)
	var player: ClipPlayer = ClipPlayer.open_on(host, int(clip["id"]))
	for _n: int in SETTLE_FRAMES:
		await get_tree().process_frame
	player.set_paused(true)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, id])
	host.queue_free()


func _run() -> void:
	for id: String in screens:
		if id.begins_with("tab_"):
			await _shoot_tablet(id)
			continue
		if id.begins_with("wall"):
			await _shoot_wall(id)
			continue
		if id == "clip":
			await _shoot_clip(id)
			continue
		var screen: StationScreen = make_screen(id)
		if screen == null:
			print("unknown screen ", id)
			continue
		add_child(screen)
		await get_tree().process_frame
		screen.open()
		_stage(id, screen)
		for _n: int in SETTLE_FRAMES:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out_dir, id])
		screen.close()
		screen.queue_free()
		await get_tree().process_frame
	get_tree().quit()


func make_screen(id: String) -> StationScreen:
	var screen: StationScreen = StationScreens.make(StringName(id.split("-")[0]))
	match id:
		"interrogation", "interrogation-end":
			(screen as ScreenInterrogation).talk = CaseFiles.request_interrogation(&"marcus")
		"witness":
			CrimeSystem.trust[0] = 55.0
			for n: int in 40:
				var talk: WitnessTalk = CaseFiles.request_witness_talk(0, 300 + n)
				(screen as ScreenWitness).talk = talk
				if not talk.scared and talk.tier == WitnessTalk.TIER_CAREFUL:
					break
		"ceremony":
			(screen as ScreenCeremony).rank = 9
		"informant":
			TimeWeather.set_hour(22.0)
		"wardrobe":
			for item: StringName in [&"raincoat", &"hat_visor", &"sunglasses"]:
				StationOps.buy(item)
			StationOps.wardrobe.wear(&"day_uniform")
	return screen


## Brings a screen to the moment worth seeing.
func _stage(id: String, screen: StationScreen) -> void:
	match id:
		"booking-prints":
			var desk: ScreenBooking = screen as ScreenBooking
			desk.gauge.value = 0.6
			desk._press_task()
			desk.gauge.value = 0.75
			desk._release_task()
		"booking-items", "booking-charge", "booking-done":
			var desk: ScreenBooking = screen as ScreenBooking
			desk.photo_quality = 0.9
			desk.prints_quality = 0.9
			desk.step = {"booking-items": ScreenBooking.STEP_ITEMS, "booking-charge": ScreenBooking.STEP_CHARGE, "booking-done": ScreenBooking.STEP_CHARGE}[id]
			desk.refresh()
			if id == "booking-done":
				desk._finish(str((StationOps.booking.get_record(desk.record_id)["true_charges"] as Array)[0]))
		"interrogation":
			var room: ScreenInterrogation = screen as ScreenInterrogation
			room.talk.act(Interrogation.ACT_FRIENDLY)
			room.talk.contradict("s2", CaseFiles.evidence.get_item("story_1_6"))
			room.chosen_statement = "s1"
			room.refresh()
			room._typed = 999.0
		"interrogation-end":
			var room: ScreenInterrogation = screen as ScreenInterrogation
			room.talk.pressure = 70.0
			room.talk.contradict("s2", CaseFiles.evidence.get_item("story_1_6"))
			room._typed = 999.0
		"witness":
			(screen as ScreenWitness)._ask(&"what")
			(screen as ScreenWitness)._ask(&"who")
		"ceremony":
			(screen as ScreenCeremony)._elapsed = 6.0
		"office-books":
			(screen as ScreenOffice)._show_page(ScreenOffice.PAGE_BOOKS)
		"office-mood":
			(screen as ScreenOffice)._show_page(ScreenOffice.PAGE_MOOD)
		"briefing-archive":
			(screen as ScreenBriefing).page = 1
			screen.refresh()
		"armory-receipt":
			screen.show_receipt(StationOps.get_last_receipt())
		"armory-ask":
			screen.ask_purchase(&"red_dot_sight")
		"board-ask":
			(screen as ScreenBoard)._on_pair(&"watch", &"pawnshop")
