extends TestCase
## Hebrew strings from localization/strings.csv through tr().

const STRINGS_CSV_PATH: String = "res://localization/strings.csv"
const STAGE0_KEYS: Array[String] = [
	"GAME_TITLE", "MENU_FREE_DRIVE", "MENU_AUTO_BENCHMARK", "MENU_VOICE", "MENU_EXIT", "TOGGLE_NIGHT",
	"TOGGLE_DAY", "TOGGLE_RAIN", "TOGGLE_FOG", "TOGGLE_SHADOWS", "TOGGLE_OCCLUSION", "TOGGLE_SCALE",
	"TOGGLE_CAMERA_SCREEN", "REPORT_COPY", "SIGN_STREET_4", "SIGN_SHAUL_GROCERY", "VOICE_LINE_DISPATCH_TEST",
	"BENCH_RESULTS_TITLE", "BENCH_AVG_FPS", "VOICE_CREATE_LINE", "VOICE_TRY_ALT",
]


func test_locale_is_hebrew() -> void:
	assert_true(TranslationServer.get_locale().begins_with(Constants.GAME_LOCALE),
			"locale is %s" % TranslationServer.get_locale())


func test_stage0_keys_return_hebrew() -> void:
	for key: String in STAGE0_KEYS:
		var text: String = tr(key)
		assert_true(text != key, "%s is not translated" % key)
		assert_true(has_hebrew_letter(text), "%s has no Hebrew letters: %s" % [key, text])


func test_every_csv_row_is_loaded() -> void:
	var file: FileAccess = FileAccess.open(STRINGS_CSV_PATH, FileAccess.READ)
	if not assert_not_null(file, "cannot open strings.csv"):
		return
	var header: PackedStringArray = file.get_csv_line()
	assert_eq(header, PackedStringArray(["keys", Constants.GAME_LOCALE]), "csv header")
	var count: int = 0
	while not file.eof_reached():
		var row: PackedStringArray = file.get_csv_line()
		if row.size() < header.size() or row[0].is_empty():
			continue
		count += 1
		assert_eq(tr(row[0]), row[1], "translation of %s" % row[0])
	assert_true(count > 100, "strings.csv rows: %d" % count)


func test_keys_used_by_code_exist() -> void:
	var keys: Array[String] = []
	keys.append_array(Constants.QUALITY_NAME_KEYS)
	keys.append(Constants.VOICE_TEST_LINE_KEY)
	for value: Variant in GameState.PAD_BUTTON_LABEL_KEYS.values():
		keys.append(str(value))
	for value: Variant in GameState.KEY_LABEL_KEYS.values():
		keys.append(str(value))
	for value: Variant in GameState.MOUSE_LABEL_KEYS.values():
		keys.append(str(value))
	keys.append_array(["INPUT_PAD_LEFT_STICK", "INPUT_PAD_RIGHT_STICK"])
	for key: String in keys:
		assert_true(tr(key) != key, "%s is used in code but missing from strings.csv" % key)


func test_digits_and_placeholders_survive() -> void:
	assert_true(tr("SIGN_STREET_4").contains("4"), "street sign keeps its digit")
	var label: String = tr("GAME_VERSION_LABEL").format({"version": Constants.GAME_VERSION})
	assert_true(label.contains(Constants.GAME_VERSION), "version placeholder: %s" % label)
