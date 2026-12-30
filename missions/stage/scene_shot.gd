class_name SceneShot
extends RefCounted
## One shot of a cut-scene (MissionScript.shots): where the camera stands, what it looks at, how it moves, which line
## is said and what happens.

## Place or cast id the camera stands at, with an offset (world axes).
var from_place: StringName = &""
var from_offset: Vector3 = Vector3(0.0, 1.6, 0.0)
## Place or cast id it looks at, with an offset.
var look_place: StringName = &""
var look_offset: Vector3 = Vector3(0.0, 1.4, 0.0)
## Camera offset at the end of the shot (Vector3.INF = stands still).
var to_offset: Vector3 = Vector3.INF
var seconds: float = 3.0
## Dialogue played with the shot; the shot lasts at least until it is over.
var dialogue_id: StringName = &""
var channel: StringName = &"voice"
## Camera field of view.
var fov: float = 50.0
## Big caption (chapter title): strings.csv keys.
var title_key: String = ""
var subtitle_key: String = ""
## func() -> void called when the shot starts.
var action: Callable = Callable()
## Seen through this street camera (picture of the monitor wall), with this line under its name.
var camera_id: StringName = &""
var camera_note_key: String = ""
## Fade from black at the start.
var fade_in: bool = false


static func create(new_from: StringName, new_look: StringName, new_seconds: float) -> SceneShot:
	var made: SceneShot = SceneShot.new()
	made.from_place = new_from
	made.look_place = new_look
	made.seconds = new_seconds
	return made


## Camera position relative to its place (world axes, metres; default 1.6 m high).
func from(offset: Vector3) -> SceneShot:
	from_offset = offset
	return self


## Point it looks at relative to its place (default 1.4 m high, a face).
func at(offset: Vector3) -> SceneShot:
	look_offset = offset
	return self


## The camera glides to this offset during the shot.
func moves_to(offset: Vector3) -> SceneShot:
	to_offset = offset
	return self


## The lines of the shot.
func says(id: StringName, on_channel: StringName = &"voice") -> SceneShot:
	dialogue_id = id
	channel = on_channel
	return self


## Narrow = close-up (30), wide (65).
func lens(field_of_view: float) -> SceneShot:
	fov = field_of_view
	return self


## A title on the picture (chapter opening).
func title(key: String, small_key: String = "") -> SceneShot:
	title_key = key
	subtitle_key = small_key
	return self


## The picture of a street camera on the monitor wall: grey, grainy, with its name and a note ("last Thursday").
## The camera stands where the real one hangs: shot(&"any", &"what_it_shows", 5.0).on_camera(&"south_grocery_corner").
func on_camera(id: StringName, note_key: String = "STAGE_CAMERA_LIVE") -> SceneShot:
	camera_id = id
	camera_note_key = note_key
	fov = 58.0
	return self


## Something that happens when the shot starts.
func does(callable: Callable) -> SceneShot:
	action = callable
	return self


## Comes out of black.
func fades_in() -> SceneShot:
	fade_in = true
	return self
