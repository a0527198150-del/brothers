# Hand-off: vehicle (stage 0)

> Newer: `docs/handoff/cars.md` (all vehicles, drivers, chases, fleet). This file: stage 0.

Author: vehicle agent, 2026-12-12/13. Godot 4.7.2, Compatibility renderer, Jolt physics.
Owned folders: `vehicles/`, `audio/sfx/`, `audio/ambience/`, `tools/audio_synth/`, `shaders/vehicle_*`,
plus `tests/unit/test_vehicle_*.gd`, `localization/parts/vehicle.csv`, `docs/screenshots/vehicle_*.png`.

## What was built

| Piece | Files |
|---|---|
| Police car (drivable) | `vehicles/police_car.tscn` (one node) + `police_car.gd` (`PoliceCar`, extends `VehicleBody3D`) |
| Look of the police car | `vehicles/police_car_builder.gd` (`PoliceCarBuilder`), `vehicles/vehicle_mesh_kit.gd` (`VehicleMeshKit`) |
| Driving numbers | `vehicles/vehicle_tuning.gd` (`VehicleTuning`, Resource with every gameplay number, all [proposal]) |
| Engine + gearbox logic | `vehicles/vehicle_drivetrain.gd` (`VehicleDrivetrain`, pure logic) |
| Light-bar flash patterns | `vehicles/siren_light_pattern.gd` (`SirenLightPattern`, pure functions) |
| Car sounds | `vehicles/vehicle_audio.gd` (`VehicleAudio`) |
| Chase camera | `vehicles/vehicle_chase_camera.gd` (`VehicleChaseCamera`) |
| Shared mesh cache | `vehicles/vehicle_cache.gd` (`VehicleCache`, metadata on the root window, freed with the tree) |
| Traffic car (no physics) | `vehicles/traffic_car.tscn` + `traffic_car.gd` (`TrafficCar`), `shaders/vehicle_light.gdshader` |
| Test ground | `vehicles/test/vehicle_test.tscn` + `vehicle_test.gd` |
| Sounds (synthesized) | `tools/audio_synth/synth_vehicle_audio.py` → 16 WAVs in `audio/sfx/`, 2 in `audio/ambience/` |
| Tests | `tests/unit/test_vehicle_police_car.gd`, `test_vehicle_logic.gd`, `test_vehicle_traffic_car.gd`, `test_vehicle_audio_files.gd` (18 tests) |
| Strings | `localization/parts/vehicle.csv` (14 keys, prefix `CAR_`) |
| Screenshots | `docs/screenshots/vehicle_day.png`, `vehicle_night.png`, door close-ups `vehicle_door.png` (driver side), `vehicle_door_right.png` |

### The police car

- Body built in code from side profiles extruded across the car (with tumblehome and real wheel arches)
  plus boxes and cylinders, merged into ONE mesh with one surface per material (shared by every police car;
  materials are per car so the lights animate per car). Black hood, fenders, trunk and bumpers; white doors
  and roof; dark glass greenhouse; black B-pillars, mirrors, rocker strip, door seams, chrome handles;
  black push bar; plates; driver-side A-pillar spotlight; antenna; silver hubcaps.
- Emblem: a 128 px texture drawn in code – silver shield, police cap on top (navy crown, black visor,
  silver cap badge), crossed rifle (steel barrel, wood stock) and pistol (steel slide, dark grip) – 0.36 m,
  on both front doors; the text "משטרת טרומדוור" (key `CAR_DOOR_TEXT`) as a Label3D on both sides
  (font `UIManager.get_font(&"ui_black")`), readable from outside, single-sided, placed per side so the
  door seam falls between the two words.
- Roof light bar: red modules on the driver side (+X), blue on the passenger side, two lamp groups per
  colour; patterns by tone (alternating triple flash, wig-wag, quad flash, triple + steady burn); two
  shadowless OmniLights (red/blue) light the street (weak by day, stronger at night); "reduced flashing"
  option (slower, half bright) for the accessibility setting of partF §12.
- Head lamps emissive (brighter at night) + two shadowless SpotLight3D only when `night_factor > 0.3`
  or `set_headlights_forced(true)`; tail lamps, brake lamps (brake pedal), reverse lamps (in reverse).
- Draw calls: body 13 surfaces + 4 wheels × 3 + 2 door labels ≈ 27 (one hero car; traffic uses TrafficCar).

### Driving model (VehicleBody3D + `VehicleDrivetrain`, numbers in `VehicleTuning`)

- Rear-wheel drive, 1750 kg, low custom centre of mass. 4-speed automatic (3.1 / 2.0 / 1.45 / 1.1, final
  3.55) with torque-converter stall, torque curve 300–400 N·m, upshift 5400 rpm, downshift 2300 rpm,
  0.28 s shifts with a torque cut (the rpm drop is heard). Measured: 0 → 52.6 km/h in 3.0 s.
- Speed governor at 170 km/h (fades over the last 8 km/h); reverse up to 35 km/h (hold S when stopped).
- Brakes as real forces split 62/38 front/rear (converted to VehicleWheel3D impulses per physics tick),
  a hold brake when stopped, handbrake locks the rear and drops rear grip to 45 % → slides and 180s.
- Speed-sensitive steering (0.6 rad at a standstill → 0.1 rad at 140 km/h) with a steering speed.
- Anti-roll torque (roll angle + roll rate), downforce ∝ v², air drag ∝ v², rolling resistance ∝ v,
  light yaw damping only while sliding sideways (not with the handbrake).
- Grip × 0.8 on a fully wet road (reads `TimeWeather.wetness` every 0.25 s; partE §6.1).
- Camera (C cycles): near chase, far chase, hood. Chase = top-level SpringArm3D rig (probe sphere,
  world layer only, the car excluded), FOV 70° → 85° at 150 km/h, light shake above 100 km/h,
  look back (`look_back`, MMB / R3) flips the view instantly.

### Sounds (all original, synthesized by `tools/audio_synth/synth_vehicle_audio.py`, Python stdlib only)

22050 Hz, 16-bit mono. Loops are seamless (whole modulation cycles, phase-aligned carriers, circular
filters/echo/events) and carry a RIFF `smpl` loop chunk, so Godot imports them as forward loops over the
whole file (checked by a test). Re-run: `python3 tools/audio_synth/synth_vehicle_audio.py` (about 10 s,
deterministic seeds; `--only siren_wail,horn` for a subset).

| File | What |
|---|---|
| `audio/sfx/siren_wail.wav` | wail (יבבה): 620 → 1380 Hz rise/fall, one 4 s cycle; square-ish driver, horn-speaker band, street slap-back |
| `audio/sfx/siren_yelp.wav` | yelp (יאפ): same sweep at ~3.8 per second |
| `audio/sfx/siren_hilo.wav` | hi-lo (היי-לו): 965 / 745 Hz, 0.55 s each |
| `audio/sfx/siren_rumbler.wav` | rumbler (רועם): 128 → 262 Hz low sweep with throb |
| `audio/sfx/horn.wav` | car horn loop (two buzzy tones 410 + 520 Hz) – plays while H is held |
| `audio/sfx/air_horn.wav` | air-horn blast (three low brassy tones, pitch bend at the start) – hold H |
| `audio/sfx/engine_idle/low/mid/high.wav` | V8-like exhaust at 800 / 1800 / 3200 / 5200 rpm: 8 uneven pulses per 2 revolutions, two banks with their own pipe resonance, combustion grit, muffler; cross-faded (equal power, log rpm) and pitched by `VehicleAudio` |
| `audio/sfx/tire_skid.wav` | tire squeal loop (wobbling partials + band noise + chatter) |
| `audio/sfx/radio_click_on.wav`, `radio_click_off.wav` | radio key-up click; release click + 0.5 s squelch |
| `audio/sfx/radio_static.wav` | short static burst with crackle |
| `audio/sfx/car_door_open.wav`, `car_door_close.wav` | latch clicks, hinge creak / heavy door thud + trim rattle |
| `audio/ambience/rain_loop.wav` | 6 s rain: hiss, body, ~320 far drops/s and close fat drops |
| `audio/ambience/city_night_loop.wav` | 10 s distant city at night: traffic rumble, far cars passing, faint mains hum |

Players: AudioStreamPlayer3D, doppler off, inverse-distance attenuation; engine/horn/skid/doors on
`Vehicles`, sirens and air horn on `Sirens`. With the `Dummy` audio driver (headless runs) players keep a
logical play state only, so scripted runs that quit leave no playback in the AudioServer (that printed
"resources still in use" at exit before).

## API for the world / menu / on-foot agents

### `PoliceCar` (`res://vehicles/police_car.tscn`, extends VehicleBody3D, forward = +Z, origin on the ground)

```gdscript
signal siren_changed(on: bool, tone: int)     # F / R; tone: 0 lights only, 1 wail, 2 yelp, 3 hi-lo, 4 rumbler
signal exit_requested                         # E while driving (stage 0: only the signal)
signal gear_changed(gear: int)                # -1 reverse, 1..4
signal horn_used(air_horn: bool)
signal camera_mode_changed(mode: int)         # 0 near chase, 1 far chase, 2 hood
enum SirenTone { LIGHTS_ONLY, WAIL, YELP, HI_LO, RUMBLER }
enum CameraMode { CHASE_NEAR, CHASE_FAR, HOOD }
@export var tuning: VehicleTuning             # null -> defaults
@export var start_controlled: bool
@export var available_tones: Array[int]       # owned tones (garage / rank unlocks, partD); R cycles these
var reduced_flashing: bool                    # accessibility setting
func set_controlled(value: bool) -> void      # player input on/off; false = idle + handbrake, camera released
func is_controlled() -> bool
func set_drive_input(throttle: float, brake: float, steer: float, handbrake: bool) -> void  # AI drivers (steer + = left)
func get_speed_kmh() -> float                 # signed (negative in reverse)
func get_rpm() -> float
func get_gear() -> int
func set_siren(on: bool) -> void
func is_siren_on() -> bool
func set_siren_tone(tone: int) -> void        # ignored if not in available_tones
func cycle_siren_tone() -> void
func get_siren_tone() -> int
func get_siren_tone_key() -> String           # CAR_SIREN_* key for the HUD
func set_headlights_forced(on: bool) -> void
func get_camera() -> Camera3D                 # active car camera
func set_camera_mode(mode: int) -> void
func play_door_sound(opening: bool) -> void   # for entering / leaving
func get_skid_amount() -> float
```

Inputs read only while `controlled` (shared keys stay safe): `throttle`, `brake`, `steer_left`,
`steer_right`, `handbrake`, `siren_toggle`, `siren_tone`, `horn` (hold ≥ `Constants.INPUT_HOLD_THRESHOLD_S`
= air horn), `vehicle_camera`, `look_back`, `exit_vehicle`. Physics: layer `vehicles`, mask world +
vehicles + characters. The car reads `TimeWeather.night_factor` and `.wetness` itself.

### `TrafficCar` (`res://vehicles/traffic_car.tscn`, Node3D, no physics, forward = +Z)

```gdscript
enum Variant { SEDAN, TAXI }
@export var variant: int
@export var paint_color: Color                # sedan only; TrafficCar.SEDAN_COLORS has 7 sensible colours
func set_variant(value: int) -> void          # 0 sedan, 1 yellow taxi with roof sign
func set_paint_color(color: Color) -> void
func set_brake_lights(on: bool) -> void
func get_draw_call_count() -> int             # 6 (paint, glass, trim+tires, chrome, head, tail)
```
Meshes are shared per variant; head/tail lamps brighten at night by themselves through the
`night_factor` shader global (no per-car script work). Wheels do not spin. Move it with your own
path/curve logic; for the near-physics bubble (`Constants.TRAFFIC_PHYSICS_RADIUS_M`) add your own
collider or swap to a physics car.

### Other reusable pieces
- `VehicleAudio` (Node3D): `update_engine(rpm, on_load, delta)`, `set_siren(on, tone)`, `set_horn(on)`,
  `play_air_horn()`, `set_skid(amount, speed_kmh, delta)`, `play_door(opening)`, static `band_weights(rpm)`.
  A future AI police car or the menu fly-over can reuse it.
- `SirenLightPattern.levels(pattern, t, reduced) -> Vector4` and `pattern_for_tone(tone)`.
- `VehicleTuning`: one Resource per vehicle type (jeep, armoured car… later: new `.tres` files).

## How to run and see it

```bash
cd /home/user/brothers-game
godot --headless --path . --import
godot --headless --path . --quit-after 180 res://vehicles/test/vehicle_test.tscn      # clean, no output
godot --headless --path . -s res://tests/run_tests.gd -- vehicle                      # only the 18 vehicle tests
godot --path . res://vehicles/test/vehicle_test.tscn                                  # drive it (window)
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy \
    res://vehicles/test/vehicle_test.tscn -- --capture=day --out=/tmp/<you>/vehicle_day.png   # or night, door, door_right
```
Test ground keys: W/S gas and brake (S from a stop = reverse), A/D steer, Space handbrake, F siren, R tone,
H horn (hold = air horn), C camera, MMB look back, N day/night (test scene only), E exit signal.
The test ground has cones (rigid bodies), two ramps, three parked traffic cars and two sodium lamps at night.

## What was verified (commands and results, run in `/tmp/vehicle/proj`)

| Check | Result |
|---|---|
| `godot --headless --path . --import` | exit 0, no errors, no warnings; every loop WAV imported with `loop_mode` forward, `loop_end` = file length |
| `godot --headless --path . --quit-after 180 res://vehicles/test/vehicle_test.tscn` | no errors, no warnings, no leaks at exit |
| `godot --headless --path . -s res://tests/run_tests.gd` | 54 passed, 0 failed (36 foundation + 18 vehicle); only the foundation's expected `missing.wav` warning |
| Same tests with every `debug/gdscript/warnings/*` set to error (except `return_value_discarded`, which the foundation's own code trips) and with the UNmerged `strings.csv` | 18 vehicle tests passed; vehicle scripts import with no warning; the door-text test prints a note and checks that the label uses the `CAR_DOOR_TEXT` key (it checks for Hebrew once the strings are merged) |
| Driving with simulated input (test) | throttle 3 s → 52.6 km/h (gear 1, 4148 rpm); brake 2 s → < 35 % of that; steer left turns left; brake from a stop → reverse gear, moving backwards |
| Siren (test) | F on → wail + sound, R → yelp loop playing, wraps to lights only (silent), F off; 6 `siren_changed` events; unowned tones refused |
| Other tests | parked car settles on 4 wheels; E → `exit_requested`; C → far → hood, camera released when not controlled; wet grip = 80 %; spots on at night, off by day; gearbox up/down shifts, shift torque cut, governor, steering falloff, equal-power engine cross-fade, flash patterns; traffic car ≤ 6 draw calls, taxi, brake lights |
| Loop seams (offline, Python) | jump at every loop point is inside the file's normal sample-step range (no click) |
| Engine spectrum (offline DFT) | strongest peaks at the firing frequency of each band (54 / 120 / 214 / 346 Hz) plus sub-harmonics |
| `python3 tools/content_check.py` | 0 findings, 0 warnings |
| Screenshots (xvfb, llvmpipe) | `vehicle_day.png`, `vehicle_night.png`, `vehicle_door.png`, `vehicle_door_right.png` – looked at; reads as a black-and-white US cruiser (black hood/fenders/trunk, white doors and roof, push bar, red/blue light bar glowing at night); door text right-to-left and readable on both sides |

## Known problems / not done (stage 0)

- No damage stages, no blown tyres, no PIT logic, no interior siren muffling, no wipers/raindrops on glass,
  no driver-seat camera with hands and mirrors (partE §6.5): the third camera is a hood camera.
- No difficulty-based stability levels yet (one light yaw damping; `stability_yaw_nm_per_kg = 0` turns it off).
- Surface grip per material (partA table) is not read yet: only global wetness. A world agent can scale
  `wheel_friction_slip` per surface later (or expose a hook).
- The camera follows in `_process`; at 30 fps cap with 60 Hz physics this is smooth here. If the lead turns
  on physics interpolation project-wide, nothing needs to change.
- Engine/siren sounds were judged by analysis (spectra, seams), not by ear: no sound card on this machine.
  Please listen on Windows and tune `VehicleAudio` volumes / the synth parameters if needed.
- Not run on Windows; performance of the hero car (≈27 draw calls, 2 spots + 2 omnis at night) not
  measured on the target iGPU.

## For the lead to merge

1. Strings: `localization/parts/vehicle.csv` (14 keys `CAR_*`), then `python3 tools/merge_strings.py`
   and `godot --headless --path . --import`. Without the merge the door text shows the key (the tests
   still pass and print a note).
2. CREDITS.md: "Vehicle, siren, horn, engine, tire, radio-click, door, rain and city-night sounds:
   original, synthesized for this game by `tools/audio_synth/synth_vehicle_audio.py` (no samples)."
   The badge texture and all vehicle meshes are procedural (no external assets).
3. Radio clicks for AudioDirector: if no audio agent provides `res://audio/radio/radio_open.wav` /
   `radio_close.wav`, copy `audio/sfx/radio_click_on.wav` → `audio/radio/radio_open.wav` and
   `audio/sfx/radio_click_off.wav` → `audio/radio/radio_close.wav` (AudioDirector then wraps every line).
4. No new autoloads, project settings, input actions or constants are required. (The test scene reads the
   physical N key directly for day/night; it is test-only.)
5. Optional: the world agent can use `TrafficCar` as-is for `Constants.STAGE0_TRAFFIC_CAR_COUNT` cars and
   instance `police_car.tscn` with `start_controlled = true` on the stage-0 street.
