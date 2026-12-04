## A rigged human character (docs/ART.md): a model built by tools/assets/build_character.py on the shared 65-bone
## rig, plus the shared clip library built by tools/assets/build_anims.py. Player, NPCs and human enemies all use
## this: `Humanoid.create("res://assets/characters/teo/teo.gltf")`, then `play("Jog_Fwd")`.
class_name Humanoid
extends Node3D

const ANIMS := "res://assets/characters/anims/humanoid_anims.gltf"
const LIB := "h"

static var _lib: AnimationLibrary

var model: Node3D
var skeleton: Skeleton3D
var anim: AnimationPlayer
var current := ""
## Blinking and eye movement (null on a model without an eye surface).
var face: FaceLife
## How far (model metres) set_proportions lowered the model so that shortened legs still stand on the ground.
var foot_drop := 0.0

static func create(model_path: String, height_scale := 1.0) -> Humanoid:
	var h := Humanoid.new()
	h.name = "Humanoid"
	h.setup(model_path, height_scale)
	return h

func setup(model_path: String, height_scale := 1.0) -> void:
	var ps: PackedScene = load(model_path)
	model = ps.instantiate()
	model.scale = Vector3.ONE * height_scale
	add_child(model)
	skeleton = _find_skeleton(model)
	assert(skeleton != null, "no Skeleton3D in " + model_path)
	anim = AnimationPlayer.new()
	anim.name = "Anim"
	skeleton.get_parent().add_child(anim)
	anim.root_node = anim.get_path_to(skeleton.get_parent())
	anim.add_animation_library(LIB, library(String(skeleton.name)))
	anim.playback_default_blend_time = 0.15
	face = FaceLife.attach(model, model_path)
	play("Idle", 0.0)

static func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D:
		return n
	for c in n.get_children():
		var s := _find_skeleton(c)
		if s:
			return s
	return null

## The shared clips, with every track pointing at "<skeleton>:<bone>" so one library drives every character.
static func library(skeleton_name := "Skeleton3D") -> AnimationLibrary:
	if _lib:
		return _lib
	_lib = AnimationLibrary.new()
	var src: Node = (load(ANIMS) as PackedScene).instantiate()
	var ap: AnimationPlayer = src.find_child("AnimationPlayer", true, false)
	for clip in ap.get_animation_list():
		var a: Animation = ap.get_animation(clip).duplicate()
		for t in a.get_track_count():
			var p := a.track_get_path(t)
			a.track_set_path(t, NodePath("%s:%s" % [skeleton_name, p.get_concatenated_subnames()]))
		if clip == "Sword_Idle": # Godot's importer already loops the clips that were named *_Loop (and drops the suffix)
			a.loop_mode = Animation.LOOP_LINEAR
		_lib.add_animation(clip, a)
	src.free()
	return _lib

## Bone scales that reshape the shared body, e.g. {"Head": 1.07, "clavicle_l": 0.88, "upperarm_l": 1.0 / 0.88} =
## a bigger head and narrower shoulders with arms of the same length. The clips only key rotations (and the pelvis
## position), so these scales stay through every animation.
## Scaling "thigh_l"/"thigh_r" (a child's shorter legs) shrinks everything below the hip joint, so the model is
## lowered by what the legs lost (`foot_drop`) and the feet stay on the ground in every clip.
## "iris" = iris radius for the eye shader (children's irises fill more of the eye).
func set_proportions(p: Dictionary) -> void:
	for bone in p:
		var i := skeleton.find_bone(bone)
		if i >= 0:
			skeleton.set_bone_pose_scale(i, Vector3.ONE * float(p[bone]))
	if p.has("thigh_l"):
		foot_drop = bone_rest_pos("thigh_l").y * (1.0 - float(p["thigh_l"]))
		model.position.y = -foot_drop * model.scale.y

func has_clip(clip: String) -> bool:
	return anim.has_animation(LIB + "/" + clip)

func clip_length(clip: String) -> float:
	return anim.get_animation(LIB + "/" + clip).length if has_clip(clip) else 0.0

## Cross-fade to a clip. Calling it again with the same clip only updates the speed, unless `restart`.
## `then` = a clip that follows on when this one ends (a swing's recovery); `current` keeps naming the first clip.
func play(clip: String, blend := 0.15, speed := 1.0, from := 0.0, restart := false, then := "") -> void:
	if not has_clip(clip):
		return
	if clip == current and not restart:
		anim.speed_scale = speed
		return
	current = clip
	anim.speed_scale = speed
	anim.clear_queue()
	anim.play(LIB + "/" + clip, blend)
	if from > 0.0:
		anim.seek(from, false)
	if then != "" and has_clip(then):
		anim.queue(LIB + "/" + then)

## Current position (s) in the playing clip.
func time() -> float:
	return anim.current_animation_position if anim.is_playing() else 0.0

## A node that follows a bone, for things held or worn (sword in hand_r, lantern on pelvis).
func attach(bone: String) -> BoneAttachment3D:
	var b := BoneAttachment3D.new()
	b.name = "On_" + bone
	skeleton.add_child(b)
	b.bone_name = bone
	return b

## Transform to give a child of attach(bone) so that it sits at `t` (skeleton space, rest pose).
func rest_local(bone: String, t: Transform3D) -> Transform3D:
	return skeleton.get_bone_global_rest(skeleton.find_bone(bone)).affine_inverse() * t

func bone_rest_pos(bone: String) -> Vector3:
	return skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin

## When in `clip` the blade (held with `grip`, local +Z = blade, see Wickblade.hand_xf) moves fastest: the moment a
## swing should land. Returns [contact time, peak tip speed m/s, swing start, swing end] (start/end = tip above 40 %
## of the peak around the contact). Sampled on this model's skeleton; leaves the clip playing at the contact pose.
static func blade_contact(h: Humanoid, clip: String, grip: Transform3D, step := 1.0 / 120.0) -> Array:
	var sk := h.skeleton
	var hand := sk.find_bone("hand_r")
	h.anim.play(LIB + "/" + clip, 0.0)
	h.current = clip
	var times: Array[float] = []
	var speeds: Array[float] = []
	var prev := Vector3.ZERO
	var t := 0.0
	var n := 0
	while t <= h.clip_length(clip):
		h.anim.seek(t, true)
		var tip: Vector3 = sk.get_bone_global_pose(hand) * grip * Vector3(0, 0, 1.0)
		if n > 0:
			times.append(t - step * 0.5)
			speeds.append(tip.distance_to(prev) / step)
		prev = tip
		t += step
		n += 1
	var best := 0
	for i in speeds.size():
		if speeds[i] > speeds[best]:
			best = i
	var a := best
	while a > 0 and speeds[a - 1] > speeds[best] * 0.4:
		a -= 1
	var b := best
	while b < speeds.size() - 1 and speeds[b + 1] > speeds[best] * 0.4:
		b += 1
	h.anim.seek(times[best], true)
	return [times[best], speeds[best], times[a], times[b]]
