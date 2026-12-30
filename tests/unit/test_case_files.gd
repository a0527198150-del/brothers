extends StationTestCase
## CaseFiles: story evidence adds up to 80 in every chapter, warrants, the lab (city and station), threads on the
## board, interrogations (rules of partE §5.6), witnesses by trust, spies, Jimmy, plates, tails, booking to court.

const CHAPTER_LAST: Array[int] = [9, 9, 9, 9, 9]


func _add(def_id: StringName, points: int, case_id: String = "snake") -> Dictionary:
	return CaseFiles.evidence.get_item(CaseFiles.add_evidence(def_id, {"case": case_id, "points": points}))


func test_story_missions_alone_bring_every_case_to_80() -> void:
	for chapter: int in range(1, 6):
		var case_id: StringName = CaseBoard.CASES[chapter - 1]
		for n: int in range(1, CHAPTER_LAST[chapter - 1] + 1):
			assert_false(CaseFiles.board.has_warrant(case_id, &"arrest"), "no arrest warrant before the end of chapter %d" % chapter)
			complete(StringName("m_%d_%d" % [chapter, n]))
		assert_eq(CaseFiles.get_case_strength(case_id), 80, "case of chapter %d" % chapter)
		assert_true(CaseFiles.board.has_warrant(case_id, &"arrest"))
		assert_eq(CaseFiles.board.get_closed_escapes(case_id), 0)


func test_warrant_message_and_sealed_bonus() -> void:
	var before: int = EconomySystem.station_funds
	var xp: int = RankSystem.xp
	_add(&"ledger", 50)
	assert_true(CaseFiles.board.has_warrant(&"snake", &"search"))
	assert_true(StationOps.inbox.messages.any(func(m: Dictionary) -> bool: return str(m["subject_key"]) == "MSG_WARRANT_SEARCH"))
	_add(&"ledger", 50)
	assert_true(CaseFiles.board.has_warrant(&"snake", &"sealed"))
	assert_eq(EconomySystem.station_funds, before + 5000)
	assert_eq(RankSystem.xp, xp + 500)
	assert_eq(CaseFiles.board.get_closed_escapes(&"snake"), 4, "every 5 points above 80")
	_add(&"ledger", 20)
	assert_eq(EconomySystem.station_funds, before + 5000, "once")


func test_city_lab_takes_a_day_station_lab_four_minutes() -> void:
	var id: String = CaseFiles.add_evidence(&"fingerprint", {"case": "snake"})
	assert_eq(CaseFiles.get_case_strength(&"snake"), 0, "not verified yet")
	assert_near(CaseFiles.lab.get_test_hours(CaseFiles.evidence.get_item(id)), 24.0, 0.01)
	assert_true(CaseFiles.lab.start_test(id))
	pass_hours(23.0)
	assert_eq(str(CaseFiles.evidence.get_item(id)["lab"]), "working")
	pass_hours(2.0)
	assert_eq(str(CaseFiles.evidence.get_item(id)["lab"]), "match")
	assert_eq(CaseFiles.get_case_strength(&"snake"), 6, "a lab match is worth 6")
	complete(&"m_0_4")
	set_rank(11)
	give_money(200000)
	assert_eq(StationOps.buy(&"forensic_lab_room"), &"")
	pass_hours(25.0)
	assert_true(CaseFiles.lab.has_station_lab())
	assert_eq(CaseFiles.lab.get_slots(), 2, "two tests with the detectives")
	var second: String = CaseFiles.add_evidence(&"fingerprint", {"case": "snake"})
	assert_near(StationData.real_seconds(CaseFiles.lab.get_test_hours(CaseFiles.evidence.get_item(second))), 240.0, 0.5, "4 real minutes")
	var poor: String = CaseFiles.add_evidence(&"shell", {"case": "snake", "quality": 20})
	CaseFiles.lab.start_test(second)
	CaseFiles.lab.start_test(poor)
	pass_hours(4.0)
	assert_eq(str(CaseFiles.evidence.get_item(poor)["lab"]), "no_match", "a smudged sample matches nothing")


func test_red_threads_open_leads_and_give_hints() -> void:
	complete(&"m_0_2")
	assert_true(CaseFiles.board.find_link(&"snake", &"eddie", &"boss").is_empty())
	for n: int in 3:
		var wrong: Dictionary = CaseFiles.link_cards(&"snake", &"eddie", &"warehouse", &"owns")
		assert_eq(wrong["result"], CaseBoard.RESULT_WRONG)
		assert_eq(bool(wrong["hint"]), n == 2, "a hint after three")
	assert_eq(str(CaseFiles.board.get_hint(&"snake", &"eddie").get("id", "")), "warehouse")
	var before: int = CaseFiles.get_case_strength(&"snake")
	var right: Dictionary = CaseFiles.link_cards(&"snake", &"warehouse", &"eddie", &"manages")
	assert_eq(right["result"], CaseBoard.RESULT_LINKED, "in any direction")
	assert_eq(CaseFiles.get_case_strength(&"snake"), before + 2)
	assert_true(StationOps.city.known_spots.has(&"hs_0_1"), "the lead is on the map")
	assert_eq(CaseFiles.link_cards(&"snake", &"eddie", &"warehouse", &"manages")["result"], CaseBoard.RESULT_DONE)


func test_every_board_link_has_its_answer_and_texts() -> void:
	var boards: Dictionary = StationData.read(CaseBoard.DATA_PATH)["boards"]
	for case_id: Variant in boards:
		for row: Variant in (boards[case_id] as Dictionary)["links"]:
			var link: Dictionary = row
			assert_true((link["options"] as Array).has(link["answer"]) and (link["options"] as Array).size() >= 3)
			assert_true(tr(str(link["rafi_key"])) != str(link["rafi_key"]))
			if str(link["lead_spot"]) != "":
				assert_false(StationOps.city.get_spot(StringName(str(link["lead_spot"]))).is_empty(), str(link["lead_spot"]))


func test_interrogation_rules() -> void:
	var talk: Interrogation = Interrogation.create(&"marcus")
	assert_eq(talk.patience, 10)
	var trust: float = talk.trust
	var pressure: float = talk.pressure
	talk.act(Interrogation.ACT_FRIENDLY)
	assert_near(talk.trust, trust + 15.0, 0.01)
	assert_near(talk.pressure, pressure - 5.0, 0.01)
	pressure = talk.pressure
	talk.act(Interrogation.ACT_SILENCE)
	assert_eq(talk.patience, 9, "silence costs no turn")
	assert_near(talk.pressure, pressure + 5.0, 0.01)
	var small: Dictionary = _add(&"keys", 2, "baron")
	pressure = talk.pressure
	trust = talk.trust
	talk.show_evidence(small)
	assert_near(talk.pressure, pressure - 5.0, 0.01, "not about him")
	assert_near(talk.trust, trust - 5.0, 0.01)
	pressure = talk.pressure
	assert_true(talk.contradict("s1", _add(&"clip", 2)), "a camera clip against 'I was at home'")
	assert_near(talk.pressure, pressure + 35.0, 0.01)
	trust = talk.trust
	assert_false(talk.contradict("s2", _add(&"keys", 2)))
	assert_near(talk.trust, trust - 10.0, 0.01)


func test_confession_needs_pressure_and_strong_evidence() -> void:
	var outcomes: Array[StringName] = []
	CaseFiles.interrogation_finished.connect(func(_id: StringName, outcome: StringName) -> void: outcomes.append(outcome), CONNECT_ONE_SHOT)
	var talk: Interrogation = CaseFiles.request_interrogation(&"marcus")
	talk.pressure = 75.0
	talk.act(Interrogation.ACT_PUSH)
	assert_false(talk.is_over(), "95 pressure, but nothing on the table")
	talk.show_evidence(_add(&"ledger", 12))
	assert_eq(talk.outcome, Interrogation.OUTCOME_CONFESSION)
	assert_eq(outcomes, [Interrogation.OUTCOME_CONFESSION] as Array[StringName])
	assert_eq(CaseFiles.get_case_strength(&"snake"), 12 + 20, "the right hand's confession is worth 20")
	assert_eq(CaseFiles.get_interrogation_block(&"marcus"), &"done")


func test_lawyer_after_ten_turns_and_again_tomorrow() -> void:
	var talk: Interrogation = CaseFiles.request_interrogation(&"malone")
	var turns: int = 0
	while not talk.is_over() and turns < 30:
		talk.contradict("s1", _add(&"keys", 2, "baron"))
		turns += 1
	assert_eq(talk.outcome, Interrogation.OUTCOME_LAWYER)
	assert_eq(turns, 10)
	assert_eq(CaseFiles.get_interrogation_block(&"malone"), &"tomorrow")
	pass_hours(24.0)
	assert_eq(CaseFiles.get_interrogation_block(&"malone"), &"")
	set_rank(12)
	assert_eq(Interrogation.create(&"malone").patience, 11, "one more turn from rank 12")


func test_deal_needs_trust_and_davies() -> void:
	var talk: Interrogation = Interrogation.create(&"stone")
	talk.trust = 60.0
	talk.act(Interrogation.ACT_DEAL)
	assert_false(talk.is_over(), "Davies did not approve")
	talk.deal_allowed = true
	talk.act(Interrogation.ACT_DEAL)
	assert_eq(talk.outcome, Interrogation.OUTCOME_DEAL)


func test_every_suspect_can_be_broken_and_has_his_lines() -> void:
	var data: Dictionary = StationData.read(Interrogation.DATA_PATH)
	for id: Variant in data["suspects"]:
		var row: Dictionary = data["suspects"][id]
		for key: String in ["name_key", "role_key", "hello_key", "confess_key", "coop_key", "lead_key"]:
			assert_true(tr(str(row[key])) != str(row[key]), "%s of %s" % [key, id])
		for statement: Variant in row["statements"]:
			assert_false(((statement as Dictionary)["against"] as Array).is_empty())
		if str(row["lead_spot"]) != "":
			assert_false(StationOps.city.get_spot(StringName(str(row["lead_spot"]))).is_empty())
	# The story evidence of his own chapter is enough: no suspect needs side missions.
	for chapter: int in range(1, 6):
		for n: int in range(1, 10):
			complete(StringName("m_%d_%d" % [chapter, n]))
	for id: Variant in data["suspects"]:
		var talk: Interrogation = Interrogation.create(StringName(str(id)))
		for item: Dictionary in CaseFiles.evidence.items:
			for statement: Dictionary in talk.statements:
				if not talk.is_over() and not bool(statement["broken"]) and talk._contradicts(item, statement):
					talk.contradict(str(statement["id"]), item)
		for item: Dictionary in CaseFiles.evidence.items:
			if not talk.is_over() and talk.is_related(item):
				talk.show_evidence(item)
		assert_eq(talk.outcome, Interrogation.OUTCOME_CONFESSION, "%s breaks (pressure %d, turns left %d)" % [id, roundi(talk.pressure), talk.patience])


func test_witnesses_talk_by_trust() -> void:
	var useful: Array[int] = [0, 0, 0]
	for index: int in 3:
		CrimeSystem.set_crime(0, 60.0)
		CrimeSystem.trust[0] = [10.0, 45.0, 90.0][index]
		for n: int in 40:
			var talk: WitnessTalk = WitnessTalk.create(0, n * 977 + 13, {}, false, false)
			for question: StringName in talk.get_questions():
				var answer: String = talk.ask(question)
				assert_false(answer.contains("{") or answer.contains("WITNESS_"), answer)
			if talk.get_points() > 0:
				useful[index] += 1
	assert_true(useful[0] < useful[1] and useful[1] < useful[2], "more trust, more words: %s" % str(useful))
	assert_true(useful[0] <= 8 and useful[2] == 40, str(useful))


func test_a_frightened_witness_waits_somewhere_else() -> void:
	CrimeSystem.trust[0] = 45.0
	var talk: WitnessTalk = null
	for n: int in 60:
		talk = CaseFiles.request_witness_talk(0, n * 31, {}, true)
		if talk.scared:
			break
	assert_true(talk.scared)
	talk.ask(&"what")
	assert_true(talk.is_done())
	assert_eq(CaseFiles.finish_witness_talk(talk), "")
	assert_eq(CaseFiles.meetings.size(), 1)
	var again: WitnessTalk = CaseFiles.request_witness_talk(0, talk.look_seed, {}, false, true)
	assert_false(again.scared)
	again.ask(&"who")
	assert_true(CaseFiles.finish_witness_talk(again) != "", "a testimony")


func test_booking_makes_the_verdict() -> void:
	var good: int = StationOps.booking.add_arrest({"call": "shoplifting", "look_seed": 5, "items": ["stolen_watch", "comb"], "clean": true})
	var bad: int = StationOps.booking.add_arrest({"call": "shoplifting", "look_seed": 6, "items": ["stolen_watch", "comb"], "clean": false})
	StationOps.booking.load_in_car(good)
	assert_true(StationOps.booking.send_unit(bad) >= 30.0)
	assert_eq(StationOps.booking.deliver_car(), [good] as Array[int])
	pass_hours(1.0)
	assert_eq(str(StationOps.booking.get_record(bad)["stage"]), "desk", "the unit arrived within 90 seconds")
	var options: Array[String] = StationOps.booking.get_charge_options(StationOps.booking.get_record(good))
	assert_true(options.has("theft") and options.size() == 5)
	var result: Dictionary = StationOps.booking.book(good, {"photo": 0.9, "prints": 0.9, "tagged": ["stolen_watch"], "charge": "theft"}, 4)
	assert_false(bool(result["refused"]))
	assert_eq(int(result["score"]), 20 + 20 + 12 + 6 + 10 + 10)
	result = StationOps.booking.book(bad, {"photo": 0.1, "prints": 0.2, "tagged": ["comb"], "charge": "smuggling"}, 4)
	assert_true(bool(result["refused"]))
	assert_eq(StationOps.booking.get_in_stage(BookingOffice.STAGE_CELL).size(), 2)
	pass_hours(24.0)
	assert_eq(str(StationOps.booking.get_record(good)["stage"]), "charged")
	assert_eq(str(StationOps.booking.get_record(bad)["stage"]), "bail")
	assert_eq(StationOps.booking.get_in_stage(BookingOffice.STAGE_CELL).size(), 0, "empty after midnight")
	var court: Array = StationOps.inbox.messages.filter(func(m: Dictionary) -> bool: return str(m["subject_key"]) == "MSG_COURT")
	assert_eq(court.size(), 1, "Davies writes once")
	assert_false(StationInbox.get_body_text(court[0]).contains("{"))
	assert_eq(StationOps.stats.get_value(&"charged"), 1)
	assert_eq(StationOps.stats.get_value(&"clean_arrests"), 1)


func test_full_cells_send_a_car_to_the_jail() -> void:
	for n: int in 5:
		var id: int = StationOps.booking.add_arrest({"call": "street_fight", "look_seed": n})
		StationOps.booking.load_in_car(id)
		StationOps.booking.deliver_car()
		StationOps.booking.auto_book(id, StationOps.rooms.get_cell_capacity())
	assert_eq(StationOps.booking.get_in_stage(BookingOffice.STAGE_CELL).size(), 4)
	assert_eq(StationOps.booking.get_in_stage(BookingOffice.STAGE_JAIL).size(), 1)
	assert_eq(StationOps.booking.get_cars_away(), 1)
	assert_true(StationOps.inbox.sent.has(&"shalom_jail"))
	pass_hours(3.5)
	assert_eq(StationOps.booking.get_cars_away(), 0)


func test_spies_work_by_day_and_rest_when_seen() -> void:
	complete(&"m_1_3")
	assert_true(CaseFiles.spies.is_recruited(&"noam"))
	CaseFiles.spies.set_seed(3)
	TimeWeather.set_hour(21.0)
	assert_eq(CaseFiles.spies.get_task_block(&"noam", &"observe", 0), SpyNetwork.BLOCK_NIGHT, "never at night")
	TimeWeather.set_hour(9.0)
	assert_eq(CaseFiles.spies.get_task_block(&"eli", &"observe", 0), SpyNetwork.BLOCK_NOT_RECRUITED)
	assert_eq(CaseFiles.spies.get_task_block(&"noam", &"observe", 1), SpyNetwork.BLOCK_DISTRICT)
	assert_true(CaseFiles.spies.start_task(&"noam", &"map", 0))
	assert_eq(CaseFiles.spies.get_task_block(&"noam", &"observe", 0), SpyNetwork.BLOCK_BUSY)
	pass_hours(6.0)
	assert_near(float(CaseFiles.spies.get_boy(&"noam")["cover"]), 10.0, 0.1)
	CaseFiles.spies.get_boy(&"noam")["cover"] = 65.0
	TimeWeather.set_hour(9.0)
	CaseFiles.spies.get_boy(&"noam")["today"] = 0
	CaseFiles.spies.start_task(&"noam", &"observe", 0)
	pass_hours(5.0)
	assert_eq(CaseFiles.spies.get_task_block(&"noam", &"observe", 0), SpyNetwork.BLOCK_RESTING, "seen too often")
	pass_hours(48.0)
	assert_false(bool(CaseFiles.spies.get_boy(&"noam")["resting"]))


func test_morning_report_has_one_to_three_full_lines() -> void:
	for mission: StringName in [&"m_1_3", &"spy_2", &"spy_3", &"spy_4", &"spy_5", &"spy_6", &"spy_7", &"spy_8"]:
		complete(mission)
	GameState.set_chapter(5)
	assert_eq(CaseFiles.spies.boys.size(), 8)
	var kinds: Dictionary = {}
	for n: int in 12:
		TimeWeather.set_fog(n % 3 == 1, true)
		TimeWeather.set_rain(n % 3 == 2, true)
		var lines: Array[Dictionary] = CaseFiles.spies.make_report(100 + n)
		assert_true(lines.size() >= 1 and lines.size() <= 3)
		for line: Dictionary in lines:
			kinds[line["kind"]] = true
			var text: String = tr(str(line["key"])).format(StationInbox._translate_args(line["args"] as Dictionary))
			assert_false(text.contains("{"), text)
	assert_true(kinds.size() >= 4, "different things: %s" % str(kinds.keys()))
	assert_eq(CaseFiles.spies.make_report(111).size(), 0, "once a day")


func test_jimmy_sells_at_night_and_pays_back_a_lie() -> void:
	give_money(0, 3000)
	TimeWeather.set_hour(12.0)
	assert_eq(CaseFiles.informant.get_block(&"small"), &"not_there")
	TimeWeather.set_hour(22.0)
	TimeWeather.set_rain(true, true)
	assert_eq(CaseFiles.informant.get_block(&"small"), &"not_there", "not in the rain")
	TimeWeather.set_rain(false, true)
	CaseFiles.informant.set_seed(1)
	var truths: int = 0
	for n: int in 60:
		CaseFiles.informant.tips.clear()
		CaseFiles.informant.owes_favour = false
		give_money(0, 100)
		if bool(CaseFiles.informant.buy(&"small", 0)["true"]):
			truths += 1
	assert_true(truths >= 38 and truths <= 57, "about 80%% true: %d of 60" % truths)
	var money: int = EconomySystem.personal_funds
	var tip: Dictionary = {"offer": "small", "true": false, "spot": "hs_0_1", "plate": "", "case": "", "price": 100, "day": 1, "checked": false}
	assert_false(CaseFiles.informant.check_tip(tip))
	assert_eq(EconomySystem.personal_funds, money + 100, "the money comes back")
	assert_eq(CaseFiles.informant.get_price(&"big"), 0, "and he owes one")


func test_plates_answer_the_same_every_time() -> void:
	var first: Dictionary = CaseFiles.plates.look_up("3KLM482")
	var second: Dictionary = CaseFiles.plates.look_up("3KLM482")
	assert_eq(first["owner_first"], second["owner_first"])
	assert_eq(str(first["status"]), "clean")
	CaseFiles.plates.report_stolen("3KLM482")
	assert_eq(str(CaseFiles.plates.look_up("3KLM482")["status"]), "stolen")
	CameraSystem.add_wanted_plate("3KLM482")
	assert_eq(str(CaseFiles.plates.look_up("3KLM482")["status"]), "wanted")
	assert_false(PlateRegistry.get_answer_text(first).contains("{"))
	assert_near(PlateRegistry.get_answer_seconds(false), 3.0, 0.01)


func test_tail_meter() -> void:
	var tail: TailMeter = TailMeter.new()
	var seen: Array[StringName] = []
	tail.noticed.connect(func() -> void: seen.append(&"noticed"))
	tail.failed.connect(func(reason: StringName) -> void: seen.append(reason))
	for _n: int in 100:
		tail.update(0.1, 100.0)
	assert_near(tail.suspicion, 0.0, 0.001, "50-150 m is fine")
	for _n: int in 200:
		tail.update(0.1, 15.0)
	assert_eq(seen, [&"noticed", &"exposed"] as Array[StringName], "the second full meter ends it")
	var far: TailMeter = TailMeter.new()
	far.failed.connect(func(reason: StringName) -> void: seen.append(reason))
	for _n: int in 210:
		far.update(0.1, 220.0)
	assert_eq(seen[2], &"lost", "20 seconds above 200 m")
	var quiet: TailMeter = TailMeter.new()
	quiet.stealth_factor = 0.5
	quiet.update(1.0, 15.0)
	var loud: TailMeter = TailMeter.new()
	loud.update(1.0, 15.0)
	assert_near(quiet.suspicion, loud.suspicion * 0.5, 0.001, "an unmarked car")


func test_save_and_load() -> void:
	complete(&"m_1_3")
	complete(&"m_0_2")
	CaseFiles.link_cards(&"snake", &"eddie", &"warehouse", &"manages")
	var id: String = CaseFiles.add_evidence(&"fingerprint", {"case": "snake"})
	CaseFiles.lab.start_test(id)
	CaseFiles.request_interrogation(&"eddie").act(Interrogation.ACT_FRIENDLY)
	var saved: Dictionary = through_json(CaseFiles.get_save_state())
	CaseFiles.reset_state()
	assert_eq(CaseFiles.evidence.items.size(), 0)
	CaseFiles.apply_save_state(saved)
	assert_eq(str(through_json(CaseFiles.get_save_state())), str(saved))
	assert_true(CaseFiles.board.is_solved(&"snake", 0))
	pass_hours(25.0)
	assert_eq(str(CaseFiles.evidence.get_item(id)["lab"]), "match", "the lab went on after loading")
