class_name RailNumbers
extends RefCounted
## Every number of the freight line and the red line (partA "trains"). [proposal] unless partA gives it.

# --- Freight (partA: 12 cars, diesel engine, 40 km/h, every 8 real minutes, about a minute at the Water Junction,
# about 4 minutes from the yard to the junction) -----------------------------------------------------------------
const FREIGHT_CARS: int = 12
const FREIGHT_MAX_MPS: float = 40.0 / 3.6
const FREIGHT_YARD_MPS: float = 3.0
const FREIGHT_CLIMB_MPS: float = 6.2
const FREIGHT_PORT_MPS: float = 5.0
const FREIGHT_ACCEL: float = 0.32
const FREIGHT_BRAKE: float = 0.45
const FREIGHT_INTERVAL_S: float = 480.0
const JUNCTION_STOP_S: float = 60.0
## The slow zones: this far from the yard end, then up to the far side of the East Bridge.
const YARD_ZONE_M: float = 460.0
const CLIMB_ZONE_M: float = 830.0
const PORT_ZONE_M: float = 260.0
## Hours in which only closed box cars run (more smuggling at night).
const NIGHT_FROM_H: float = 21.0
const NIGHT_TO_H: float = 5.0
const CURVE_RADIUS_M: float = 55.0
const CAR_GAP_M: float = 1.15
const SHOW_DISTANCE_M: float = 430.0
const HIDE_DISTANCE_M: float = 500.0
const CROSSING_CLOSE_S: float = 11.0
const CROSSING_OPEN_S: float = 2.0
const PUSH_LOOKAHEAD_M: float = 3.5
const WARN_S: float = 5.0
const HORN_BEFORE_CROSSING_M: float = 95.0

# --- Red line (partA: 3 red cars, every 3 real minutes each way, 20 s per stop) ----------------------------------
const METRO_CARS: int = 3
const METRO_MAX_MPS: float = 15.0
const METRO_CURVE_MPS: float = 6.5
const METRO_ACCEL: float = 1.0
const METRO_BRAKE: float = 1.0
const METRO_INTERVAL_S: float = 180.0
const METRO_DWELL_S: float = 20.0
const METRO_TURN_S: float = 40.0
const METRO_DOOR_S: float = 1.4
const METRO_CHIME_BEFORE_S: float = 3.0
const METRO_CURVE_RADIUS_M: float = 24.0
const METRO_TRACK_HALF_GAP_M: float = 1.9
const METRO_SHOW_DISTANCE_M: float = 260.0
const METRO_HIDE_DISTANCE_M: float = 320.0
const METRO_PASSENGERS_DAY: int = 8
const METRO_PASSENGERS_RUSH: int = 12
const METRO_PASSENGERS_NIGHT: int = 3
## Share of the passengers on the low graphics level (each one costs draw calls).
const METRO_LOW_SHARE: float = 0.6
const RUSH_HOURS: Array[Vector2] = [Vector2(7.5, 9.0), Vector2(16.5, 18.5)]

# --- Runaway wagon (side mission of the industrial area) ----------------------------------------------------------
const RUNAWAY_GRAVITY: float = 9.81
const RUNAWAY_FRICTION: float = 0.0035
const RUNAWAY_BRAKE_MPS2: float = 1.5
const RUNAWAY_MAX_MPS: float = 11.0
const HAND_BRAKE_HOLD_S: float = 3.0
