extends TestCase
## The directional microphone (mission 1.6): words come through only while the needle stands on the people.

const TALK: String = "m16_marcus"

var _game: MicrophoneMinigame = null
var _results: Array[bool] = []


func before_each() -> void:
	_results.clear()
	_game = Minigame.create(&"microphone") as MicrophoneMinigame
	get_tree().root.add_child(_game)
	_game.finished.connect(func(success: bool) -> void: _results.append(success))
	_game.open({"talk": TALK, "at": 0.36, "drift": 0.1, "start": 0.9, "others": [{"at": 0.9, "name": "MISSION_1_6_HEARD_MUSIC"}],
			"notes": {5: "MISSION_1_6_NOTE_SHOP"}})
	_game.set_process(false)


func after_each() -> void:
	_game.free()


func test_nothing_is_heard_beside_the_voices() -> void:
	for i: int in 100:
		_game._tick(0.1)
	assert_eq(_game.line_index, 0, "the talk waits")
	assert_eq(_game.clarity, 0.0, "only the music")
	assert_false(_game.is_won, "not solved")


func test_following_them_hears_every_line() -> void:
	var steps: int = 0
	while not _game.is_won and steps < 600:
		_game.needle = _game.get_voice_at()
		_game._tick(0.1)
		steps += 1
	assert_true(_game.is_won, "heard to the end")
	assert_eq(_game.line_index, RadioSystem.dialogue_db.get_dialogue(StringName(TALK)).size(), "all lines")


func test_a_fixed_needle_loses_them() -> void:
	_game.needle = _game.get_voice_at()
	var lost: bool = false
	for i: int in 120:
		_game._tick(0.1)
		lost = lost or _game.clarity < MicrophoneMinigame.HEARD_FROM
	assert_true(lost, "they walk: one has to follow")


func test_garble() -> void:
	var text: String = "חנות התכשיטים, ביום שלישי."
	assert_eq(MicrophoneMinigame.garble(text, 1.0), text, "clear")
	var broken: String = MicrophoneMinigame.garble(text, 0.4)
	assert_eq(broken.length(), text.length(), "same length")
	assert_true(broken != text and broken.contains("·"), "letters are missing")
