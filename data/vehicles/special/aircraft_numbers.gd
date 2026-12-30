class_name AircraftNumbers
extends RefCounted
## Every number of the helicopters, the drone and the small planes (partD, partE 6.7, partF). [proposal] unless a plan
## part gives it.

# --- Helicopter ------------------------------------------------------------------------------------------------
const HELI_FORWARD_MPS: float = 52.0
const HELI_BACK_MPS: float = 14.0
const HELI_SIDE_MPS: float = 16.0
const HELI_UP_MPS: float = 8.0
const HELI_DOWN_MPS: float = 6.0
const HELI_ACCEL: float = 6.5
const HELI_BRAKE: float = 7.5
const HELI_LIFT_ACCEL: float = 5.0
const HELI_YAW_RATE: float = 1.25
const HELI_CEILING_M: float = 240.0
const HELI_START_S: float = 5.0
const HELI_STOP_S: float = 7.0
## Lower than this above the ground the pilot assistant slows the descent.
const HELI_FLARE_M: float = 7.0
const HELI_TOUCH_MPS: float = 0.9
const HELI_AVOID_S: float = 1.3
const HELI_CRUISE_M: float = 48.0
const HELI_WIND_SHARE: float = 0.2
## Rotor wash: pushes people and blows dust this far, when lower than that.
const WASH_RADIUS_M: float = 15.0
const WASH_HEIGHT_M: float = 14.0
const WASH_PUSH_MPS: float = 1.9
const HELI_ZOOM: Vector2 = Vector2(55.0, 9.0)
## Call by radio: with / without the pad on the station's roof, stay over the place (partD, partE).
const HELI_ARRIVE_WITH_PAD_S: float = 60.0
const HELI_ARRIVE_WITHOUT_PAD_S: float = 180.0
const HELI_STAY_S: float = 180.0
## The hovering police helicopter holds the private one down inside this space over / in front of it.
const BLOCK_RADIUS_M: float = 17.0
const BLOCK_HEIGHT_M: Vector2 = Vector2(1.0, 16.0)
const FOX_START_S: float = 75.0

# --- Drone (partE: 3 minutes, 400 m, charges in the car in 60 s) ------------------------------------------------
const DRONE_BATTERY_S: float = 180.0
const DRONE_BATTERY_LONG_S: float = 270.0
const DRONE_CHARGE_S: float = 60.0
const DRONE_RANGE_M: float = 400.0
const DRONE_WARN_RANGE_M: float = 330.0
const DRONE_LOW_BATTERY: float = 0.2
const DRONE_SPEED_MPS: float = 14.0
const DRONE_CLIMB_MPS: float = 5.0
const DRONE_ACCEL: float = 11.0
const DRONE_YAW_RATE: float = 2.0
const DRONE_CEILING_M: float = 120.0
const DRONE_WIND_SHARE: float = 0.35
## Wind costs battery: share per m/s.
const DRONE_WIND_DRAIN: float = 0.04
const DRONE_SEE_M: float = 90.0
const DRONE_THERMAL_M: float = 140.0
const DRONE_FOV: float = 72.0

# --- Small plane -------------------------------------------------------------------------------------------------
const PLANE_TAXI_MPS: float = 6.0
const PLANE_LIFT_OFF_MPS: float = 28.0
const PLANE_RUN_ACCEL: float = 2.4
const PLANE_BRAKE: float = 4.2
const PLANE_CRUISE_MPS: float = 45.0
const PLANE_APPROACH_MPS: float = 31.0
const PLANE_GLIDE: float = 0.075
const PLANE_CLIMB: float = 0.13
const PLANE_TURN_RATE: float = 0.5
const PLANE_LOOK_AHEAD_M: float = 95.0
const PROP_RADIUS_M: float = 1.5
const PROP_AHEAD_M: float = 2.6
const PROP_START_S: float = 4.0
