# Hand-off: landmarks (enterable places), InteriorKit, LandmarkManager, the whole station, main headquarters

Pictures: `docs/screenshots/landmarks_south_quarter.png`, `landmarks_station.png`, `landmarks_headquarters.png`.

## What exists
| Part | Files |
|---|---|
| Base class | `world/landmarks/landmark.gd` (`Landmark`) |
| Kit | `world/landmarks/kit/`: `interior_kit.gd` (rooms, openings, stairs, ladders, lifts, roofs, lights, sets), catalogs `kit_furniture / kit_industrial / kit_outdoor / kit_leisure / kit_police.gd` (~130 pieces), `landmark_door / ladder / elevator / lights / runtime.gd`, `stair_house.gd` (apartment houses), `interior_materials.gd` (`in_*` materials, `shaders/interior*.gdshader`), `kit_services.gd` (autoloads looked up at run time) |
| Manager | `world/landmarks/landmark_manager.gd/.tscn`, GameWorld extension |
| South Quarter | `world/landmarks/south/*.gd` (12 places), list + lots + old location ids: `data/districts/landmarks_south_quarter.gd` |
| Station | `world/landmarks/station_building.gd` (ground floor), `station/station_wings.gd` (everything else), `station/station_mesh.gd`, `station/station_stand.gd` (the whole station as one Landmark for the tools) |
| Headquarters | `world/landmarks/downtown/main_headquarters.gd` (lot 56 x 56 m; not placed: downtown agent) |
| Tools | `tools/reach/reach_check.gd`, `world/landmarks/test/landmark_shot.gd`, `world_shot.gd`, `tools/audio_synth/synth_landmark_audio.py` |

## How to write a landmark
Local frame: front centre at the origin, front looks to +Z, the building goes toward -Z, ground y 0, lot slab / sidewalk 0.15, interior floor 0.16.
```gdscript
class_name CornerBank
extends Landmark
static func get_size() -> Vector2: return Vector2(24.0, 30.0)          # lot: width, depth
static func get_height() -> float: return 9.0                          # far box
static func get_spots() -> Dictionary[StringName, Vector3]:            # -> loc_<id>_<spot>; "door" is required
	return {&"door": Vector3(0.0, 0.16, 1.2), &"hall": Vector3(0.0, 0.16, -6.0), &"vault": Vector3(6.0, -3.2, -12.0)}
static func get_ground_holes() -> Array[Rect2]: return [Rect2(-8.0, -20.0, 18.0, 12.0)]  # all below y 0 lies inside
func _build_landmark() -> void:                                        # may run on a worker thread
	var k: InteriorKit = make_kit(7)
	k.begin_storey(0, 0.16, 3.6)                                       # index, floor y, clear height
	k.room(&"hall", Rect2(-11.0, -16.0, 22.0, 16.0), {"floor": &"in_floor_marble", "wall": &"in_marble_wall", "level": 0.8, "day": 0.3})
	k.opening(&"door", Vector2(0.0, 0.0), 1.8, {"id": &"front", "style": &"glass"})
	k.opening(&"window", Vector2(-6.0, 0.0), 2.0)
	k.build_storey(0.0)
	k.enter(&"hall"); k.lamp(&"panel", Vector2(0.0, -6.0)); k.put(&"counter", Vector3(0.0, 0.0, -9.0), 0.0, {"w": 6.0})
	k.put_wall(&"shelf", &"left", -5.0, {"goods": &"files"})
	k.enter_outside(0.16); k.roof(Rect2(-11.0, -16.0, 22.0, 16.0), 4.1)
```
1. Rooms are rectangles per storey; edges that touch share one wall, an edge that touches nothing is an outside wall (0.3 m,
   inside the rectangle; `wall_t`). L-shapes: `replace_room`. A cabin in a hall: `"partition": &"hall"`. Things for a room somebody else built: `zone_only`.
2. `put()`, `interact()`, `label()`, `lamp()` count y from the present floor; `door()`, `ladder()`, `rail()`, `deck()`,
   `roof()`, `box()`, `sign_board()`, `emblem()` take absolute y. Pieces look to +Z; `put_wall` turns them.
3. Stairs: `stairs_u(rect, ...)` with `ceiling_hole` below and `floor_hole` above; ramps up to 37 degrees; leave 1.2 m free in front.
   Upper floors nobody enters: `facade_block`. Interiors behind such a facade: rooms with `"facade": &""` and `fake_window`.
4. Passages at least 1.1 m between furniture. Mark `cover()` and `hide_spot()`.
5. Things that change: `begin_set(id, shown)` ... `end_set()`; then state `"set:<id>"`. Own switches: `_apply_state()`.
   Places that open bit by bit give `get_open_states()` (used by the reach checker and tests).
6. No autoload names (the generator loads these scripts with `-s`): `KitServices`. No `tr()` or meshes in `_build_landmark()`; use
   `label()` / `sign_board()` with keys and `deferred(callable)`. Main-thread work: `_on_landmark_ready()`.
7. List it in `data/districts/landmarks_<district>.gd` / the layout's `landmarks`, then check:
```bash
godot --headless --path . -s res://tools/reach/reach_check.gd -- --landmark=res://world/landmarks/<...>.gd   # [--map=1] [--all=<dir>]
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy --resolution 1280x720 \
  -s res://world/landmarks/test/landmark_shot.gd -- --landmark=res://... --out=/tmp/x [--view=a,b] [--night=1] [--cut=1] [--count=1] [--state=lights:off]
#  in the real world: -s res://world/landmarks/test/world_shot.gd -- --out=/tmp/w --cam="x,y,z,lx,ly,lz;..." [--count=1]
```
Copy `south/shaul_grocery.gd` (simple), `warehouse_st9.gd` (hall, cabins, yard), `house_st11.gd` (cellar, tunnel), `towers_st6.gd` (`StairHouse`), `main_headquarters.gd` (storeys, lift, phases).

## API for missions and systems
```gdscript
var places := LandmarkManager.find(get_tree())
var lm: Landmark = places.require(&"warehouse_st9", true)       # stays until release(id)
var door: LandmarkDoor = lm.get_door(&"back")                   # .lock_handler = true + signal lock_used -> mini game -> .unlock(&"pick")
places.set_state(&"warehouse_st9", &"lights", "off")            # on | dim | off | blackout; "lights:<room>", "door:<id>", "set:<id>"; saved
places.get_spot(&"flat_st7", &"window")                         # Transform3D, also while it isn't built
lm.get_markers(InteriorKit.GROUP_COVER); lm.get_patrols(); lm.get_interactable(&"power_panel"); lm.get_links()
```
Doors: hinged, double, sliding, roller, vault; locks: key (`key_flag` in GameState), `lockpick_kit`, `battering_ram`. People open unlocked doors.
States of single places: bowling `party`; club sets `old / renovated / radio_base`; house door `secret`; `flat_st7` signal `creaked`.

**Station** (`world.station`): `set_room_built(id, bool)` for every room id of `station_rooms.tres` (boards, dust, dark -> furniture, light, open
door), `rooms_built`, `room_changed`; `set_run_down(false)` = after 0.4 (sign lit, planks off, office in use; follows `mission_completed`),
`set_floor_power(-1..2, on)`, `set_sign_lit`, `get_power_panel()`, `get_parking_places()` (4 / 10 / 20), `get_room_point(id)` + `get_room_ids()` (all
storeys, also `loc_station_room_<id>`), `connect_terminals(handler)`, signal `wings_ready` / `finish_wings()`. Without a `StationOps` autoload it follows `EconomySystem.purchase_made`.
Chairs in group `camera_wall_seats` open the camera wall. Father's photo, medal case, evidence board wall: storey 1.

**Headquarters**: state `phase` = `abandoned` (4.10) / `half` (5.8-5.9) / `restored` (5.10), `wing:academy`, `wing:achievements`; keys = GameState flag
`main_hq_keys`; ceremony spots `stairs_top`, `stairs_mayor`, `podium`, `crowd*`; living map table (`update_map`).

## Verified
| Check | Result |
|---|---|
| `reach_check` on all 14 (station with every room, HQ restored) | every spot reached, 0.1-1.6 s each |
| `tools/ci/test_parallel.sh 2` | 526 passed, 0 failed |
| New tests: `test_landmarks_kit` (11), `test_landmarks_south` (17), `test_landmark_manager` (7), `test_station_wings` (12) | walls and openings, locks, lift, ladder and stairs with the real officer and keys, states over unload and JSON, ground open over cellars and solid in the street, sight lines of 0.2 and 1.6 |
| `python3 tools/content_check.py` | 0 findings, 0 warnings |
| Every `get_views()` picture of the 14 places looked at (114, day / night / states) | xvfb, Compatibility |
| Thread build | longest step on the main thread under 40 ms headless; mesh budget 2.5 ms per frame |

Draw calls (default preset, same camera, before -> after): station front 584 -> 652, yard 852 -> 973, lobby 628 -> 691. The rest there is chunks and traffic.

## Known limits
- Not measured on the family's PC. The street views above are over 500 draw calls already without landmarks.
- Upper windows of the station and headquarters are pictures (`fake_window`), one can't look out there. Cells have no opening doors.
- The lift moves its cab in one step while the doors are shut. The monitor walls inside rooms are pictures until one sits down.
- The kennel, gym and so on hold no people or dogs: `StationPeople` / officers may use `get_room_point()`.
- The harbour and district sub-stations are only remembered here (their district agents build them). Bought headquarters wings have no shop item yet.
- At most 31 light zones per kit (share one with `"zone"`). Sounds are synthesized, not listened to.

## Edits outside my area
`world/generator/world_materials.gd` (routes `in_*`), `core/components/interactable.gd` (height check), `actors/player/player_controller.gd` (height check, `start_ladder_climb`),
`world/game/game_world.gd` (`add_location`, `loc_station_basement` -> fuse box room, all station rooms), `data/world/game_world_extensions.tres`,
`world/generator/district_layout_south.gd`, `district_generator.gd` (landmark lots, holes, far boxes), regenerated layout / chunks / HLOD, `world/landmarks/police_station.gd`
(roof hole, garage opening, back windows), `station_monitor_seat.gd` (group), `landmark.gd`, `CREDITS.md`, `localization/`.

## For the merge
1. City: its generator replaces mine; keep `data/districts/landmarks_south_quarter.gd` (it calls `apply_lots` / `apply_locations`), regenerate the chunks, then run `test_landmark_manager`.
2. Stage, `m_0_4.gd`: the panel is in the real basement now. In `places()`:
   `&"panel": at(&"loc_station_room_power_panel", Vector3(-0.8, 0.0, 0.0), -90.0)`, `&"panel_front": at(&"loc_station_room_power_panel", Vector3.ZERO, 90.0)`,
   `&"buddy_panel": at(&"loc_station_room_power_panel", Vector3(0.9, 0.0, 0.7), 100.0)`; drop the prop's `model` (the fuse box is there); in `_lights_on` call
   `world.station.set_floor_power(-1..2, true)` with the lamps, `set_run_down(false)` last. Props of 0.2 / 0.3 / 1.1-1.10 that stand for walls, shelves or doors can go: use the spots.
3. Station agent: `station.connect_terminals(use)` once in `StationTerminals.setup()` makes the desks upstairs work. Its lab table and camp bed may stay.
4. Save flags to set: `main_hq_keys` (4.10 on, 5.7 off, 5.8 on).
