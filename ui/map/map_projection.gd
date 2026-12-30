class_name MapProjection
extends RefCounted
## World <-> map-pixel math shared by the city map, the tablet map tab and the minimap.
## World: x = east, z = south (north = -Z). The map is drawn north-up (rotation 0): world +x -> screen right,
## world +z -> screen down. The minimap turns with the player: rotation = -heading, so the way the player
## faces points up. Every function is pure, so the tests can check the numbers.

## World point (x, z) shown at the middle of the view.
var center: Vector2 = Vector2.ZERO
## Zoom: screen pixels per world metre.
var pixels_per_meter: float = 0.25
## Turn of the map in radians (0 = north up; Vector2.rotated convention, screen y down = clockwise).
var rotation: float = 0.0
## Size of the view in pixels.
var view_size: Vector2 = Vector2(512.0, 512.0)


## Screen position (pixels, inside the view) of the world point [param world_xz] (x, z).
func world_to_map(world_xz: Vector2) -> Vector2:
	return view_size * 0.5 + ((world_xz - center) * pixels_per_meter).rotated(rotation)


## Screen position of a 3D world position (y ignored).
func world3_to_map(world_position: Vector3) -> Vector2:
	return world_to_map(Vector2(world_position.x, world_position.z))


## World point (x, z) under the screen position [param map_point].
func map_to_world(map_point: Vector2) -> Vector2:
	return center + (map_point - view_size * 0.5).rotated(-rotation) / maxf(pixels_per_meter, 0.000001)


## The same mapping as a transform (world x, z -> pixels), for nodes and meshes in world metres.
func world_transform() -> Transform2D:
	var t: Transform2D = Transform2D(rotation, Vector2.ONE * pixels_per_meter, 0.0, Vector2.ZERO)
	t.origin = view_size * 0.5 - t.basis_xform(center)
	return t


## Screen length of [param meters] world metres.
func meters_to_pixels(meters: float) -> float:
	return meters * pixels_per_meter


## World rectangle (x, z) that holds everything visible in the view (rotation included).
func visible_world_rect() -> Rect2:
	var half_diag: float = (view_size * 0.5).length() / maxf(pixels_per_meter, 0.000001)
	return Rect2(center - Vector2(half_diag, half_diag), Vector2(half_diag, half_diag) * 2.0)


## Zooms by [param factor] keeping the world point under [param map_point] in place, inside
## [param min_ppm] .. [param max_ppm].
func zoom_at(map_point: Vector2, factor: float, min_ppm: float, max_ppm: float) -> void:
	var before: Vector2 = map_to_world(map_point)
	pixels_per_meter = clampf(pixels_per_meter * factor, min_ppm, max_ppm)
	var after: Vector2 = map_to_world(map_point)
	center += before - after


## Moves the view by [param screen_delta] pixels (dragging the map moves the world with the mouse).
func pan_pixels(screen_delta: Vector2) -> void:
	center -= screen_delta.rotated(-rotation) / maxf(pixels_per_meter, 0.000001)


## Keeps the centre inside [param bounds] (world x, z).
func clamp_center(bounds: Rect2) -> void:
	center = Vector2(clampf(center.x, bounds.position.x, bounds.end.x), clampf(center.y, bounds.position.y, bounds.end.y))


## Zoom that shows all of [param world_rect] inside the view (with [param margin_px] pixels around).
static func fit_pixels_per_meter(world_rect: Rect2, view: Vector2, margin_px: float = 0.0) -> float:
	var usable: Vector2 = Vector2(maxf(view.x - margin_px * 2.0, 1.0), maxf(view.y - margin_px * 2.0, 1.0))
	var size: Vector2 = Vector2(maxf(world_rect.size.x, 1.0), maxf(world_rect.size.y, 1.0))
	return minf(usable.x / size.x, usable.y / size.y)


## Compass heading of a facing direction: 0 = north (-Z), PI/2 = east (+X), clockwise positive.
static func heading_of(forward: Vector3) -> float:
	return atan2(forward.x, -forward.z)


## Heading of a node's facing (its -Z axis, the Godot forward).
static func heading_of_basis(basis: Basis) -> float:
	return heading_of(-basis.z)


## Map rotation that makes [param heading] point up on the screen (the minimap).
static func rotation_for_heading(heading: float) -> float:
	return -heading


## Screen angle (for draw_set_transform) of an arrow pointing along [param heading] on a map turned by
## [param map_rotation]. An arrow drawn pointing up (0, -1) must be rotated by this angle.
static func arrow_angle(heading: float, map_rotation: float) -> float:
	return heading + map_rotation


## Minimap zoom for a speed: [param near_ppm] when standing, [param far_ppm] at [param full_speed_kmh] and more.
static func zoom_for_speed(speed_kmh: float, near_ppm: float, far_ppm: float, full_speed_kmh: float) -> float:
	var t: float = clampf(absf(speed_kmh) / maxf(full_speed_kmh, 0.001), 0.0, 1.0)
	return lerpf(near_ppm, far_ppm, t)


## Point on the edge of a circle of [param radius] around [param origin] in the direction of [param target]
## (for an off-screen marker on the round minimap). Returns the target itself when it is inside.
static func clamp_to_circle(origin: Vector2, target: Vector2, radius: float) -> Vector2:
	var offset: Vector2 = target - origin
	if offset.length() <= radius:
		return target
	return origin + offset.normalized() * radius
