extends StationWorldCase
## Play-throughs of the station game with the real keys in the real world (each takes some seconds, so they live here):
## a man from the street to court, evidence to an arrest warrant, a week of money, a purchase, the tablet from end to
## end. Run: godot --headless --fixed-fps 30 --path . -s res://tests/play/run_station.gd


func _wait_focus() -> void:
	for _n: int in 4:
		await get_tree().process_frame


func _focused_text() -> String:
	var button: Button = get_viewport().gui_get_focus_owner() as Button
	return button.text if button != null else ""


## Moves the focus with the arrow keys until [param wanted] has it.
func _walk_to(wanted: Control) -> bool:
	for key: Key in [KEY_DOWN, KEY_UP]:
		for _n: int in 40:
			if get_viewport().gui_get_focus_owner() == wanted:
				return true
			var before: Control = get_viewport().gui_get_focus_owner()
			await press_key(key)
			if get_viewport().gui_get_focus_owner() == before:
				break
	return get_viewport().gui_get_focus_owner() == wanted


func _hold_interact(down: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = KEY_E
	event.physical_keycode = KEY_E
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await get_tree().process_frame


func test_from_the_handcuffs_to_the_prosecutor() -> void:
	await spawn_world()
	var id: int = StationOps.booking.add_arrest({"look_seed": 77, "charges": ["burglary"], "items": ["stolen_watch", "wallet"], "district": 0})
	StationOps.booking.load_in_car(id)
	StationOps.booking.deliver_car()
	assert_true(await use(link.terminals.points[&"booking"]), "E at the desk")
	var desk: ScreenBooking = link.screen as ScreenBooking
	assert_not_null(desk, "the booking desk is open")
	desk.gauge.value = (desk.gauge.good_from + desk.gauge.good_to) * 0.5
	await _hold_interact(true)
	await _hold_interact(false)
	assert_eq(desk.step, ScreenBooking.STEP_PRINTS, "E takes the photo")
	assert_true(desk.photo_quality > 0.7, "a sharp one: %.2f" % desk.photo_quality)
	for hand: int in 2:
		await _wait_focus()
		await _hold_interact(true)
		desk.gauge.value = 0.77
		await _hold_interact(false)
	await _wait_focus()
	assert_eq(desk.step, ScreenBooking.STEP_ITEMS, "both hands on paper")
	assert_true(desk.prints_quality > 0.7, "good prints: %.2f" % desk.prints_quality)
	await press_key(KEY_ENTER)
	assert_eq(desk.tagged.size(), 1, "Enter keeps the first thing as evidence")
	for _n: int in 6:
		if desk.step == ScreenBooking.STEP_CHARGE:
			break
		await press_key(KEY_DOWN)
		if _focused_text() == tr("BOOKING_NEXT"):
			await press_key(KEY_ENTER)
			await _wait_focus()
	assert_eq(desk.step, ScreenBooking.STEP_CHARGE, "on to the charge")
	var right: Button = null
	for node: Node in desk._panel.get_children():
		if node is Button and str(node.get_meta(&"charge", "")) == "burglary":
			right = node as Button
	assert_true(await _walk_to(right), "the arrows reach the right charge")
	await press_key(KEY_ENTER)
	assert_eq(desk.step, ScreenBooking.STEP_DONE, "stamped")
	await _wait_focus()
	await press_key(KEY_ESCAPE)
	assert_true(link.screen == null, "Esc stands up")
	var record: Dictionary = StationOps.booking.get_record(id)
	assert_eq(str(record["stage"]), String(BookingOffice.STAGE_CELL), "he sits in a cell")
	link.people.refresh()
	assert_true(link.people.prisoners.size() == 1, "and one sees him there")
	pass_hours(26.0)
	record = StationOps.booking.get_record(id)
	assert_true(str(record["stage"]) in [String(BookingOffice.STAGE_CHARGED), String(BookingOffice.STAGE_BAIL)], "Davies decided the next day: %s" % record["stage"])
	assert_eq(str(record["stage"]), String(BookingOffice.STAGE_CHARGED), "a good file: charged")
	var heard: bool = false
	for message: Dictionary in StationOps.inbox.messages:
		heard = heard or str(message["from"]) == "davies"
	assert_true(heard, "with a message from the prosecutor")


func test_evidence_to_the_warrant() -> void:
	await spawn_world([&"m_0_1", &"m_0_2", &"m_0_3", &"m_0_4", &"m_1_1", &"m_1_2", &"m_1_3"])
	var before: int = CaseFiles.get_case_strength(&"snake")
	assert_true(before > 0 and before < 80, "a case at its start: %d" % before)
	assert_true(await use(link.terminals.points[&"board"]), "E at the board")
	assert_true(link.screen is ScreenBoard, "the board of the wall")
	await press_key(KEY_ESCAPE)
	for mission: StringName in [&"m_1_4", &"m_1_5", &"m_1_6", &"m_1_7", &"m_1_8", &"m_1_9"]:
		complete(mission)
	var solved: int = 0
	for link_data: Dictionary in CaseFiles.board.get_links(&"snake"):
		var result: Dictionary = CaseFiles.link_cards(&"snake", StringName(str(link_data["a"])), StringName(str(link_data["b"])), StringName(str(link_data["answer"])))
		solved += 1 if result["result"] == CaseBoard.RESULT_LINKED else 0
	assert_true(solved >= 3, "red threads: %d" % solved)
	for def: StringName in [&"fingerprint", &"shell", &"testimony", &"photo", &"stolen_goods"]:
		CaseFiles.add_evidence(def, {"case": "snake"})
	assert_true(CaseFiles.get_case_strength(&"snake") >= 80, "eighty is a warrant: %d" % CaseFiles.get_case_strength(&"snake"))
	assert_true(CaseFiles.board.has_warrant(&"snake", &"arrest"), "Davies signed the arrest warrant")


func test_a_week_of_money() -> void:
	await spawn_world()
	set_rank(5)
	fill_roster(3)
	var station: int = EconomySystem.station_funds
	var personal: int = EconomySystem.personal_funds
	TimeWeather.set_hour(12.0)
	pass_hours(24.0 * 7.0)
	var wages: int = 3 * 100 * 7
	var budget: int = 500 * 5
	assert_near(float(EconomySystem.station_funds - station), float(budget - wages), 1.0, "budget %d minus wages %d" % [budget, wages])
	assert_eq(EconomySystem.personal_funds - personal, 500 + 150 * 5, "one salary")
	var report: Dictionary = StationOps.ledger.make_report(1, 7)
	assert_false(report.is_empty(), "the weekly report lies in the messages and in the office")
	assert_eq(StationData.i(report["income"].get("weekly_budget", 0)), budget, "the city's part")
	fill_roster(40)
	pass_hours(24.0 * 5.0)
	assert_true(EconomySystem.station_funds < 0, "a station that spends too much is in debt")
	assert_true(StationOps.buy(&"taser") != &"", "and buys nothing")
	assert_true(StationOps.mood.value < 65, "the men feel it")
	OfficerForce.shared().reset_state()


func test_buying_at_the_counter_with_the_keys() -> void:
	await spawn_world()
	give_money(3000)
	EconomySystem.owned_items[&"armory"] = 1
	set_rank(3)
	assert_true(await use(link.terminals.points[&"armory"]), "E at the counter")
	await _wait_focus()
	var button: Button = null
	for node: Node in link.screen.find_children("*", "ShopList", true, false):
		button = (node as ShopList).find_button(&"taser")
		if button != null:
			break
	assert_not_null(button, "the taser is on the counter")
	assert_true(await _walk_to(button), "the arrows reach it")
	var before: int = EconomySystem.station_funds
	await press_key(KEY_ENTER)
	assert_true(link.screen.has_overlay(), "a question before the money goes")
	assert_eq(EconomySystem.station_funds, before)
	await _wait_focus()
	await press_key(KEY_ENTER)
	assert_true(EconomySystem.owns(&"taser"), "bought")
	assert_eq(EconomySystem.station_funds, before - 600, "for its price")
	assert_true(link.screen.has_overlay(), "the receipt")
	await press_key(KEY_ENTER)
	await press_key(KEY_ESCAPE)
	assert_true(link.screen == null)


func test_the_tablet_from_end_to_end() -> void:
	await spawn_world()
	give_money(2000)
	EconomySystem.owned_items[&"armory"] = 1
	var tablet: Tablet = get_tree().get_first_node_in_group(Tablet.GROUP) as Tablet
	await press_key(KEY_TAB)
	assert_true(tablet.is_open, "Tab opens it")
	var seen: Dictionary[StringName, bool] = {}
	for _n: int in TabletModel.TAB_IDS.size():
		seen[tablet.current_tab] = true
		await press_key(KEY_PAGEDOWN)
	assert_eq(seen.size(), TabletModel.TAB_IDS.size(), "Page Down goes through every tab")
	tablet.show_tab(TabletModel.TAB_SHOP)
	await _wait_focus()
	var list: ShopList = (tablet.get_tab(TabletModel.TAB_SHOP) as TabShop)._list
	set_rank(2)
	tablet.get_tab(TabletModel.TAB_SHOP).refresh()
	await _wait_focus()
	list = (tablet.get_tab(TabletModel.TAB_SHOP) as TabShop)._list
	list.find_button(&"pepper_spray").grab_focus()
	await press_key(KEY_ENTER)
	assert_true(TabletPopup.is_showing(), "a question")
	await press_key(KEY_ESCAPE)
	assert_false(TabletPopup.is_showing(), "Esc says no")
	assert_true(tablet.is_open, "and the tablet stays")
	assert_false(EconomySystem.owns(&"pepper_spray"))
	list.find_button(&"pepper_spray").grab_focus()
	await press_key(KEY_ENTER)
	await _wait_focus()
	await press_key(KEY_ENTER)
	assert_true(EconomySystem.owns(&"pepper_spray"), "Enter twice buys")
	StationOps.inbox.post(&"davies", "MSG_WARRANT_PHONE", "MSG_WARRANT_PHONE_BODY", {"boss": "BOSS_NICK_SNAKE"})
	tablet.show_tab(TabletModel.TAB_MESSAGES)
	await _wait_focus()
	assert_eq(StationOps.inbox.get_unread_count(), StationOps.inbox.messages.size() - 1, "the letter on the screen is read")
	tablet.show_tab(TabletModel.TAB_SETTINGS)
	await _wait_focus()
	await press_key(KEY_ENTER)
	assert_true(tablet.has_overlay(), "the settings of the game over it")
	await _wait_focus()
	await press_key(KEY_ESCAPE)
	await _wait_focus()
	assert_false(tablet.has_overlay(), "Esc comes back")
	assert_true(tablet.is_open, "to the tablet")
	await press_key(KEY_TAB)
	assert_false(tablet.is_open)


func _hold_key(key: Key, down: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## Shift and W on the street until he only jogs, a rest, and he runs again (partE 3.5).
func test_running_out_of_breath_with_the_keys() -> void:
	await spawn_world()
	# In the middle of the road, along its longest free way.
	world.player.global_position = Vector3(1486.0, 0.3, 1873.0)
	world.streamer.update_now()
	await frames(10)
	world.player.input_enabled = true
	var longest: float = 0.0
	for side: int in 16:
		var yaw: float = TAU * float(side) / 16.0
		var eye: Vector3 = world.player.global_position + Vector3.UP * 0.4
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eye, eye + Vector3.FORWARD.rotated(Vector3.UP, yaw) * 150.0, 0xFFFFFFFF, [world.player.get_rid()])
		var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(query)
		var free: float = 150.0 if hit.is_empty() else eye.distance_to(hit["position"])
		if free > longest:
			longest = free
			world.player.set_facing_yaw(yaw)
			world.player.set_view(yaw, -0.1)
	var body: PlayerCondition = link.get_node(^"PlayerCondition")
	var from: Vector3 = world.player.global_position
	_hold_key(KEY_W, true)
	_hold_key(KEY_SHIFT, true)
	var fastest: float = 0.0
	var ticks: int = 0
	while not body.tired and ticks < 30 * 40:
		await frames(1)
		fastest = maxf(fastest, world.player.velocity.length())
		ticks += 1
	assert_true(body.tired, "the sprint ends (after %d ticks, %.0f m of %.0f)" % [ticks, from.distance_to(world.player.global_position), longest])
	assert_true(fastest > 5.5, "he did sprint: %.1f m/s" % fastest)
	await frames(30)
	assert_true(world.player.velocity.length() < 4.2, "with the keys still down he only jogs: %.1f" % world.player.velocity.length())
	_hold_key(KEY_SHIFT, false)
	_hold_key(KEY_W, false)
	await frames(30 * 4)
	assert_false(body.tired, "after a rest he may run again")
