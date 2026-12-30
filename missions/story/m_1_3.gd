extends MissionScript
## 1.3 "המרגל הראשון": Noam waits at the station door and does not come in. Coach Gavriel joins; then the walk home on
## foot. Noam knows the green gates through the blocks; on Liberty Avenue everybody sees them together, and then he only
## starts to report in two days. His father agrees: by day, from far, and home before dark.

const MAIN_X_FROM: float = 1545.0
const MAIN_X_TO: float = 1575.0
const WARN_M: float = 48.0
const SEEN_M: float = 85.0
const TOGETHER_M: float = 14.0
const DAYS_LATER: int = 2
const REPORTS_FLAG: StringName = &"unlock_spy_reports"
const COURT_Z: float = 1884.0


func define(b: MissionBuilder) -> MissionData:
	b.in_district(SOUTH).reward(850, 900).peaceful().hours(13.0, 18.0).weather(&"clear").par(480.0)
	b.gives([&"unlock_noam_alley_map", &"unlock_spy_missions"]).landmarks([&"towers"]).no_outro()
	b.goal(&"meet").goal(&"escort").goal(&"father")
	b.bonus(&"unseen").kept_unless(&"seen_together")

	b.step(&"door").go_to(&"noam_door", 5.0).goal(&"meet")
	b.step(&"noam").talk(&"noam").goal(&"meet")
	b.step(&"answer").ask(&"noam").answer(&"here", &"", 25).answer(&"bikes").answer(&"father", &"", 25).goal(&"meet")
	b.step(&"gavriel").talk(&"gavriel").goal(&"meet").closing(&"m13_route")
	b.step(&"escort").escort(&"noam", &"home", 6.0).goal(&"escort").opening(&"m13_way")
	b.step(&"bikes").spot(&"bikes").goal(&"escort").opening(&"m13_bikes")
	b.step(&"father").talk(&"noam_father", &"m13_father").goal(&"father")
	b.step(&"now").radio(&"m13_outro").goal(&"father").only_when(_was_unseen).no_checkpoint()
	b.step(&"later").radio(&"m13_later").goal(&"father").only_when(_was_seen).no_checkpoint()
	return b.done()


func places() -> Dictionary:
	return {
		&"noam_door": pos(Vector3(1602.6, 0.0, 1783.6), -60.0),
		&"club_door": spot("club", "steps").or_at(at(&"loc_club", Vector3(-3.0, 0.0, 1.0), 180.0)),
		&"home": spot("towers", "door", Vector3(0.0, 0.0, -1.2)).or_at(at(&"loc_noam_home", Vector3(0.0, 0.0, -1.0))),
		&"father": spot("towers", "door", Vector3(1.0, 0.0, 0.2)).or_at(at(&"loc_noam_home", Vector3(1.2, 0.0, 0.0), 20.0)),
		&"bikes": pos(Vector3(1389.0, 0.0, 1970.5), 190.0),
	}


func cast() -> Array[CastEntry]:
	return [
		kid(&"noam", &"noam_door").follows(28.0),
		person(&"gavriel", &"club_door").from(&"answer").to(&"escort").walks_up(70.0),
		shortcut(&"noam_1").during([&"escort"]),
		shortcut(&"noam_2").during([&"escort"]),
		shortcut(&"noam_3").during([&"escort"]),
		person(&"noam_father", &"father").from(&"escort").looks_at(&"player"),
		prop(&"bike_1", &"bikes", &"motorbike").from(&"escort"),
		prop(&"bike_2", &"bikes", &"motorbike").moved(Vector3(1.3, 0.0, 0.3)).turned(-14.0).from(&"escort"),
		spot_target(&"bikes", &"bikes", 2.6).moved(Vector3(0.6, 0.6, 0.0)).from(&"bikes"),
	]


func on_start() -> void:
	# Only the two of you: a quiet walk.
	for partner_id: StringName in [&"rafi", &"meir"]:
		stage.order(partner_id, Partner.ORDER_HOLD)
	stage.dog().stay()


func on_end(success: bool) -> void:
	for partner_id: StringName in [&"rafi", &"meir"]:
		stage.order(partner_id, Partner.ORDER_FOLLOW)
	stage.dog().follow(world.people.meir)
	if not success:
		return
	if _was_seen():
		MissionManager.set_flag_later(REPORTS_FLAG, DAYS_LATER)
	else:
		GameState.set_flag(REPORTS_FLAG, true)


func on_tick(_delta: float) -> void:
	if MissionManager.get_current_step_id() != &"escort":
		return
	_watch_main_street()
	if not bool(vars.get("court", false)) and world.get_player_position().z > COURT_Z and world.get_player_position().z < COURT_Z + 34.0:
		vars["court"] = true
		stage.dialogue(&"m13_court")


## How far they walked together along the avenue (crossing it is fine). First a warning, then it is too late.
func _watch_main_street() -> void:
	var at: Vector3 = world.get_player_position()
	var noam: Node3D = stage.actor(&"noam")
	var last_z: float = float(vars.get("last_z", at.z))
	vars["last_z"] = at.z
	if _was_seen() or noam == null or at.x < MAIN_X_FROM or at.x > MAIN_X_TO or noam.global_position.distance_to(at) > TOGETHER_M:
		return
	var walked: float = float(vars.get("main_m", 0.0)) + minf(absf(at.z - last_z), 1.0)
	vars["main_m"] = walked
	if walked > WARN_M and not bool(vars.get("warned", false)):
		vars["warned"] = true
		stage.dialogue(&"m13_warn")
	if walked > SEEN_M:
		vars["seen"] = true
		stage.report(&"seen_together")
		stage.dialogue(&"m13_seen")


func _was_seen() -> bool:
	return bool(vars.get("seen", false))


func _was_unseen() -> bool:
	return not _was_seen()


func variants() -> Array[StringName]:
	return [&"main_street"]


func autoplay(bot: MissionBot, step_id: StringName) -> bool:
	if step_id != &"escort":
		return false
	if bot.variant == &"main_street":
		for z: float in [1797.0, 1825.0, 1853.0, 1880.0, 1908.0, 1932.0]:
			await bot.walk_to(Vector3(1551.5, 0.0, z), 3.0, false)
		return false
	for id: StringName in [&"noam_1", &"noam_2", &"noam_3"]:
		if stage.shortcuts.get_end(id, 1).origin.z > bot.player.global_position.z:
			await bot.take_shortcut(id)
	return false
