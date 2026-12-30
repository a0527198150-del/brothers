class_name KerbWalk
extends RefCounted
## Lets a walking capsule go up a kerb (CLAUDE.md streets: 15 cm) without a jump: the round foot of the capsule touches
## the edge of the kerb at an angle that move_and_slide() takes for a wall. The steeper limit makes it a slope he rises
## over smoothly. Walls stay walls. Call once after the capsule was made: [code]KerbWalk.allow(self, CAPSULE_RADIUS)[/code]

## Highest edge he walks over (m).
const KERB_M: float = 0.17
const MAX_ANGLE_DEG: float = 76.0
const SNAP_M: float = 0.22


static func allow(body: CharacterBody3D, capsule_radius: float) -> void:
	body.floor_max_angle = maxf(body.floor_max_angle, get_angle(capsule_radius))
	body.floor_snap_length = maxf(body.floor_snap_length, SNAP_M)


## The angle at which a ball of [param radius] meets an edge KERB_M high.
static func get_angle(radius: float) -> float:
	return minf(acos(clampf(1.0 - KERB_M / maxf(radius, 0.05), -1.0, 1.0)), deg_to_rad(MAX_ANGLE_DEG))
