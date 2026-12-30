extends TestCase
## Every mission script (missions/story/*.gd) is complete: texts, lines, steps, places, targets, characters, models
## (MissionLint). And the lint itself finds the usual mistakes. The world part of the lint runs with
## missions/tools/lint.gd and in the play tests.


## A mission with one mistake of every kind.
class BrokenMission:
	extends MissionScript

	func define(b: MissionBuilder) -> MissionData:
		b.reward(100, 100).goal(&"arrive").bonus(&"never")
		b.step(&"arrive").go_to(&"nowhere").goal(&"arrive")
		b.step(&"thief").chase(&"nobody").goal(&"wrong_goal").then(&"no_step")
		b.step(&"silent").say(&"no_such_dialogue")
		return b.done()

	func places() -> Dictionary:
		return {&"here": pos(Vector3.ZERO)}

	func cast() -> Array[CastEntry]:
		return [person(&"man", &"here", &"no_character"), person(&"man", &"here", &"resident"), prop(&"thing", &"here", &"no_model"),
			suspect(&"boy", &"here", &"noam")]


func test_every_mission_script_is_complete() -> void:
	var count: int = 0
	for kind: StringName in [MissionCatalog.KIND_STORY, MissionCatalog.KIND_SIDE, MissionCatalog.KIND_SPY, MissionCatalog.KIND_PARTNER]:
		for id: StringName in MissionManager.get_mission_ids_of(kind):
			count += 1
			var lines: Array[String] = MissionLint.check(id)
			assert_eq(lines.size(), 0, "\n          ".join(lines))
	assert_true(count >= 7, "at least the first seven missions: %d" % count)


func test_the_lint_finds_mistakes() -> void:
	var script: BrokenMission = BrokenMission.new()
	script.id = &"m_9_9"
	var data: MissionData = script.define(MissionBuilder.new(&"m_9_9", script))
	var text: String = "\n".join(MissionLint.check_script(&"m_9_9", script, data))
	for part: String in ["no text for MISSION_9_9_TITLE", "bonus opt_never", "nowhere", "nobody", "wrong_goal", "no_step", "no_such_dialogue",
			"no_character", "exists twice", "no_model", "a boy is never a suspect"]:
		assert_true(text.contains(part), "the lint says something about: %s" % part)


## Texts of the missions: natural length for the subtitles, and no mission without its file rows.
func test_every_mission_has_its_own_script() -> void:
	for id: StringName in [&"m_0_1", &"m_0_2", &"m_0_3", &"m_0_4", &"m_1_1", &"m_1_2", &"m_1_3"]:
		assert_true(MissionManager.create_script_for(id) != null, "%s is a script" % id)
		assert_true(MissionManager.create_script_for(id) != MissionManager.create_script_for(id), "a new instance per run")


## The sample of the author's guide compiles and fits the vocabulary (its texts and lines do not exist, that is fine).
func test_the_sample_of_the_guide_works() -> void:
	var text: String = FileAccess.get_file_as_string("res://docs/build/MISSIONS.md")
	if text.is_empty():
		return
	var from: int = text.find("```gdscript", text.find("## 2."))
	var code: String = text.substr(from + 11, text.find("```", from + 11) - from - 11)
	var file: GDScript = GDScript.new()
	file.source_code = code
	if not assert_eq(file.reload(), OK, "the sample compiles"):
		return
	var script: MissionScript = file.new() as MissionScript
	script.id = &"m_1_4"
	var data: MissionData = script.define(MissionBuilder.new(&"m_1_4", script))
	for line: String in MissionLint.check_script(&"m_1_4", script, data):
		assert_true(line.contains("no text for") or line.contains("no dialogue") or line.contains("nothing is said"), line)
