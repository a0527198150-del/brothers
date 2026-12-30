class_name StationTestCase
extends TestCase
## Shared start of the station / case-file tests: a new game with the clocks of the two autoloads in the
## test's hands, and small helpers.

const NEW_GAME: GDScript = preload("res://ui/menus/new_game.gd")


func before_each() -> void:
	NEW_GAME.apply_new_game("יוסף חיים", "שגיא")
	StationOps.processing_enabled = false
	CaseFiles.processing_enabled = false
	TimeWeather.set_clock_paused(true)
	RadioSystem.skip_all()


func after_each() -> void:
	NEW_GAME.apply_new_game("יוסף חיים", "שגיא")
	RadioSystem.skip_all()
	StationOps.processing_enabled = true
	CaseFiles.processing_enabled = true


## Reaches [param rank_number] (the ceremonies stay waiting).
func set_rank(rank_number: int) -> void:
	RankSystem.add_xp(&"debug", RankSystem.get_xp_required(rank_number) - RankSystem.xp)


## Story mission done, as MissionManager says it.
func complete(mission_id: StringName) -> void:
	if not MissionManager.completed_missions.has(mission_id):
		MissionManager.completed_missions.append(mission_id)
	MissionManager.mission_completed.emit(mission_id)


## Lets [param hours] game hours pass, half an hour at a time.
func pass_hours(hours: float) -> void:
	var left: float = hours
	while left > 0.0001:
		var step: float = minf(left, 0.5)
		TimeWeather.advance_time(StationData.real_seconds(step))
		StationOps.tick()
		CaseFiles.tick()
		left -= step


## Money in both wallets.
func give_money(station: int, personal: int = 0) -> void:
	if station > 0:
		EconomySystem.add_income(&"station", station, &"debug")
	if personal > 0:
		EconomySystem.add_income(&"personal", personal, &"debug")


## A save state that went through JSON, like a real save file.
func through_json(state: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(state)) as Dictionary


## [param count] ready men on the officers' roster (the payroll follows it).
func fill_roster(count: int) -> void:
	var force: OfficerForce = OfficerForce.shared()
	force.reset_state()
	for _i: int in count:
		var man: Officer = Officer.new()
		man.id = force.next_id
		force.next_id += 1
		for skill: StringName in OfficerConfig.SKILLS:
			man.skills[skill] = 5
		force.officers.append(man)
	force.sync_payroll()
