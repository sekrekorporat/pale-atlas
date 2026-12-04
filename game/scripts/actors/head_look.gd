## Turns a character's head (and a little of the neck) toward a point, on top of whatever clip is playing.
## A SkeletonModifier3D, so the animation's own pose is restored every frame and nothing accumulates.
## Works in skeleton space (the model faces +Z, up is +Y), so it does not care how the bones are oriented.
class_name HeadLook
extends SkeletonModifier3D

const MAX_YAW := deg_to_rad(62)
const MAX_PITCH := deg_to_rad(24)

## World-space point to look at; `looking` false eases the head back to the clip's pose.
var target := Vector3.ZERO
var looking := false
var speed := 5.0
## Current offsets (rad), eased toward the wanted ones. Tests read these.
var yaw := 0.0
var pitch := 0.0
## Frames in which the head was actually turned (the modified pose is reverted after skinning, so outside code
## cannot read it back from the skeleton; tests count this instead).
var applied_frames := 0
## What is left for the eyes once the head has turned as far as it has (rad, + = the model's +X / up), valid while
## `eye_valid`. The eyes get there first and the head follows (FaceLife.look_at_angles takes these).
var eye_yaw := 0.0
var eye_pitch := 0.0
var eye_valid := false

func _process_modification_with_delta(delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var head := sk.find_bone("Head")
	var neck := sk.find_bone("neck_01")
	if head < 0:
		return
	var want_yaw := 0.0
	var want_pitch := 0.0
	eye_valid = false
	if looking:
		var head_pos: Vector3 = sk.get_bone_global_pose(head).origin
		var local: Vector3 = sk.global_transform.affine_inverse() * target - head_pos
		var flat := Vector2(local.x, local.z).length()
		if flat > 0.05:
			want_yaw = atan2(local.x, local.z)
			# Someone behind the character: don't snap the neck round, just give up.
			if absf(want_yaw) > MAX_YAW + deg_to_rad(40):
				want_yaw = 0.0
			else:
				want_yaw = clampf(want_yaw, -MAX_YAW, MAX_YAW)
				want_pitch = clampf(-atan2(local.y, flat), -MAX_PITCH, MAX_PITCH)
				eye_valid = true
				eye_yaw = atan2(local.x, local.z) - yaw
				eye_pitch = atan2(local.y, flat) + pitch
	var k := clampf(speed * delta, 0.0, 1.0)
	yaw = lerpf(yaw, want_yaw, k)
	pitch = lerpf(pitch, want_pitch, k)
	if absf(yaw) < 0.002 and absf(pitch) < 0.002:
		return
	applied_frames += 1
	if neck >= 0:
		_turn(sk, neck, yaw * 0.35, pitch * 0.3)
	_turn(sk, head, yaw * 0.65, pitch * 0.7)

## Rotate a bone about its own origin by yaw (skeleton up) then pitch (skeleton right), in skeleton space.
func _turn(sk: Skeleton3D, bone: int, y: float, p: float) -> void:
	var g := sk.get_bone_global_pose(bone)
	var rot := Basis(Vector3.UP, y) * Basis(Vector3.RIGHT, p)
	sk.set_bone_global_pose(bone, Transform3D(rot * g.basis, g.origin))
