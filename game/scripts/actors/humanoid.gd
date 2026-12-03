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

func has_clip(clip: String) -> bool:
	return anim.has_animation(LIB + "/" + clip)

func clip_length(clip: String) -> float:
	return anim.get_animation(LIB + "/" + clip).length if has_clip(clip) else 0.0

## Cross-fade to a clip. Calling it again with the same clip only updates the speed, unless `restart`.
func play(clip: String, blend := 0.15, speed := 1.0, from := 0.0, restart := false) -> void:
	if not has_clip(clip):
		return
	if clip == current and not restart:
		anim.speed_scale = speed
		return
	current = clip
	anim.speed_scale = speed
	anim.play(LIB + "/" + clip, blend)
	if from > 0.0:
		anim.seek(from, false)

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
