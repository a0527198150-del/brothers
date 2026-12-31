extends TestCase
## The numbers on the shelf (mission 1.5): only things of the list count, three are enough, six are all.

const MISSION: GDScript = preload("res://missions/story/m_1_5.gd")

var _game: SerialsMinigame = null
var _results: Array[bool] = []


func before_each() -> void:
	_results.clear()
	_game = Minigame.create(&"serials") as SerialsMinigame
	get_tree().root.add_child(_game)
	_game.finished.connect(func(success: bool) -> void: _results.append(success))
	_game.open({"items": MISSION.GOODS, "enough": MISSION.ENOUGH})


func after_each() -> void:
	_game.free()


func test_the_list() -> void:
	var numbers: Array[String] = []
	var listed: int = 0
	for item: Dictionary in MISSION.GOODS:
		assert_false(numbers.has(str(item["serial"])), "every number once: %s" % item["serial"])
		numbers.append(str(item["serial"]))
		if bool(item["listed"]):
			listed += 1
			assert_true(str(item["owner"]) != "", "a complaint has an owner")
	assert_eq(listed, 6, "partC: six things")


func test_leaving_too_early_solves_nothing() -> void:
	_game.solve_step()
	_game.leave()
	assert_eq(_results, [false] as Array[bool], "one number is chance")


func test_three_are_enough() -> void:
	for i: int in 3:
		assert_true(_game.solve_step(), "a right one")
	_game.leave()
	assert_true(_game.is_won, "the sign")
	assert_eq(_game.found.size(), 3, "three found")


func test_wrong_numbers_make_him_look() -> void:
	var wrong: int = 1
	assert_false(bool(MISSION.GOODS[wrong]["listed"]), "a look-alike")
	_game.choose(wrong)
	assert_true(_game.found.is_empty() and _game.suspicion > 0.2, "he lifts his head")
	for i: int in 3:
		_game.choose(wrong)
	assert_true(_game.suspicion < 1.0 and not _game.is_won, "he asks, and it goes on")
	while _game.solve_step():
		pass
	assert_eq(_game.found.size(), 6, "all six")
	assert_true(_game.is_won, "over by itself")


func test_the_board_lies_in_the_middle_of_the_screen() -> void:
	# Opened inside the tree and in the mirrored Hebrew layout, like in the game.
	await get_tree().process_frame
	var screen: Rect2 = _game.get_viewport_rect()
	var board: Rect2 = _game.board.get_global_rect()
	assert_true(absf(board.get_center().x - screen.get_center().x) < 40.0, "board %s, screen %s" % [board, screen])
	assert_true(screen.encloses(board), "all of it can be seen")
