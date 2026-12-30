class_name SpecialHud
extends CanvasLayer
## What the officer sees in a boat, in the helicopter and with the drone (partF table "what changes in a vehicle"):
## speed, compass, hull and searchlight, the wind arrow in a storm; height, speed, the small horizon, light, camera and
## the tracked car; battery, height, distance and signal of the drone with its cross hair. Drawn by one Control.

const LAYER_INDEX: int = 17
const NAVY: Color = Color(0.043, 0.075, 0.145, 0.78)
const SILVER: Color = Color(0.78, 0.8, 0.84)
const DIM: Color = Color(0.5, 0.55, 0.62)
const GOLD: Color = Color(0.92, 0.72, 0.28)
const RED: Color = Color(0.95, 0.25, 0.2)
const GREEN: Color = Color(0.3, 0.85, 0.42)
const ORANGE: Color = Color(1.0, 0.58, 0.12)
const BLUE: Color = Color(0.3, 0.55, 1.0)
## Room of the minimap in the bottom right corner (as DriveHud).
const MAP_WIDTH: float = 176.0
const EDGE: float = 22.0
const REFRESH_S: float = 0.05
## The compass strip stands a little right of the middle: the rank panel fills the top left.
const COMPASS_SHIFT: float = 50.0

var link: SpecialVehiclesLink = null
var panel: Panel2 = null
var _refresh_s: float = 0.0


class Panel2:
	extends Control
	var boat: Boat = null
	var heli: Helicopter = null
	var drone: Drone = null
	var title: Font = null
	var bold: Font = null
	var small: Font = null
	var t: float = 0.0

	func _draw() -> void:
		if boat != null:
			_boat()
		elif heli != null:
			_heli()
		elif drone != null:
			_drone()

	func _text(font: Font, text: String, at: Vector2, size_px: int, color: Color, center: bool = true) -> void:
		var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
		draw_string(font, at + Vector2(-w * 0.5 if center else 0.0, float(size_px) * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)

	func _box(rect: Rect2) -> void:
		draw_rect(rect, NAVY)
		draw_rect(rect, Color(1, 1, 1, 0.12), false, 1.5)

	func _bar(rect: Rect2, ratio: float, color: Color) -> void:
		draw_rect(rect, Color(1, 1, 1, 0.13))
		draw_rect(Rect2(rect.position, Vector2(rect.size.x * clampf(ratio, 0.0, 1.0), rect.size.y)), color)

	func _lamp(at: Vector2, on: bool, color: Color, key: String) -> void:
		draw_circle(at, 5.0, color if on else Color(1, 1, 1, 0.16))
		_text(small, tr(key), at + Vector2(0.0, 17.0), 12, SILVER if on else DIM)

	## Round gauge with the speed inside.
	func _speed(c: Vector2, speed: float, top: float) -> void:
		draw_circle(c, 78.0, NAVY)
		draw_arc(c, 78.0, 0.0, TAU, 48, Color(1, 1, 1, 0.12), 2.0, true)
		var a0: float = PI * 0.75
		draw_arc(c, 68.0, a0, PI * 2.25, 40, Color(1, 1, 1, 0.14), 6.0, true)
		var u: float = clampf(speed / top, 0.0, 1.0)
		if u > 0.01:
			draw_arc(c, 68.0, a0, lerpf(a0, PI * 2.25, u), 40, SILVER.lerp(ORANGE, smoothstep(0.7, 1.0, u)), 6.0, true)
		_text(title, str(roundi(speed)), c + Vector2(0.0, -6.0), 44, Color.WHITE)
		_text(small, tr("AIR_HUD_KMH"), c + Vector2(0.0, 26.0), 13, DIM)

	## Compass strip in the top middle: letters and degrees.
	func _compass(heading_deg: float) -> void:
		var w: float = 300.0
		var c: Vector2 = Vector2(size.x * 0.5 + COMPASS_SHIFT, 34.0)
		_box(Rect2(c.x - w * 0.5, c.y - 18.0, w, 36.0))
		var names: Dictionary[int, String] = {0: "AIR_HUD_N", 90: "AIR_HUD_E", 180: "AIR_HUD_S", 270: "AIR_HUD_W"}
		for d: int in range(0, 360, 15):
			var off: float = wrapf(float(d) - heading_deg, -180.0, 180.0)
			if absf(off) > 58.0:
				continue
			var x: float = c.x + off / 58.0 * w * 0.48
			if names.has(d):
				_text(bold, tr(names[d]), Vector2(x, c.y), 17, GOLD if d == 0 else Color.WHITE)
			else:
				draw_line(Vector2(x, c.y - (7.0 if d % 45 == 0 else 4.0)), Vector2(x, c.y + (7.0 if d % 45 == 0 else 4.0)), DIM, 1.5)
		draw_colored_polygon(PackedVector2Array([Vector2(c.x - 6.0, c.y + 24.0), Vector2(c.x + 6.0, c.y + 24.0), Vector2(c.x, c.y + 15.0)]), GOLD)

	func _wind(c: Vector2, at: Vector3, heading_deg: float) -> void:
		var wind: Vector3 = SpecialWeather.get_wind(at, WaterProbe.now())
		if wind.length() < 5.5:
			return
		var deg: float = rad_to_deg(atan2(wind.x, -wind.z)) - heading_deg
		var d: Vector2 = Vector2.from_angle(deg_to_rad(deg - 90.0))
		draw_circle(c, 24.0, NAVY)
		var tint: Color = ORANGE if wind.length() > 10.0 else SILVER
		draw_line(c - d * 14.0, c + d * 12.0, tint, 3.0, true)
		draw_colored_polygon(PackedVector2Array([c + d * 18.0, c + d * 8.0 + d.orthogonal() * 6.0, c + d * 8.0 - d.orthogonal() * 6.0]), tint)
		_text(small, tr("AIR_HUD_WIND"), c + Vector2(0.0, 35.0), 12, DIM)

	func _boat() -> void:
		var c: Vector2 = Vector2(size.x - MAP_WIDTH - EDGE * 2.0 - 78.0, size.y - EDGE - 78.0)
		_speed(c, absf(boat.get_speed_kmh()), boat.spec.max_speed_kmh * 1.05)
		var hull: float = boat.hull_health / 100.0
		_bar(Rect2(c.x - 42.0, c.y + 44.0, 84.0, 5.0), hull, GREEN if hull > 0.6 else (ORANGE if hull > 0.3 else RED))
		if boat.engine_dead:
			_text(bold, tr("BOAT_HUD_ENGINE_DEAD"), c + Vector2(0.0, 58.0), 13, RED)
		elif boat.flood > 0.05:
			_bar(Rect2(c.x - 42.0, c.y + 53.0, 84.0, 5.0), boat.flood, BLUE)
		if boat.searchlight != null:
			_lamp(Vector2(c.x - 104.0, c.y + 30.0), boat.searchlight.on, GOLD, "AIR_HUD_LIGHT")
		if boat.spec.has_siren:
			_lamp(Vector2(c.x - 104.0, c.y - 14.0), boat.is_siren_on(), RED if fposmod(t, 0.5) < 0.25 else BLUE, "BOAT_HUD_SIREN")
		if boat.tow_rope != null:
			_lamp(Vector2(c.x - 104.0, c.y - 58.0), true, GREEN, "BOAT_HUD_TOW")
		var heading: float = fposmod(boat.get_heading_deg(), 360.0)
		_compass(heading)
		_wind(Vector2(size.x * 0.5 + COMPASS_SHIFT + 194.0, 34.0), boat.global_position, heading)

	func _heli() -> void:
		var c: Vector2 = Vector2(size.x - MAP_WIDTH - EDGE * 2.0 - 78.0, size.y - EDGE - 78.0)
		_speed(c, heli.get_speed_kmh(), 190.0)
		# Horizon: tilts with the machine.
		var h: Vector2 = c + Vector2(-172.0, 0.0)
		var a: Vector2 = heli.get_attitude()
		draw_circle(h, 62.0, Color(0.16, 0.3, 0.5, 0.85))
		var tilt: Vector2 = Vector2.from_angle(a.y)
		var mid: Vector2 = h + Vector2(0.0, a.x * 90.0)
		# The earth below the horizon line: a piece of the round glass.
		var down: Vector2 = tilt.orthogonal() * -1.0
		if down.y < 0.0:
			down = -down
		var offset: float = clampf((mid - h).dot(down) / 61.0, -1.0, 1.0)
		if offset < 0.98:
			var half: float = acos(offset)
			var ground: PackedVector2Array = PackedVector2Array()
			for i: int in 25:
				ground.append(h + Vector2.from_angle(down.angle() + lerpf(-half, half, float(i) / 24.0)) * 61.0)
			draw_colored_polygon(ground, Color(0.34, 0.25, 0.16, 0.9))
		draw_line(mid - tilt * 54.0, mid + tilt * 54.0, Color.WHITE, 2.0, true)
		draw_line(h + Vector2(-26.0, 0.0), h + Vector2(-9.0, 0.0), GOLD, 3.0)
		draw_line(h + Vector2(9.0, 0.0), h + Vector2(26.0, 0.0), GOLD, 3.0)
		draw_circle(h, 2.5, GOLD)
		draw_arc(h, 62.0, 0.0, TAU, 48, Color(0.05, 0.08, 0.14), 4.0, true)
		# Height.
		var box: Rect2 = Rect2(h.x - 158.0, h.y - 40.0, 84.0, 80.0)
		_box(box)
		_text(title, str(roundi(heli.get_altitude_m())), box.get_center() + Vector2(0.0, -8.0), 32, Color.WHITE)
		_text(small, tr("AIR_HUD_HEIGHT"), box.get_center() + Vector2(0.0, 22.0), 12, DIM)
		# Over the horizon glass: the prompt in the middle of the screen stays free.
		_lamp(h + Vector2(-24.0, -98.0), heli.searchlight != null and heli.searchlight.on, GOLD, "AIR_HUD_LIGHT")
		_lamp(h + Vector2(34.0, -98.0), heli.view == Helicopter.View.BELLY, GREEN, "AIR_HUD_CAMERA")
		if not heli.is_ready_to_fly():
			_bar(Rect2(c.x - 42.0, c.y + 46.0, 84.0, 5.0), heli.engine, GOLD)
		elif heli.auto_landing:
			_text(bold, tr("AIR_HUD_LANDING"), c + Vector2(0.0, 48.0), 13, GREEN)
		_compass(fposmod(180.0 - rad_to_deg(heli.get_heading()), 360.0))
		_wind(Vector2(size.x * 0.5 + COMPASS_SHIFT + 194.0, 34.0), heli.global_position, fposmod(180.0 - rad_to_deg(heli.get_heading()), 360.0))
		if heli.view == Helicopter.View.BELLY:
			_cross(GREEN)
			_text(small, "x%.1f" % (AircraftNumbers.HELI_ZOOM.x / heli.belly_camera.fov), size * 0.5 + Vector2(0.0, 74.0), 14, GREEN)
		_track(heli.tracked, heli.global_position)

	## Frame round the tracked target with its distance.
	func _track(target: Node3D, from: Vector3) -> void:
		var camera: Camera3D = get_viewport().get_camera_3d()
		if not is_instance_valid(target) or camera == null or camera.is_position_behind(target.global_position):
			return
		var p: Vector2 = camera.unproject_position(target.global_position + Vector3.UP * 0.8)
		var r: float = clampf(900.0 / maxf(camera.global_position.distance_to(target.global_position), 5.0) * 45.0 / camera.fov, 14.0, 90.0)
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var k: Vector2 = p + q * r
			draw_line(k, k - Vector2(q.x * r * 0.4, 0.0), ORANGE, 2.0)
			draw_line(k, k - Vector2(0.0, q.y * r * 0.4), ORANGE, 2.0)
		_text(small, tr("AIR_HUD_METERS") % roundi(from.distance_to(target.global_position)), p + Vector2(0.0, r + 14.0), 13, ORANGE)

	func _cross(color: Color) -> void:
		var c: Vector2 = size * 0.5
		for d: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
			draw_line(c + d * 8.0, c + d * 22.0, color, 1.6)
		draw_circle(c, 1.8, color)
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var k: Vector2 = c + q * Vector2(170.0, 110.0)
			draw_line(k, k - Vector2(q.x * 28.0, 0.0), Color(color, 0.7), 2.0)
			draw_line(k, k - Vector2(0.0, q.y * 28.0), Color(color, 0.7), 2.0)

	func _drone() -> void:
		var tint: Color = Color(1.0, 0.85, 0.6) if drone.thermal else Color(0.72, 0.95, 0.82)
		_cross(tint)
		var battery: float = drone.get_battery()
		var red: bool = battery < AircraftNumbers.DRONE_LOW_BATTERY
		var y: float = size.y - 78.0
		var box: Rect2 = Rect2(size.x * 0.5 - 250.0, y - 22.0, 500.0, 62.0)
		_box(box)
		# Battery as a cell with its time left.
		var cell: Rect2 = Rect2(box.position.x + 18.0, y - 6.0, 78.0, 24.0)
		draw_rect(cell, SILVER, false, 2.0)
		draw_rect(Rect2(cell.end.x + 1.0, cell.position.y + 7.0, 4.0, 10.0), SILVER)
		if not red or fposmod(t, 0.8) < 0.5:
			draw_rect(Rect2(cell.position + Vector2(3.0, 3.0), Vector2((cell.size.x - 6.0) * battery, cell.size.y - 6.0)), RED if red else (ORANGE if battery < 0.45 else GREEN))
		_text(bold, "%d:%02d" % [int(drone.battery_s) / 60, int(drone.battery_s) % 60], cell.get_center() + Vector2(0.0, 26.0), 14, RED if red else SILVER)
		var cols: Array[Array] = [
			[str(roundi(drone.get_altitude_m())), "AIR_HUD_HEIGHT", Color.WHITE],
			[str(roundi(drone.get_distance_m())), "AIR_HUD_DISTANCE", ORANGE if drone.get_distance_m() > AircraftNumbers.DRONE_WARN_RANGE_M else Color.WHITE],
			[str(roundi(drone.get_speed_kmh())), "AIR_HUD_KMH", Color.WHITE],
		]
		for i: int in cols.size():
			var x: float = box.position.x + 158.0 + 92.0 * float(i)
			_text(title, cols[i][0], Vector2(x, y), 26, cols[i][2])
			_text(small, tr(cols[i][1]), Vector2(x, y + 25.0), 12, DIM)
		# Signal: four steps.
		var s: float = drone.get_signal()
		for i: int in 4:
			var on: bool = s > float(i) * 0.25 + 0.02
			draw_rect(Rect2(box.end.x - 66.0 + 12.0 * float(i), y + 14.0 - 7.0 * float(i + 1), 8.0, 7.0 * float(i + 1)), (GREEN if s > 0.5 else ORANGE) if on else Color(1, 1, 1, 0.15))
		_text(small, tr("AIR_HUD_SIGNAL"), Vector2(box.end.x - 44.0, y + 25.0), 12, DIM)
		if drone.thermal:
			_text(bold, tr("AIR_HUD_THERMAL"), Vector2(size.x * 0.5, 84.0), 18, tint)
		if drone.mode == Drone.Mode.RETURN:
			_text(bold, tr("AIR_HUD_RETURN"), Vector2(size.x * 0.5, 108.0), 18, ORANGE)
		elif drone.mode == Drone.Mode.LAND:
			_text(bold, tr("AIR_HUD_LANDING"), Vector2(size.x * 0.5, 108.0), 18, RED if battery <= 0.0 else GREEN)
		_compass(fposmod(180.0 - rad_to_deg(drone.get_heading()), 360.0))
		_wind(Vector2(size.x * 0.5 + COMPASS_SHIFT + 194.0, 34.0), drone.global_position, fposmod(180.0 - rad_to_deg(drone.get_heading()), 360.0))
		if drone.mode == Drone.Mode.FOLLOW:
			_track(drone.target, drone.global_position)


func _init() -> void:
	name = "SpecialHud"
	layer = LAYER_INDEX


func _ready() -> void:
	panel = Panel2.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.title = UIManager.get_font(&"ui_black")
	panel.bold = UIManager.get_font(&"ui_bold")
	panel.small = UIManager.get_font(&"ui")
	add_child(panel)
	visible = false


func _process(delta: float) -> void:
	_refresh_s -= delta
	panel.t += delta
	if _refresh_s > 0.0 or link == null:
		return
	_refresh_s = REFRESH_S
	panel.boat = link.vehicle as Boat
	panel.heli = link.vehicle as Helicopter
	panel.drone = link.drone
	visible = panel.boat != null or panel.heli != null or panel.drone != null
	if visible:
		panel.queue_redraw()
