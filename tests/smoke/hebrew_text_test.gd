extends Control
## Hebrew text test screen: Rubik title, Heebo body, digits and Latin inside Hebrew, RTL rows.
## View it:     godot --path . res://tests/smoke/hebrew_text_test.tscn
## Screenshot:  xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 \
##                  --audio-driver Dummy res://tests/smoke/hebrew_text_test.tscn -- --capture [--out=PATH]
## With --capture it waits CAPTURE_WAIT_FRAMES frames, saves a PNG (default: docs/screenshots/
## foundation_hebrew.png) and quits. Without a display (headless) it only prints the texts.

const CAPTURE_ARG: String = "--capture"
const OUT_ARG_PREFIX: String = "--out="
const DEFAULT_OUT_PATH: String = "res://docs/screenshots/foundation_hebrew.png"
const CAPTURE_WAIT_FRAMES: int = 15
const HEADLESS_DISPLAY: String = "headless"
const SAMPLE_SPEED_KMH: int = 87
const BIG_TEXT_SIZE: int = 44

@onready var title_label: Label = %TitleLabel
@onready var subtitle_label: Label = %SubtitleLabel
@onready var digits_label: Label = %DigitsLabel
@onready var mixed_label: Label = %MixedLabel
@onready var voice_label: Label = %VoiceLabel
@onready var speed_label: Label = %SpeedLabel
@onready var street_sign_label: Label = %StreetSignLabel
@onready var shop_sign_label: Label = %ShopSignLabel
@onready var first_button: Button = %FirstButton
@onready var second_button: Button = %SecondButton
@onready var third_button: Button = %ThirdButton


func _ready() -> void:
	_apply_texts()
	var big_bold: Font = UIManager.get_font(UIManager.FONT_KIND_UI_BOLD)
	for sign_label: Label in [street_sign_label, shop_sign_label]:
		sign_label.add_theme_font_override(&"font", big_bold)
		sign_label.add_theme_font_size_override(&"font_size", BIG_TEXT_SIZE)
	digits_label.add_theme_font_size_override(&"font_size", BIG_TEXT_SIZE)
	for label: Label in [title_label, digits_label, mixed_label, voice_label, street_sign_label]:
		print("hebrew_text_test: %s" % label.text)
	if OS.get_cmdline_user_args().has(CAPTURE_ARG):
		_capture_and_quit.call_deferred()


func _apply_texts() -> void:
	title_label.text = tr(&"GAME_TITLE")
	subtitle_label.text = tr(&"GAME_SUBTITLE_STAGE0")
	digits_label.text = tr(&"TEST_HEBREW_DIGITS")
	mixed_label.text = tr(&"TEST_MIXED")
	voice_label.text = tr(&"VOICE_LINE_DISPATCH_TEST")
	speed_label.text = tr(&"HUD_SPEED_KMH").format({"speed": SAMPLE_SPEED_KMH})
	street_sign_label.text = tr(&"SIGN_STREET_4")
	shop_sign_label.text = tr(&"SIGN_SHAUL_GROCERY")
	first_button.text = tr(&"MENU_FREE_DRIVE")
	second_button.text = tr(&"MENU_AUTO_BENCHMARK")
	third_button.text = tr(&"MENU_EXIT")


func _capture_and_quit() -> void:
	if DisplayServer.get_name() == HEADLESS_DISPLAY:
		print("hebrew_text_test: no display, screenshot skipped")
		get_tree().quit()
		return
	for i: int in CAPTURE_WAIT_FRAMES:
		await get_tree().process_frame
	var out_path: String = ProjectSettings.globalize_path(DEFAULT_OUT_PATH)
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with(OUT_ARG_PREFIX):
			out_path = arg.trim_prefix(OUT_ARG_PREFIX)
	var image: Image = get_viewport().get_texture().get_image()
	var error: Error = image.save_png(out_path)
	print("hebrew_text_test: saved %s (%dx%d) error=%d" % [out_path, image.get_width(), image.get_height(), error])
	get_tree().quit(0 if error == OK else 1)
