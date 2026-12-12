extends TestCase
## UIManager: fonts with Hebrew + Latin fallbacks, global theme, RTL root.

const ALEF: int = 0x05D0
const TAV: int = 0x05EA
const SHEQEL_SIGN: int = 0x20AA
const EN_DASH: int = 0x2013
const LATIN_CHARS: String = "0123456789.,:?!%()-/AZaz"


func test_every_font_kind_has_hebrew_and_latin() -> void:
	for kind: StringName in UIManager.FONT_STACKS.keys():
		var font: Font = UIManager.get_font(kind)
		if not assert_not_null(font, "font %s" % kind):
			continue
		for code: int in [ALEF, TAV, SHEQEL_SIGN, EN_DASH]:
			assert_true(font.has_char(code), "%s lacks U+%04X" % [kind, code])
		for i: int in LATIN_CHARS.length():
			assert_true(font.has_char(LATIN_CHARS.unicode_at(i)), "%s lacks '%s'" % [kind, LATIN_CHARS[i]])


func test_theme_is_on_the_root_window() -> void:
	var root: Window = UIManager.get_tree().root
	assert_true(root.theme == UIManager.game_theme and root.theme != null, "root theme")
	assert_true(UIManager.game_theme.is_type_variation(UIManager.THEME_TYPE_TITLE, &"Label"), "TitleLabel")
	assert_true(UIManager.game_theme.default_font == UIManager.get_font(UIManager.FONT_KIND_UI), "default font")
	assert_true(ThemeDB.fallback_font == UIManager.get_font(UIManager.FONT_KIND_UI), "fallback font")


func test_root_layout_is_right_to_left() -> void:
	var setting: int = ProjectSettings.get_setting("internationalization/rendering/root_node_layout_direction", 0)
	assert_eq(setting, 2, "project setting is RTL")
	var probe: Control = Control.new()
	UIManager.get_tree().root.add_child(probe)
	assert_true(probe.is_layout_rtl(), "a Control under the root lays out right to left")
	probe.queue_free()


func test_screen_stack() -> void:
	var depth: int = UIManager.stack.size()
	UIManager.push_screen(&"unit_test_screen")
	assert_eq(UIManager.get_top_screen(), &"unit_test_screen", "top after push")
	assert_eq(UIManager.pop_screen(), &"unit_test_screen", "pop returns the name")
	assert_eq(UIManager.stack.size(), depth, "stack depth restored")
