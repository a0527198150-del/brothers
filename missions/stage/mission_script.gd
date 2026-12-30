class_name MissionScript
extends RefCounted
## Base of every mission file (res://missions/story/<id>.gd). define() is the file of the mission (texts, objectives,
## steps, rewards), places() its places, cast() who and what is on stage from step to step, shots() its cut-scenes, and
## the on_* hooks are the scripted moments. MissionManager runs the steps, MissionStage brings everything into the
## world, MissionBot plays it (autoplay() for the special parts). Author's guide: docs/build/MISSIONS.md.

const SOUTH: int = 0
const MARKET: int = 1
const INDUSTRIAL: int = 2
const HARBOR: int = 3
const DOWNTOWN: int = 4
const HILL: int = 5
const OUTSKIRTS: int = 6

## Mission id.
var id: StringName = &""
## The stage while the mission runs (null inside define(), places() and cast()).
var stage: MissionStage = null
## The game world and the player while it runs.
var world: Node3D = null
var player: PlayerController = null
## Things the mission has to remember; saved with every checkpoint (JSON-safe values only: numbers, texts, booleans).
var vars: Dictionary = {}


# --- What an author writes ----------------------------------------------------------------------------------------------

## The mission file: title, objectives, steps, rewards. End with return b.done().
func define(_b: MissionBuilder) -> MissionData:
	return null


## Every place of the mission in one table: { &"name": at(...) or pos(...) }.
func places() -> Dictionary:
	return {}


## Who and what is on stage: [person(...), guard(...), item(...), ...].
func cast() -> Array[CastEntry]:
	return []


## Pictures of a cut-scene: [shot(...), ...].
func shots(_scene_id: StringName) -> Array[SceneShot]:
	return []


## The mission begins (also after a load; stage.is_restored() tells).
func on_start() -> void:
	pass


## A step starts (its cast stands already).
func on_step(_step_id: StringName) -> void:
	pass


## Something happened (every event of MissionManager.report_event).
func on_event(_event_id: StringName, _subject_id: StringName) -> void:
	pass


## Every physics frame. Keep it short.
func on_tick(_delta: float) -> void:
	pass


## A step ended well.
func on_step_done(_step_id: StringName) -> void:
	pass


## The mission ended (true) or was left / failed (false).
func on_end(_success: bool) -> void:
	pass


## The bot plays this step: return true when your code did it, false for the bot's own way. It is a coroutine:
## await bot.walk_to(...), await bot.use(...) (docs/build/MISSIONS.md, "the bot").
func autoplay(_bot: MissionBot, _step_id: StringName) -> bool:
	return false


## Other ways through the mission that the play tests also take ("early", "seen"): run_play plays each one as
## "<id>@<name>", and autoplay() looks at bot.variant to do it that way.
func variants() -> Array[StringName]:
	return []


# --- Places ----------------------------------------------------------------------------------------------------------------

## A place at a world location: one id, or a list (the first one that exists is used, so name a landmark spot first and
## a fallback after it). offset in the location's own axes (x right, y up, z back), yaw = where a person there looks.
static func at(location: Variant, offset: Vector3 = Vector3.ZERO, yaw_degrees: float = 0.0) -> MissionPlace:
	var place: MissionPlace = MissionPlace.new()
	if location is Array:
		for item: Variant in location as Array:
			place.locations.append(StringName(str(item)))
	else:
		place.locations.append(StringName(str(location)))
	place.offset = offset
	place.yaw_degrees = yaw_degrees
	return place


## A spot of a landmark (Landmark.get_spots): spot("bank", "vault", Vector3(1, 0, 0), 90). It is the location
## loc_<landmark>_<spot>; give .or_at(pos(...)) when the building may be missing.
static func spot(landmark: String, spot_name: String, offset: Vector3 = Vector3.ZERO, yaw_degrees: float = 0.0) -> MissionPlace:
	return at(StringName("loc_%s_%s" % [landmark, spot_name]), offset, yaw_degrees)


## True when the world has this location (a landmark that is built into this version): for a cast() or a table that
## differs with and without the building. False without a world (lint).
func has_place(location_id: StringName) -> bool:
	return world != null and bool(world.call(&"has_location", location_id))


## Like at(), but offset and yaw are in world axes (x east, z south; yaw 0 looks north).
static func near(location: Variant, offset: Vector3 = Vector3.ZERO, yaw_degrees: float = 0.0) -> MissionPlace:
	var place: MissionPlace = at(location, offset, yaw_degrees)
	place.world_axes = true
	return place


## A fixed world position (streets, corners).
static func pos(world_position: Vector3, yaw_degrees: float = 0.0) -> MissionPlace:
	var place: MissionPlace = MissionPlace.new()
	place.offset = world_position
	place.yaw_degrees = yaw_degrees
	return place


# --- Cast: people --------------------------------------------------------------------------------------------------------------

## A person who stands / sits there and can be talked to (character = catalog id, default the same as entry_id).
static func person(entry_id: StringName, place: StringName, character: StringName = &"") -> CastEntry:
	return CastEntry.create(entry_id, CastEntry.PERSON, place, character)


## A boy (only by day, only in safe places; he walks home by himself when his part is over).
static func kid(entry_id: StringName, place: StringName, character: StringName = &"") -> CastEntry:
	return CastEntry.create(entry_id, CastEntry.KID, place, character)


## Rafi, Meir or an officer with his partner brain; what he does: follows() (default), waits(), takes_orders().
static func partner(who: StringName, place: StringName = &"") -> CastEntry:
	return CastEntry.create(who, CastEntry.PARTNER, place, who)


## Raam the dog; follows Meir (or the player with follows()).
static func dog(place: StringName = &"") -> CastEntry:
	return CastEntry.create(&"raam", CastEntry.DOG, place, &"raam")


## A guard: stands, patrols or sits, sees and hears, can be taken down silently and marked.
static func guard(entry_id: StringName, place: StringName, character: StringName = &"guard") -> CastEntry:
	return CastEntry.create(entry_id, CastEntry.GUARD, place, character)


## A suspect with the arrest AI: surrenders, runs or fights.
static func suspect(entry_id: StringName, place: StringName, character: StringName = &"suspect") -> CastEntry:
	return CastEntry.create(entry_id, CastEntry.SUSPECT, place, character)


## A crowd of people to lead out: count people around the place, safe = where they go.
static func crowd(entry_id: StringName, place: StringName, count: int, safe: StringName) -> CastEntry:
	return CastEntry.create(entry_id, CastEntry.CROWD, place, &"").with({"count": count, "safe": safe})


# --- Cast: things ----------------------------------------------------------------------------------------------------------------

## Something to pick up with E (model = prop id: crate, papers, bag ...).
static func item(entry_id: StringName, place: StringName, model: StringName = &"bag") -> CastEntry:
	return CastEntry.create(entry_id, CastEntry.ITEM, place, model)


## Something to use with E (door, switch, desk). prompt_key = the text next to the key.
static func use_point(entry_id: StringName, place: StringName, prompt_key: String, hold_s: float = 0.0) -> CastEntry:
	return CastEntry.create(entry_id, CastEntry.USE, place, &"").with({"prompt": prompt_key, "hold": hold_s})


## Scenery (crates, a fence, a table ...).
static func prop(entry_id: StringName, place: StringName, model: StringName) -> CastEntry:
	return CastEntry.create(entry_id, CastEntry.PROP, place, model)


## Something the evidence camera (Z) must catch (event photographed). with({"model": &"tire_tracks"}) shows a prop.
static func photo_target(entry_id: StringName, place: StringName, size_m: float = 1.5) -> CastEntry:
	return CastEntry.create(entry_id, CastEntry.PHOTO, place, &"").with({"size": size_m})


## Something the player finds by looking at it (binoculars or crosshair): event spotted.
static func spot_target(entry_id: StringName, place: StringName, size_m: float = 1.5) -> CastEntry:
	return CastEntry.create(entry_id, CastEntry.SPOT, place, &"").with({"size": size_m})


## A listening point: stay within radius_m for the talk (dialogue) to be heard.
static func listen_point(entry_id: StringName, place: StringName, dialogue_id: StringName, radius_m: float = 4.0) -> CastEntry:
	return CastEntry.create(entry_id, CastEntry.LISTEN, place, &"").with({"dialogue": dialogue_id, "radius": radius_m})


## A trigger area: event reached (once) when the player comes in; left when he goes out.
static func area(entry_id: StringName, place: StringName, radius_m: float) -> CastEntry:
	return CastEntry.create(entry_id, CastEntry.AREA, place, &"").with({"radius": radius_m})


## A circle on the map and the minimap (where to search, the place of a fight).
static func zone(entry_id: StringName, place: StringName, radius_m: float) -> CastEntry:
	return CastEntry.create(entry_id, CastEntry.ZONE, place, &"").with({"radius": radius_m})


## A fire that can be put out with E (hold), with smoke; burns() seconds until it wins.
static func fire(entry_id: StringName, place: StringName, size_m: float = 1.5) -> CastEntry:
	return CastEntry.create(entry_id, CastEntry.FIRE, place, &"").with({"size": size_m})


## Smoke in an area.
static func smoke(entry_id: StringName, place: StringName, radius_m: float = 4.0) -> CastEntry:
	return CastEntry.create(entry_id, CastEntry.SMOKE, place, &"").with({"radius": radius_m})


## A lamp of the mission, switched with stage.set_light(entry_id, on).
static func lamp(entry_id: StringName, place: StringName, range_m: float = 8.0, is_on: bool = true) -> CastEntry:
	return CastEntry.create(entry_id, CastEntry.LAMP, place, &"").with({"range": range_m, "on": is_on})


## Climb with E along places (fire escape, ladder, fence hole): from the first to the last, and back from there.
static func climb(entry_id: StringName, path: Array[StringName]) -> CastEntry:
	return CastEntry.create(entry_id, CastEntry.CLIMB, path[0], &"").with({"path": path})


## Opens a passage of Noam's alley map (data/world/shortcuts.json) during these steps.
static func shortcut(shortcut_id: StringName) -> CastEntry:
	return CastEntry.create(shortcut_id, CastEntry.SHORTCUT, &"", &"")


## A thing that blocks: a locked door, a barrier. Opens with stage.open_barrier(entry_id).
static func barrier(entry_id: StringName, place: StringName, size: Vector3) -> CastEntry:
	return CastEntry.create(entry_id, CastEntry.BARRIER, place, &"").with({"size": size})


# --- Cast: vehicles -----------------------------------------------------------------------------------------------------------------

## A car: parked, or driven() along a route by a driver, or flees().
static func vehicle(entry_id: StringName, place: StringName, model: StringName = &"sedan") -> CastEntry:
	return CastEntry.create(entry_id, CastEntry.VEHICLE, place, model)


## A boat (the boats area brings the models).
static func boat(entry_id: StringName, place: StringName, model: StringName = &"motorboat") -> CastEntry:
	return CastEntry.create(entry_id, CastEntry.BOAT, place, model)


# --- Cut-scenes ------------------------------------------------------------------------------------------------------------------------

## One picture of a cut-scene: camera at a place looking at a place (or a cast id), for seconds, with a line of a
## dialogue (it lasts until the line is over). See SceneShot for moves.
static func shot(from_place: StringName, look_at: StringName, seconds: float = 3.0) -> SceneShot:
	return SceneShot.create(from_place, look_at, seconds)
