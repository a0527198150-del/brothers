extends TestCase
## Every hand-written .tscn of the foundation loads and instantiates headless.

const SCENES: Array[String] = [
	Constants.MAIN_MENU_SCENE_PATH,
	Constants.HEBREW_TEST_SCENE_PATH,
]


func test_scenes_load_and_instantiate() -> void:
	for path: String in SCENES:
		var packed: PackedScene = load(path) as PackedScene
		if not assert_not_null(packed, "cannot load %s" % path):
			continue
		var node: Node = packed.instantiate()
		assert_not_null(node, "cannot instantiate %s" % path)
		if node != null:
			node.free()


func test_main_menu_texts_are_hebrew() -> void:
	var packed: PackedScene = load(Constants.MAIN_MENU_SCENE_PATH) as PackedScene
	var menu: Control = packed.instantiate() as Control
	UIManager.get_tree().root.add_child(menu)
	await UIManager.get_tree().process_frame
	for node_name: String in ["TitleLabel", "FreeDriveButton", "BenchmarkButton", "ExitButton"]:
		var node: Node = menu.find_child(node_name, true, false)
		var text: String = str(node.get(&"text")) if node != null else ""
		assert_true(has_hebrew_letter(text), "%s shows Hebrew, got '%s'" % [node_name, text])
	menu.queue_free()
	await UIManager.get_tree().process_frame
