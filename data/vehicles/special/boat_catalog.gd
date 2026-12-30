class_name BoatCatalog
extends RefCounted
## The boats of the game and their numbers (partE §6.6 and table §6.8: speed / handling / durability on the 1-10
## scale; km/h, metres and kg are ours [proposal]). One BoatSpec per kind, cached.

const POLICE: StringName = &"police_boat"
## The old borrowed boat of the harbour police (mission 3.4 until the end of chapter 3).
const HARBOR_POLICE: StringName = &"harbor_boat"
const SMUGGLER: StringName = &"smuggler_boat"
const FISHING: StringName = &"fishing_boat"
const TOUR: StringName = &"tour_boat"
const DINGHY: StringName = &"dinghy"
const BARGE: StringName = &"barge"
const YACHT: StringName = &"yacht"
const ESCORT: StringName = &"escort_boat"
const KINDS: Array[StringName] = [POLICE, HARBOR_POLICE, SMUGGLER, FISHING, TOUR, DINGHY, BARGE, YACHT, ESCORT]


## The numbers of [param kind] (the police boat's for an unknown kind, with a warning).
static func get_spec(kind: StringName) -> BoatSpec:
	var key: StringName = StringName("boat_spec_%s" % kind)
	var cached: Variant = VehicleCache.get_value(key)
	if cached is BoatSpec:
		return cached
	var s: BoatSpec = _create(kind)
	VehicleCache.set_value(key, s)
	return s


static func _create(kind: StringName) -> BoatSpec:
	var s: BoatSpec = BoatSpec.new()
	s.id = kind
	s.name_key = "BOAT_%s" % String(kind).to_upper()
	match kind:
		POLICE:
			# Speed 7, handling 6, durability 6; searchlight, marine horn, 2 seats for arrested people.
			s.length_m = 9.6
			s.beam_m = 3.1
			s.draft_m = 0.55
			s.freeboard_m = 1.0
			s.sheer_m = 0.5
			s.deck_y = 0.32
			s.mass_kg = 4200.0
			s.max_speed_kmh = 76.0
			s.accel = 2.6
			s.turn_deg_s = 36.0
			s.bow_start = 0.5
			s.bow_power = 2.4
			s.hull_paint = &"hull_police"
			s.stripe_paint = &"stripe_silver"
			s.bottom_paint = &"antifoul_dark"
			s.helm = Vector3(-0.5, 0.32, 0.4)
			s.seats = [Vector3(0.6, 0.32, 0.2), Vector3(0.95, 0.32, -2.6), Vector3(-0.95, 0.32, -2.6),
					Vector3(0.95, 0.32, -1.7), Vector3(-0.95, 0.32, -1.7)]
			s.arrest_seats = 2
			s.has_siren = true
			s.has_searchlight = true
			s.searchlight_position = Vector3(-0.35, 2.78, 0.95)
			s.has_life_ring = true
			s.has_tow_bar = true
			s.engine_position = Vector3(0.0, 0.45, -4.75)
			s.engine_size = Vector3(1.7, 1.3, 0.9)
			s.engine_count = 2
			s.air_draft_m = 3.6
			s.wind_area_m2 = 14.0
		HARBOR_POLICE:
			# 5 / 5 / 5: old and small.
			s.length_m = 7.4
			s.beam_m = 2.7
			s.draft_m = 0.55
			s.freeboard_m = 0.9
			s.sheer_m = 0.45
			s.deck_y = 0.25
			s.mass_kg = 2700.0
			s.max_speed_kmh = 52.0
			s.accel = 1.7
			s.throttle_lag_s = 1.1
			s.turn_deg_s = 30.0
			s.durability = 5.0
			s.plane_kmh = 24.0
			s.hull_paint = &"hull_white"
			s.stripe_paint = &"stripe_blue"
			s.helm = Vector3(-0.4, 0.25, 0.35)
			s.seats = [Vector3(0.55, 0.25, 0.3), Vector3(0.8, 0.25, -1.9), Vector3(-0.8, 0.25, -1.9)]
			s.arrest_seats = 1
			s.has_siren = true
			s.has_searchlight = true
			s.searchlight_position = Vector3(0.0, 2.45, 1.0)
			s.has_life_ring = true
			s.has_tow_bar = true
			s.engine_position = Vector3(0.0, 0.4, -3.65)
			s.engine_size = Vector3(0.8, 1.2, 0.8)
			s.air_draft_m = 3.0
			s.wind_area_m2 = 9.0
			s.camera_distance = 9.5
			s.wake_size = 0.8
		SMUGGLER:
			# 9 / 6 / 4: faster than the police boat on a calm sea, slower in waves. No lights.
			s.length_m = 10.6
			s.beam_m = 2.6
			s.draft_m = 0.45
			s.freeboard_m = 0.75
			s.sheer_m = 0.35
			s.deck_y = 0.2
			s.bow_start = 0.34
			s.bow_power = 1.8
			s.stem_rake_m = 1.7
			s.mass_kg = 3300.0
			s.max_speed_kmh = 94.0
			s.accel = 3.6
			s.throttle_lag_s = 0.45
			s.turn_deg_s = 33.0
			s.lateral_drag = 0.7
			s.durability = 4.0
			s.wave_loss = 0.62
			s.hull_paint = &"hull_black"
			s.stripe_paint = &"hull_grey"
			s.bottom_paint = &"antifoul_dark"
			s.deck_paint = &"rubber_black"
			s.helm = Vector3(-0.35, 0.2, -0.9)
			s.seats = [Vector3(0.45, 0.2, -0.9), Vector3(0.5, 0.2, -2.2), Vector3(-0.5, 0.2, -2.2)]
			s.engine_position = Vector3(0.0, 0.45, -5.25)
			s.engine_size = Vector3(1.8, 1.3, 0.9)
			s.engine_count = 3
			s.engine_low = "boat_outboard"
			s.engine_high = "boat_outboard"
			s.lights_on = false
			s.air_draft_m = 1.7
			s.wind_area_m2 = 7.0
			s.camera_distance = 12.0
			s.wake_size = 1.1
		ESCORT:
			s.length_m = 7.6
			s.beam_m = 2.5
			s.draft_m = 0.45
			s.freeboard_m = 0.7
			s.sheer_m = 0.35
			s.deck_y = 0.2
			s.stem_rake_m = 1.2
			s.mass_kg = 2200.0
			s.max_speed_kmh = 78.0
			s.accel = 3.2
			s.throttle_lag_s = 0.45
			s.turn_deg_s = 40.0
			s.durability = 4.0
			s.wave_loss = 0.45
			s.hull_paint = &"hull_grey"
			s.stripe_paint = &"hull_black"
			s.bottom_paint = &"antifoul_dark"
			s.deck_paint = &"rubber_black"
			s.helm = Vector3(-0.3, 0.2, -0.3)
			s.seats = [Vector3(0.45, 0.2, -1.5), Vector3(0.0, 0.2, 1.5)]
			s.engine_position = Vector3(0.0, 0.42, -3.75)
			s.engine_size = Vector3(1.2, 1.2, 0.8)
			s.engine_count = 2
			s.engine_low = "boat_outboard"
			s.engine_high = "boat_outboard"
			s.air_draft_m = 1.9
			s.wind_area_m2 = 6.0
			s.wake_size = 0.8
		FISHING:
			s.length_m = 11.5
			s.beam_m = 3.9
			s.draft_m = 1.1
			s.freeboard_m = 1.15
			s.sheer_m = 0.95
			s.deck_y = 0.5
			s.bow_start = 0.5
			s.bow_power = 2.6
			s.stem_rake_m = 0.9
			s.mass_kg = 9500.0
			s.max_speed_kmh = 24.0
			s.reverse_kmh = 8.0
			s.accel = 0.8
			s.throttle_lag_s = 1.6
			s.turn_deg_s = 17.0
			s.lateral_drag = 1.6
			s.plane_kmh = 0.0
			s.durability = 7.0
			s.wave_loss = 0.3
			s.hull_paint = &"hull_blue_old"
			s.stripe_paint = &"hull_white"
			s.deck_paint = &"wood_plank"
			s.helm = Vector3(0.0, 0.5, 1.15)
			s.seats = [Vector3(0.9, 0.5, -2.2), Vector3(-0.9, 0.5, -2.9), Vector3(0.8, 0.5, -4.0)]
			s.engine_position = Vector3(0.0, 0.9, -0.6)
			s.engine_size = Vector3(1.3, 0.8, 1.4)
			s.air_draft_m = 6.2
			s.wind_area_m2 = 20.0
			s.camera_distance = 14.0
			s.camera_height = 3.6
			s.wake_size = 0.7
		TOUR:
			s.length_m = 17.0
			s.beam_m = 4.6
			s.draft_m = 0.9
			s.freeboard_m = 1.05
			s.sheer_m = 0.4
			s.deck_y = 0.45
			s.bow_start = 0.68
			s.bow_power = 2.6
			s.stem_rake_m = 1.1
			s.mass_kg = 19000.0
			s.max_speed_kmh = 18.0
			s.reverse_kmh = 6.0
			s.accel = 0.45
			s.throttle_lag_s = 2.2
			s.turn_deg_s = 10.0
			s.lateral_drag = 1.8
			s.plane_kmh = 0.0
			s.durability = 8.0
			s.hull_paint = &"hull_white"
			s.stripe_paint = &"stripe_red"
			s.deck_paint = &"deck_teak"
			s.helm = Vector3(0.0, 0.45, 5.0)
			for row: int in 6:
				for x: float in [1.35, 0.6, -0.6, -1.35]:
					s.seats.append(Vector3(x, 0.45, 3.0 - 1.35 * float(row)))
			s.passengers = 12
			s.engine_position = Vector3(0.0, 0.5, -7.6)
			s.engine_size = Vector3(1.8, 0.9, 1.2)
			s.air_draft_m = 3.8
			s.wind_area_m2 = 40.0
			s.rail_m = 0.45
			s.camera_distance = 20.0
			s.camera_height = 4.5
			s.wake_size = 0.8
		DINGHY:
			s.length_m = 4.3
			s.beam_m = 2.0
			s.draft_m = 0.28
			s.freeboard_m = 0.42
			s.sheer_m = 0.22
			s.deck_y = 0.08
			s.bow_start = 0.55
			s.bow_power = 2.4
			s.stem_rake_m = 0.4
			s.mass_kg = 420.0
			s.max_speed_kmh = 38.0
			s.reverse_kmh = 8.0
			s.accel = 2.4
			s.throttle_lag_s = 0.4
			s.turn_deg_s = 48.0
			s.lateral_drag = 0.7
			s.plane_kmh = 17.0
			s.durability = 4.0
			s.wave_loss = 0.5
			s.hull_paint = &"rubber_grey"
			s.stripe_paint = &"rubber_black"
			s.bottom_paint = &"rubber_black"
			s.deck_paint = &"wagon_deck"
			s.helm = Vector3(0.45, 0.08, -1.35)
			s.seats = [Vector3(0.0, 0.08, 0.5), Vector3(0.0, 0.08, -0.5)]
			s.engine_position = Vector3(0.0, 0.42, -2.2)
			s.engine_size = Vector3(0.5, 0.9, 0.6)
			s.engine_low = "boat_outboard"
			s.engine_high = "boat_outboard"
			s.air_draft_m = 1.6
			s.wind_area_m2 = 3.0
			s.lights_on = false
			s.camera_distance = 6.8
			s.camera_height = 1.9
			s.wake_size = 0.35
		BARGE:
			s.length_m = 34.0
			s.beam_m = 9.0
			s.draft_m = 1.4
			s.freeboard_m = 1.1
			s.sheer_m = 0.0
			s.deck_y = 0.85
			s.box_hull = true
			s.mass_kg = 240000.0
			s.max_speed_kmh = 10.0
			s.reverse_kmh = 3.0
			s.accel = 0.12
			s.throttle_lag_s = 4.0
			s.turn_deg_s = 3.5
			s.lateral_drag = 2.4
			s.plane_kmh = 0.0
			s.durability = 10.0
			s.wave_loss = 0.1
			s.hull_paint = &"hull_red_ship"
			s.stripe_paint = &"hull_ship_dark"
			s.deck_paint = &"steel_dark"
			s.helm = Vector3(0.0, 3.05, -13.4)
			s.engine_position = Vector3(0.0, 1.0, -16.0)
			s.engine_size = Vector3(4.0, 1.6, 1.6)
			s.air_draft_m = 6.4
			s.wind_area_m2 = 60.0
			s.camera_distance = 34.0
			s.camera_height = 8.0
			s.wake_size = 0.6
		YACHT:
			# "The Black Wave": 6 / 3 / 8.
			s.length_m = 26.0
			s.beam_m = 6.2
			s.draft_m = 1.3
			s.freeboard_m = 2.1
			s.sheer_m = 0.8
			s.deck_y = 1.25
			s.bow_start = 0.45
			s.bow_power = 2.0
			s.stem_rake_m = 3.2
			s.stern_share = 0.94
			s.mass_kg = 62000.0
			s.max_speed_kmh = 62.0
			s.reverse_kmh = 9.0
			s.accel = 1.0
			s.throttle_lag_s = 1.8
			s.turn_deg_s = 13.0
			s.lateral_drag = 1.1
			s.plane_kmh = 38.0
			s.plane_pitch_deg = 3.0
			s.durability = 8.0
			s.wave_loss = 0.18
			s.hull_paint = &"hull_black"
			s.stripe_paint = &"stripe_silver"
			s.bottom_paint = &"antifoul_dark"
			s.deck_paint = &"deck_teak"
			s.helm = Vector3(-0.6, 1.25, 3.4)
			s.seats = [Vector3(1.6, 1.25, -9.0), Vector3(-1.6, 1.25, -9.0), Vector3(0.0, 1.25, -5.0)]
			s.engine_position = Vector3(0.0, 0.6, -12.6)
			s.engine_size = Vector3(4.2, 1.8, 1.4)
			s.engine_health = 400.0
			s.engine_count = 2
			s.rail_m = 0.45
			s.air_draft_m = 7.6
			s.wind_area_m2 = 70.0
			s.camera_distance = 28.0
			s.camera_height = 6.5
			s.wake_size = 1.8
		_:
			push_warning("BoatCatalog: unknown boat %s" % kind)
	return s
