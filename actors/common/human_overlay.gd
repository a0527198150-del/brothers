class_name HumanOverlay
extends RefCounted
## Upper-body poses laid over a HumanModel's walk / idle / crouch: holding and firing weapons, throwing,
## looking through binoculars, carrying a shield ... Used through HumanModel.overlay (+ aim_pitch, overlay_t).
## Angles are degrees in HumanModel's convention (x > 0 raises an arm forward; model faces -Z).

enum Kind { NONE, READY_PISTOL, AIM_PISTOL, READY_LONG, AIM_LONG, RELOAD_PISTOL, RELOAD_LONG, BATON_READY,
		BATON_SWING, SPRAY, SHIELD, SHIELD_AIM, THROW_READY, THROW, BINOCULARS, CAMERA, TORCH, COVER_EYES, RAM,
		RAM_SWING, BLIND_OVER, HOLD_ARM, COVERED, WRITE }

const CHEST: int = HumanMeshBuilder.Bone.CHEST
const SPINE: int = HumanMeshBuilder.Bone.SPINE
const HIPS: int = HumanMeshBuilder.Bone.HIPS
const HEAD: int = HumanMeshBuilder.Bone.HEAD
const NECK: int = HumanMeshBuilder.Bone.NECK
const ARM_L: int = HumanMeshBuilder.Bone.UPPER_ARM_L
const FOREARM_L: int = HumanMeshBuilder.Bone.FOREARM_L
const HAND_L: int = HumanMeshBuilder.Bone.HAND_L
const ARM_R: int = HumanMeshBuilder.Bone.UPPER_ARM_R
const FOREARM_R: int = HumanMeshBuilder.Bone.FOREARM_R
const HAND_R: int = HumanMeshBuilder.Bone.HAND_R


## Writes the overlay [param kind] into the target angles and returns them. [param pitch_deg] = where he aims
## (up is positive), [param t] = progress 0..1 of a swing, a throw or a reload.
static func apply(target: PackedVector3Array, kind: int, pitch_deg: float, t: float) -> PackedVector3Array:
	if kind == Kind.NONE:
		return target
	# The trunk leans when he runs or crouches: the arms hang on it, so the lean is taken out again.
	var lean: float = target[HIPS].x + target[SPINE].x + target[CHEST].x
	var level: float = pitch_deg - lean
	target[CHEST].y = -target[HIPS].y
	match kind:
		Kind.READY_PISTOL:
			_arm(target, false, Vector3(30.0 - lean, 18.0, 4.0), 32.0)
			_arm(target, true, Vector3(34.0 - lean, -30.0, -4.0), 36.0)
		Kind.AIM_PISTOL:
			_arm(target, false, Vector3(86.0 + level, 15.0, 0.0), 4.0)
			_arm(target, true, Vector3(80.0 + level, -27.0, 0.0), 12.0)
			target[HEAD] = Vector3(level * 0.55, 0.0, 0.0)
		Kind.READY_LONG:
			_arm(target, false, Vector3(8.0 - lean, 0.0, 16.0), 62.0)
			_arm(target, true, Vector3(36.0 - lean, -34.0, -6.0), 46.0)
			target[HAND_R] = Vector3(-34.0, 0.0, 0.0)
		Kind.AIM_LONG:
			_arm(target, false, Vector3(52.0 + level, 8.0, 14.0), 40.0)
			_arm(target, true, Vector3(70.0 + level, -30.0, 0.0), 22.0)
			target[HAND_R] = Vector3(-2.0, 0.0, -14.0)
			target[HEAD] = Vector3(level * 0.5 - 4.0, 0.0, -4.0)
		Kind.RELOAD_PISTOL:
			var dip: float = sin(clampf(t, 0.0, 1.0) * PI)
			_arm(target, false, Vector3(48.0 - lean, 16.0, 6.0), 52.0)
			_arm(target, true, Vector3(44.0 - lean - dip * 40.0, -24.0 + dip * 14.0, -4.0), 58.0 - dip * 20.0)
			target[HEAD] = Vector3(-14.0, 0.0, 0.0)
		Kind.RELOAD_LONG:
			var dip_long: float = sin(clampf(t, 0.0, 1.0) * PI)
			_arm(target, false, Vector3(30.0 - lean, 4.0, 16.0), 50.0)
			_arm(target, true, Vector3(48.0 - lean - dip_long * 42.0, -34.0 + dip_long * 16.0, -4.0), 52.0)
			target[HAND_R] = Vector3(-6.0, 0.0, 0.0)
			target[HEAD] = Vector3(-12.0, 0.0, 0.0)
		Kind.BATON_READY:
			_arm(target, false, Vector3(36.0 - lean, -8.0, 22.0), 96.0)
			_arm(target, true, Vector3(42.0 - lean, -12.0, -10.0), 66.0)
		Kind.BATON_SWING:
			var k: float = clampf(t, 0.0, 1.0)
			var swing: float = smoothstep(0.25, 0.75, k)
			_arm(target, false, Vector3(lerpf(128.0, 48.0, swing) - lean, lerpf(-28.0, 34.0, swing), 10.0), lerpf(70.0, 12.0, swing))
			_arm(target, true, Vector3(40.0 - lean, -12.0, -10.0), 66.0)
			target[CHEST].y += lerpf(-16.0, 20.0, swing)
		Kind.SPRAY:
			_arm(target, false, Vector3(84.0 + level, 10.0, 0.0), 6.0)
			_arm(target, true, Vector3(46.0 - lean, -26.0, -6.0), 60.0)
		Kind.SHIELD:
			_arm(target, true, Vector3(44.0 - lean, 12.0, -10.0), 52.0)
			_arm(target, false, Vector3(24.0 - lean, 12.0, 6.0), 46.0)
		Kind.SHIELD_AIM:
			_arm(target, true, Vector3(46.0 - lean, 12.0, -10.0), 50.0)
			_arm(target, false, Vector3(84.0 + level, 2.0, 4.0), 6.0)
			target[HEAD] = Vector3(level * 0.5, 0.0, 0.0)
		Kind.THROW_READY:
			_arm(target, false, Vector3(108.0 - lean, -40.0, 24.0), 82.0)
			_arm(target, true, Vector3(78.0 - lean, -6.0, -8.0), 8.0)
			target[CHEST].y -= 24.0
		Kind.THROW:
			var out: float = smoothstep(0.1, 0.7, clampf(t, 0.0, 1.0))
			_arm(target, false, Vector3(lerpf(112.0, 58.0, out) - lean, lerpf(-40.0, 22.0, out), 12.0), lerpf(82.0, 6.0, out))
			_arm(target, true, Vector3(lerpf(78.0, 20.0, out) - lean, -6.0, -8.0), 20.0)
			target[CHEST].y += lerpf(-24.0, 20.0, out)
		Kind.BINOCULARS, Kind.CAMERA:
			_arm(target, false, Vector3(62.0 - lean + pitch_deg * 0.5, 10.0, 26.0), 112.0)
			_arm(target, true, Vector3(62.0 - lean + pitch_deg * 0.5, -10.0, -26.0), 112.0)
			target[HAND_R] = Vector3(-40.0, 0.0, -18.0)
			target[HAND_L] = Vector3(-40.0, 0.0, 18.0)
			target[HEAD] = Vector3(pitch_deg * 0.5, 0.0, 0.0)
		Kind.TORCH:
			_arm(target, true, Vector3(40.0 - lean, -6.0, -10.0), 72.0)
		Kind.COVER_EYES:
			_arm(target, false, Vector3(60.0 - lean, 34.0, 10.0), 124.0)
			_arm(target, true, Vector3(60.0 - lean, -34.0, -10.0), 124.0)
			target[HEAD] = Vector3(-24.0, sin(t * TAU) * 14.0, 0.0)
		Kind.RAM:
			_arm(target, false, Vector3(18.0 - lean, 20.0, 4.0), 58.0)
			_arm(target, true, Vector3(26.0 - lean, -26.0, -4.0), 50.0)
		Kind.RAM_SWING:
			var push: float = sin(clampf(t, 0.0, 1.0) * PI)
			_arm(target, false, Vector3(lerpf(-14.0, 54.0, push) - lean, 20.0, 4.0), lerpf(64.0, 26.0, push))
			_arm(target, true, Vector3(lerpf(0.0, 60.0, push) - lean, -26.0, -4.0), lerpf(58.0, 20.0, push))
			target[SPINE].x -= push * 12.0
		Kind.BLIND_OVER:
			_arm(target, false, Vector3(150.0 - lean, 0.0, 6.0), -54.0)
			_arm(target, true, Vector3(26.0 - lean, -20.0, -10.0), 40.0)
			target[HEAD] = Vector3(-18.0, 0.0, 0.0)
		Kind.HOLD_ARM:
			# A hit in the arm: the other hand holds it.
			_arm(target, false, Vector3(14.0 - lean, 6.0, 4.0), 50.0)
			_arm(target, true, Vector3(34.0 - lean, -48.0, -6.0), 76.0)
		Kind.COVERED:
			# Back to the wall, pistol up in front of the chest.
			_arm(target, false, Vector3(34.0 - lean, 24.0, 8.0), 110.0)
			_arm(target, true, Vector3(34.0 - lean, -30.0, -8.0), 104.0)
		Kind.WRITE:
			_arm(target, false, Vector3(42.0 - lean, 20.0, 0.0), 62.0)
			_arm(target, true, Vector3(42.0 - lean, -20.0, 0.0), 62.0)
	return target


static func _arm(target: PackedVector3Array, left: bool, upper: Vector3, forearm_x: float) -> void:
	target[ARM_L if left else ARM_R] = upper
	target[FOREARM_L if left else FOREARM_R] = Vector3(forearm_x, 0.0, 0.0)
	target[HAND_L if left else HAND_R] = Vector3.ZERO
