extends TestCase
## What MissionBuilder understands and how MissionManager plays it without a world: defaults by id, hours and weekdays,
## "rest until morning", unlock rules (chapter, trust 40 / 60, after a mission), choices, jumps, a failure that goes on
## as a harder step, conditions, timers, flags that come true on a later day.

const FIXTURE: StringName = &"m_9_1"

var _flags: Dictionary = {}
var _day: int = 1
var _hour: float = 10.0
var _trust: Array[float] = []


class Plain:
	extends MissionScript
	var build: Callable = Callable()

	func define(b: MissionBuilder) -> MissionData:
		build.call(b)
		return b.done()


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_day = TimeWeather.day
	_hour = TimeWeather.hour
	_trust = CrimeSystem.trust.duplicate()
	RadioSystem.set_process(false)
	MissionManager.set_process(false)
	RadioSystem.reset()
	MissionManager.reset()


func after_each() -> void:
	MissionManager.reset()
	MissionManager.reload_missions()
	RadioSystem.reset()
	GameState.flags = _flags
	TimeWeather.day = _day
	TimeWeather.set_hour(_hour)
	for i: int in _trust.size():
		CrimeSystem.trust[i] = _trust[i]
	RadioSystem.set_process(true)
	MissionManager.set_process(true)


## Builds a mission from a function: func(b: MissionBuilder) -> void.
func _make(id: StringName, build: Callable) -> MissionData:
	var script: Plain = Plain.new()
	script.id = id
	script.build = build
	var data: MissionData = script.define(MissionBuilder.new(id, script))
	data.set_meta(&"script", script)
	MissionManager.put_mission(data)
	return data


func _settle() -> void:
	for i: int in 3:
		RadioSystem.skip_all()
		MissionManager.tick(MissionManager.settings.proximity_check_s + 0.01)


func test_defaults_follow_the_id() -> void:
	assert_eq(MissionBuilder.prefix_of(&"m_1_4"), "MISSION_1_4")
	assert_eq(MissionBuilder.prefix_of(&"s_south_1"), "MISSION_S_SOUTH_1")
	assert_eq(MissionBuilder.prefix_of(&"spy_1"), "MISSION_SPY_1")
	assert_eq(MissionBuilder.prefix_of(&"p_rafi_1"), "MISSION_P_RAFI_1")
	assert_eq(MissionBuilder.short_of(&"m_1_4"), "m14")
	var data: MissionData = MissionManager.load_mission(&"m_1_2")
	assert_eq(data.requires, [&"m_1_1"] as Array[StringName], "a story mission follows the one before")
	assert_eq(data.unlock_missions, [&"m_1_3"] as Array[StringName], "and opens the next")
	assert_eq(MissionCatalog.next_story_id(&"m_0_4"), &"m_1_1", "over the end of a chapter")


func test_hours_weekday_and_rest() -> void:
	var data: MissionData = MissionManager.load_mission(&"m_1_2")
	assert_eq(MissionSchedule.weekday_of(1), MissionSchedule.SUNDAY, "day 1 is a Sunday")
	assert_near(MissionSchedule.hours_until_open(data, 1, 10.0), 4.0 * 24.0 + 6.0, 0.01, "Thursday at 16:00")
	assert_near(MissionSchedule.hours_until_open(data, 5, 16.5), 0.0, 0.01, "open now")
	assert_near(MissionSchedule.hours_until_open(data, 5, 18.5), 6.0 * 24.0 + 21.5, 0.01, "over for this week")
	var night: MissionData = MissionManager.load_mission(&"m_0_3")
	assert_true(MissionSchedule.is_hour_open(night, 2.0), "night goes over midnight")
	assert_false(MissionSchedule.is_hour_open(night, 12.0), "not at noon")
	_make(FIXTURE, func(b: MissionBuilder) -> void: b.any_time().reward(1, 1).step(&"a").wait(1.0))
	MissionManager.load_mission(FIXTURE).requires.clear()
	MissionManager.available_missions.append(FIXTURE)
	MissionManager.rest_until[FIXTURE] = TimeWeather.day + 1
	assert_true(MissionManager.is_resting(FIXTURE), "rest until tomorrow")
	assert_eq(MissionManager.get_block_reason(FIXTURE), "MISSION_BLOCKED_REST")
	MissionManager.wait_until_open(FIXTURE)
	assert_eq(MissionManager.get_block_reason(FIXTURE), "", "free in the morning")


func test_side_missions_open_with_chapter_and_trust() -> void:
	var by_order: Dictionary = {}
	for order: int in [1, 4, 6]:
		by_order[order] = _make(StringName("s_south_%d" % order), func(b: MissionBuilder) -> void: b.reward(300, 300).step(&"a").wait(1.0))
	CrimeSystem.trust[0] = 20.0
	assert_false(MissionManager.is_unlock_rule_met(by_order[1] as MissionData), "closed before the chapter")
	MissionManager.completed_missions.append(&"m_0_4")
	assert_true(MissionManager.is_unlock_rule_met(by_order[1] as MissionData), "the first three open with the chapter")
	assert_false(MissionManager.is_unlock_rule_met(by_order[4] as MissionData), "the fourth needs trust 40")
	CrimeSystem.trust[0] = 41.0
	assert_true(MissionManager.is_unlock_rule_met(by_order[4] as MissionData), "trust 40")
	assert_false(MissionManager.is_unlock_rule_met(by_order[6] as MissionData), "the sixth needs trust 60")
	CrimeSystem.trust[0] = 61.0
	assert_true(MissionManager.is_unlock_rule_met(by_order[6] as MissionData), "trust 60")
	var spy: MissionData = _make(&"spy_9", func(b: MissionBuilder) -> void: b.reward(1, 1).opens_after(&"m_1_8").step(&"a").wait(1.0))
	assert_false(MissionManager.is_unlock_rule_met(spy), "after 1.8")
	MissionManager.completed_missions.append(&"m_1_8")
	assert_true(MissionManager.is_unlock_rule_met(spy))


func test_a_choice_leads_to_its_step() -> void:
	_make(FIXTURE, func(b: MissionBuilder) -> void:
		b.any_time().reward(1, 1)
		b.step(&"ask").ask(&"rafi").answer(&"left", &"left", 25).answer(&"right", &"right")
		b.step(&"left").wait_for(&"left_done").then(&"last")
		b.step(&"right").wait_for(&"right_done")
		b.step(&"last").wait_for(&"last_done"))
	MissionManager.start_mission(FIXTURE, true)
	_settle()
	assert_true(MissionManager.has_open_choice(), "the panel is open")
	assert_false(MissionManager.answer_choice(&"middle"), "no such answer")
	var before: int = MissionManager.get_current_score()
	assert_true(MissionManager.answer_choice(&"right"))
	_settle()
	assert_eq(MissionManager.get_current_step_id(), &"right", "the answer decides the way")
	assert_eq(MissionManager.get_current_score(), before, "this answer has no points")
	assert_eq(String(GameState.get_flag(&"m91_ask", "")), "right", "the answer is kept as a flag")
	MissionManager.report_event(&"right_done")
	_settle()
	assert_eq(MissionManager.get_current_step_id(), &"last")
	MissionManager.start_mission(FIXTURE, true)


func test_a_choice_with_a_timer_takes_the_default() -> void:
	_make(FIXTURE, func(b: MissionBuilder) -> void:
		b.any_time().reward(1, 1)
		b.step(&"ask").ask(&"rafi").answer(&"left", &"left").answer(&"right", &"right").limit(5.0).default_answer(&"left")
		b.step(&"right").wait_for(&"x")
		b.step(&"left").wait_for(&"y"))
	MissionManager.start_mission(FIXTURE, true)
	_settle()
	MissionManager.tick(5.5)
	_settle()
	assert_eq(MissionManager.get_current_step_id(), &"left", "no answer in time")


func test_a_failure_goes_on_as_a_harder_step() -> void:
	_make(FIXTURE, func(b: MissionBuilder) -> void:
		b.any_time().reward(1, 1)
		b.step(&"sneak").wait_for(&"inside").fails_on(&"detected").on_fail(&"fight")
		b.step(&"easy").wait_for(&"easy_done").then(&"end")
		b.step(&"fight").wait_for(&"fight_done")
		b.step(&"race").wait_for(&"never").limit(10.0))
	MissionManager.start_mission(FIXTURE, true)
	MissionManager.report_event(&"detected", &"guard_1")
	_settle()
	assert_eq(MissionManager.get_current_step_id(), &"fight", "seen: the fight instead of the fail menu")
	assert_eq(MissionManager.state, MissionManager.STATE_RUNNING)
	MissionManager.report_event(&"fight_done")
	_settle()
	MissionManager.tick(11.0)
	assert_eq(MissionManager.state, MissionManager.STATE_FAILED, "without on_fail() the time limit fails the mission")
	assert_true(MissionManager.retry_from_checkpoint())
	assert_eq(MissionManager.get_current_step_id(), &"race", "back at the last checkpoint")


func test_jumps_conditions_and_the_early_end() -> void:
	var way: Array[bool] = [false]
	_make(FIXTURE, func(b: MissionBuilder) -> void:
		b.any_time().reward(1, 1)
		b.step(&"wait").wait_for(&"money").jump(&"alerted", &"early", "eddie")
		b.step(&"skipped").wait_for(&"x").only_when(func() -> bool: return way[0])
		b.step(&"flagged").wait_for(&"y").only_if(&"test_flag_never")
		b.step(&"early").wait_for(&"z").ends_mission()
		b.step(&"after").wait_for(&"q"))
	MissionManager.start_mission(FIXTURE, true)
	MissionManager.report_event(&"alerted", &"somebody_else")
	assert_eq(MissionManager.get_current_step_id(), &"wait", "a jump listens to its subject")
	MissionManager.report_event(&"money")
	_settle()
	assert_eq(MissionManager.get_current_step_id(), &"early", "steps whose condition is false are skipped")
	MissionManager.report_event(&"z")
	_settle()
	assert_true(MissionManager.is_completed(FIXTURE), "ends_mission()")


func test_a_flag_comes_true_two_days_later() -> void:
	GameState.set_flag(&"test_later", false)
	MissionManager.set_flag_later(&"test_later", 2)
	assert_eq(MissionManager.get_later_day(&"test_later"), TimeWeather.day + 2)
	TimeWeather.advance_time(24.0 * Constants.REAL_SECONDS_PER_GAME_HOUR)
	assert_false(bool(GameState.get_flag(&"test_later")), "not tomorrow")
	TimeWeather.advance_time(24.0 * Constants.REAL_SECONDS_PER_GAME_HOUR)
	assert_true(bool(GameState.get_flag(&"test_later")), "the day after")
	assert_eq(MissionManager.get_later_day(&"test_later"), 0, "it waits no longer")


func test_hidden_and_bonus_goals() -> void:
	_make(FIXTURE, func(b: MissionBuilder) -> void:
		b.any_time().reward(1, 1).goal(&"main")
		b.bonus(&"photo", 150).done_when(&"photographed", "ledger")
		b.bonus(&"quiet").kept_unless(&"detected")
		b.bonus(&"secret").done_when(&"found", "note").hidden()
		b.step(&"a").wait_for(&"done").goal(&"main"))
	MissionManager.start_mission(FIXTURE, true)
	MissionManager.report_event(&"photographed", &"ledger_1")
	MissionManager.report_event(&"detected", &"guard")
	MissionManager.report_event(&"done")
	_settle()
	var result: Dictionary = MissionManager.last_result
	assert_true(bool((MissionManager.objective_state[&"opt_photo"] as Dictionary)["done"]), "photo done")
	assert_true(bool((MissionManager.objective_state[&"opt_quiet"] as Dictionary)["failed"]), "seen")
	assert_eq(int(result["optional_done"]), 1)


func test_a_tres_mission_still_loads() -> void:
	var path: String = MissionManager.MISSION_DIR + "m_9_8.tres"
	var data: MissionData = MissionData.new()
	data.id = &"m_9_8"
	assert_eq(ResourceSaver.save(data, path), OK, "written for the test")
	var loaded: MissionData = MissionManager.load_mission(&"m_9_8")
	assert_true(loaded != null and loaded.id == &"m_9_8", "a mission without a script comes from data/missions/")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
