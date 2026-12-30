extends StationWorldCase
## The station link in the real game world: every terminal opens its screen with E and closes with Esc, a man goes
## from the handcuffs to the bench, a hot spot is cleared, a ceremony starts by walking in.


func test_every_terminal_opens_and_closes() -> void:
	await spawn_world()
	assert_not_null(link, "station link in the world")
	give_money(1000)
	StationOps.booking.add_arrest({"look_seed": 5, "charges": ["theft"]})
	StationOps.booking.load_in_car(1)
	StationOps.booking.deliver_car()
	for id: StringName in StationTerminals.POINTS:
		var ok: bool = await use(link.terminals.points[id])
		assert_true(ok, "%s: E reaches it" % id)
		assert_true(link.screen != null and link.screen.is_open, "%s: its screen opens" % id)
		await get_tree().process_frame
		await press_key(KEY_ESCAPE)
		assert_true(link.screen == null, "%s: Esc closes it" % id)
		if link.screen != null:
			link.screen.close()
		await get_tree().process_frame


func test_closed_before_mission_0_4() -> void:
	await spawn_world([&"m_0_1"])
	link.terminals.refresh()
	assert_false(link.terminals.points[&"armory"].enabled, "counter closed in chapter 0")
	assert_true(link.terminals.points[&"rest"].enabled, "the camp bed works")


func test_street_arrest_to_the_bench() -> void:
	await spawn_world()
	var man: Suspect = world.spawn_suspect({"position": world.car.global_position + Vector3(3.0, 0.0, 0.0), "archetype": &"thief", "look_seed": 77, "report_to_mission": false,
		"arrest_info": {"charges": ["burglary"], "district": 0}}) as Suspect
	await frames(3)
	link.arrests.step(0.5)
	man.arrestable.force_state(ArrestableComponent.State.CUFFED) if man.arrestable.has_method(&"force_state") else man.arrestable.finish_cuffing()
	if ArrestFlow.get_record_of(man) == 0:
		man.arrested.emit(man)
	var record_id: int = ArrestFlow.get_record_of(man)
	assert_true(record_id > 0, "a record was opened")
	assert_eq(StationOps.booking.get_record(record_id)["true_charges"], ["burglary"] as Array[String])
	man.complete_search()
	assert_true(man.load_into(world.car), "into the rear door of the player's car")
	assert_eq(str(StationOps.booking.get_record(record_id)["stage"]), "car")
	# The car stands in front of the station: he goes in to the desk.
	link.arrests.step(0.5)
	assert_eq(str(StationOps.booking.get_record(record_id)["stage"]), "desk")
	link.people.refresh()
	assert_true(link.people.waiting.has(record_id), "he sits on the bench")
	StationOps.booking.auto_book(record_id, StationOps.rooms.get_cell_capacity())
	link.people.refresh()
	link.people.refresh()
	assert_true(link.people.prisoners.has(record_id), "he sits in the cell")
	assert_false(link.people.waiting.has(record_id))


func test_ceremony_when_he_walks_in() -> void:
	await spawn_world()
	set_rank(2)
	RankSystem.pending_ceremonies.assign([2])
	assert_eq(StationLink.get_badge_rank(), 1, "old badge until the ceremony")
	for _n: int in 80:
		await get_tree().process_frame
		if link.screen != null:
			break
	assert_true(link.screen is ScreenCeremony, "the ceremony starts in the lobby")
	assert_false(RankSystem.has_pending_ceremony())
	assert_eq((world.player.look as HumanLook).insignia_rank, 2, "the new badge is on the uniform")


func test_clothes_change_the_player() -> void:
	await spawn_world()
	give_money(0, 5000)
	set_rank(5)
	RankSystem.pending_ceremonies.clear()
	StationOps.wardrobe.changed.emit()
	var before: Color = world.player.look.shirt_color
	assert_eq(StationOps.buy(&"dress_uniform"), &"", "bought")
	assert_true(world.player.look.gold_trim, "dress uniform on the player's own model")
	assert_eq(world.player.model.look, world.player.look)
	assert_true(before != world.player.look.shirt_color or world.player.look.gold_trim)


func test_car_gets_the_upgrades() -> void:
	await spawn_world()
	if get_tree().get_first_node_in_group(FleetBridge.GROUP) != null:
		return  # The real fleet of the vehicles area: test_fleet_bridge.gd.
	var before: float = world.car.tuning.max_speed_kmh
	give_money(60000)
	set_rank(9)
	assert_eq(StationOps.buy(&"garage"), &"", "Buddy's workshop first")
	pass_hours(7.0)
	var car_id: int = StationData.i(StationOps.fleet.get_active()["id"])
	for id: StringName in [&"upg_engine_1", &"upg_engine_2"]:
		assert_eq(StationOps.fleet.buy_upgrade(car_id, id), &"")
		pass_hours(13.0)
	assert_true(world.car.tuning.max_speed_kmh > before * 1.05, "faster after the second engine stage")
	assert_eq(StationOps.fleet.buy_upgrade(car_id, &"siren_hilo"), &"")
	pass_hours(2.0)
	assert_true(world.car.available_tones.has(PoliceCar.SirenTone.HI_LO))
	assert_false(world.car.available_tones.has(PoliceCar.SirenTone.RUMBLER))


func test_hot_spot_is_cleared_once() -> void:
	await spawn_world()
	var spot: StringName = &"hs_0_3"
	world.player.global_position = StationOps.city.get_spot_position(spot) + Vector3(0.0, 0.3, 30.0)
	world.streamer.update_now()
	await frames(4)
	assert_true(link.hot_spots.spawn(spot), "men stand there")
	var men: Array = link.hot_spots.active["men"]
	assert_eq(men.size(), StationData.i(StationOps.city.get_spot(spot)["men"]))
	await frames(2)
	var crime: float = CrimeSystem.get_crime(0)
	link.arrests.step(0.5)
	for man: Suspect in men:
		man.arrested.emit(man)
	link.hot_spots.step()
	assert_true(StationOps.city.is_spot_cleaned(spot), "cleaned")
	assert_near(CrimeSystem.get_crime(0), crime - 5.0, 3.0, "crime went down")
	assert_eq(link.field.boxes.size(), 1, "they left something")
	var box: EvidenceBox = link.field.boxes[0]
	var count: int = CaseFiles.evidence.items.size()
	assert_true(await use(box.item), "into the bag with E")
	assert_eq(CaseFiles.evidence.items.size(), count + 1)
	assert_false(link.hot_spots.spawn(spot) and StationOps.city.clean_spot(spot), "only once")


func test_the_academys_folder_opens_the_officers_tab() -> void:
	await spawn_world()
	var office: ScreenOffice = link.open_screen(&"office") as ScreenOffice
	await get_tree().process_frame
	var button: Button = null
	for candidate: Node in office.find_children("*", "Button", true, false):
		if (candidate as Button).text == tr("OFFICE_ACADEMY"):
			button = candidate as Button
	assert_not_null(button, "the folder lies on the desk")
	button.pressed.emit()
	await get_tree().process_frame
	var tablet: Tablet = get_tree().get_first_node_in_group(Tablet.GROUP) as Tablet
	assert_true(link.screen == null, "he left the desk")
	assert_true(tablet.is_open and tablet.current_tab == TabletModel.TAB_OFFICERS, "the officers tab is open")
	tablet.close()


func _pad(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var event: InputEventJoypadButton = InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		event.pressure = 1.0 if down else 0.0
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await get_tree().process_frame


func test_every_screen_with_the_pad() -> void:
	await spawn_world()
	give_money(1000)
	StationOps.booking.add_arrest({"look_seed": 5, "charges": ["theft"]})
	StationOps.booking.load_in_car(1)
	StationOps.booking.deliver_car()
	for id: StringName in StationTerminals.POINTS:
		assert_not_null(link.open_screen(id), str(id))
		await get_tree().process_frame
		await get_tree().process_frame
		var first: Control = get_viewport().gui_get_focus_owner()
		assert_not_null(first, "%s: something is chosen when it opens" % id)
		var seen: Dictionary[Control, bool] = {first: true}
		for button: JoyButton in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_UP]:
			await _pad(button)
			var now: Control = get_viewport().gui_get_focus_owner()
			assert_not_null(now, "%s: the choice is never lost" % id)
			if now != null:
				seen[now] = true
		if link.screen.find_children("*", "Button", true, false).filter(func(node: Node) -> bool: return (node as Button).is_visible_in_tree() and not (node as Button).disabled).size() > 1:
			assert_true(seen.size() > 1, "%s: the arrows move the choice" % id)
		await _pad(JOY_BUTTON_B)
		assert_true(link.screen == null, "%s: B closes it" % id)
		if link.screen != null:
			link.screen.close()
		await get_tree().process_frame


## Every call that docs/handoff/station_mgmt.md shows to the mission authors.
func test_what_the_mission_authors_call() -> void:
	await spawn_world()
	assert_true(CaseFiles.add_evidence(&"ledger", {"district": 1, "quality": 80, "place_key": "DISTRICT_OLD_MARKET"}) != "", "evidence")
	var at: Vector3 = world.player.global_position + Vector3(0.0, 0.0, 6.0)
	var man: StationPerson = link.field.add_witness(at, 0, 77, {"color": 2, "plate": "4KTM518"}, at, {"force_talk": true, "stay_s": 600.0})
	assert_not_null(man, "a witness on the street")
	var box: EvidenceBox = link.field.drop_box(at + Vector3(1.0, 0.0, 0.0), &"weapon", 0)
	assert_not_null(box, "evidence on the ground")
	assert_true(StationOps.inbox.post(&"graves", "MSG_ACADEMY_OPEN", "MSG_ACADEMY_OPEN_BODY") > 0, "a message")
	var cameras: Array[StringName] = CameraSystem.grant_mission_cameras(&"m_2_2")
	assert_true(not cameras.is_empty() and CameraSystem.is_working(cameras[0]), "the camera of the diner")
	var entries: Array[Dictionary] = [{"kind": &"car", "plate": "4KTM518", "lane": 0, "stop_s": 12.0}]
	var now_h: float = StationData.now_hours()
	CameraSystem.recorder.plant_scene(&"diner_van", cameras[0], now_h - 1.0, entries, "MSG_ACADEMY_OPEN", true)
	var seen: Array[StringName] = []
	CameraSystem.recorder.scene_seen.connect(func(scene_id: StringName, _camera_id: StringName) -> void: seen.append(scene_id))
	for second: int in 30:
		CameraSystem.recorder.look_at_moment(cameras[0], now_h - 1.0 + float(second) / 120.0)
	assert_true(seen.has(&"diner_van"), "the van is on the recording")
	var outcomes: Array[StringName] = []
	CaseFiles.interrogation_finished.connect(func(_id: StringName, outcome: StringName) -> void: outcomes.append(outcome), CONNECT_ONE_SHOT)
	var talk: Interrogation = CaseFiles.request_interrogation(&"my_man", {"case": "baron", "temper": "tough", "pressure": 20, "trust": 10,
		"name_key": "INT_EDDIE_NAME", "role_key": "INT_EDDIE_ROLE", "hello_key": "INT_EDDIE_HELLO", "confess_key": "INT_EDDIE_CONFESS",
		"coop_key": "INT_EDDIE_COOP", "lead_key": "INT_EDDIE_LEAD", "lead_spot": "", "deal": false, "right_hand": false,
		"statements": [{"id": "s1", "text_key": "INT_EDDIE_SAYS_1", "against": ["clip", "ledger"]}]})
	assert_not_null(talk, "an interrogation of the mission's own man")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(link.screen is ScreenInterrogation, "its screen opened")
	for _n: int in 40:
		if talk.is_over():
			break
		talk.act(Interrogation.ACT_PUSH)
	assert_eq(outcomes.size(), 1, "the mission hears the end")
	link.screen.close()
