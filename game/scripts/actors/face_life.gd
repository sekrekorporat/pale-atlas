## What keeps a face from looking like a mask: blinking and eyes that move (parallel sprint pchr).
## One per Humanoid (`human.face`). It owns the eye material (shaders/eye.gdshader) and feeds it two numbers:
## `blink` (0 open .. 1 shut) and the gaze. No bones, no blend shapes: the eyeball mesh is painted by the shader.
##  - Blink: every BLINK_MIN..BLINK_MAX s, CLOSE_T down / HOLD_T shut / OPEN_T up, now and then twice in a row, and
##    at once when the eyes jump far (people blink on big gaze shifts).
##  - Gaze: `look_at_angles(yaw, pitch_up)` (rad, in the head's frame, + = the model's +X / up), clamped to
##    GAZE_YAW / GAZE_PITCH; `release()` lets the eyes rest, where they make small darts every few seconds.
## All timing runs through `step(delta)`, so tests drive it without waiting for real frames.
class_name FaceLife
extends Node

const EYE_SHADER := preload("res://shaders/eye.gdshader")
const BLINK_MIN := 2.2
const BLINK_MAX := 6.0
const CLOSE_T := 0.06
const HOLD_T := 0.04
const OPEN_T := 0.12
const BLINK_T := CLOSE_T + HOLD_T + OPEN_T
const DOUBLE_CHANCE := 0.18
const DOUBLE_GAP := 0.12
## How far the eyes turn in the head before the head has to do the rest.
const GAZE_YAW := deg_to_rad(28.0)
const GAZE_PITCH := deg_to_rad(16.0)
## Eyes move in jumps: this fast (1/s) toward the wanted direction.
const GAZE_SPEED := 22.0
## A gaze change bigger than this starts a blink (not more often than every SHIFT_BLINK_GAP s).
const SHIFT_BLINK := deg_to_rad(20.0)
const SHIFT_BLINK_GAP := 1.2
## Resting eyes: a small dart every DART_MIN..DART_MAX s, at most DART_YAW / DART_PITCH off centre.
const DART_MIN := 1.4
const DART_MAX := 4.2
const DART_YAW := deg_to_rad(7.0)
const DART_PITCH := deg_to_rad(3.5)
## The eyeball's radius in the eye mesh's UV units (tools/assets/build_character.py EYE_UV_SCALE × radius).
const EYE_R_UV := 0.187

var eyes: ShaderMaterial
var rng := RandomNumberGenerator.new()
## 0 open .. 1 shut, and the eased gaze (x = yaw toward the model's +X, y = pitch up; rad).
var blink := 0.0
var gaze := Vector2.ZERO
var want := Vector2.ZERO
var has_target := false
var blinks := 0 # blinks started so far (tests)
## Hold the eyes shut (sleep, a wince) or stop them blinking (a stare); both off by default.
var shut := false
var frozen := false
var _next := 3.0
var _t := -1.0 # time into the running blink, < 0 = none
var _again := false
var _since_shift := 9.0
var _dart_t := 2.0
var _dart := Vector2.ZERO

## Finds the eye surface (material named "*_eyes") under `model` and puts the eye shader on it.
## Returns null when the model has no such surface (an old build): the character simply keeps its painted eyes.
static func attach(model: Node, seed_text: String) -> FaceLife:
	var hit := _find_eyes(model)
	if hit.is_empty():
		return null
	var f := FaceLife.new()
	f.name = "FaceLife"
	f.rng.seed = hash(seed_text)
	f._next = f.rng.randf_range(0.6, BLINK_MAX)
	f._dart_t = f.rng.randf_range(0.5, DART_MAX)
	f.eyes = ShaderMaterial.new()
	f.eyes.shader = EYE_SHADER
	f._mesh = hit[0]
	f._surface = hit[1]
	model.add_child(f) # (_enter_tree puts the material on once the model is in the tree)
	f._wear(true)
	return f

## The mesh and surface that wear the eye material. It is taken off again before the model leaves the tree or is
## freed: an instance freed with an override material on it logs "material is null" in the headless renderer.
var _mesh: MeshInstance3D
var _surface := 0

func _wear(on: bool) -> void:
	if is_instance_valid(_mesh) and not _mesh.is_queued_for_deletion() and _surface < _mesh.get_surface_override_material_count():
		_mesh.set_surface_override_material(_surface, eyes if on else null)

func _enter_tree() -> void:
	_wear(true)

func _exit_tree() -> void:
	_wear(false)

func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_wear(false)

static func _find_eyes(n: Node) -> Array:
	var mi := n as MeshInstance3D
	if mi and mi.mesh:
		for s in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(s)
			if m and String(m.resource_name).ends_with("_eyes"):
				return [mi, s]
	for c in n.get_children():
		var r := _find_eyes(c)
		if not r.is_empty():
			return r
	return []

func set_iris(c: Color, radius := 0.088) -> void:
	eyes.set_shader_parameter("iris_color", c)
	eyes.set_shader_parameter("iris_r", radius)

## 0..1 lid position `t` seconds into a blink.
static func blink_curve(t: float) -> float:
	if t < 0.0 or t >= BLINK_T:
		return 0.0
	if t < CLOSE_T:
		return t / CLOSE_T
	if t < CLOSE_T + HOLD_T:
		return 1.0
	return 1.0 - (t - CLOSE_T - HOLD_T) / OPEN_T

static func clamp_gaze(yaw: float, pitch_up: float) -> Vector2:
	return Vector2(clampf(yaw, -GAZE_YAW, GAZE_YAW), clampf(pitch_up, -GAZE_PITCH, GAZE_PITCH))

## Where the iris sits for a gaze, in the eye shader's UV units.
static func gaze_uv(g: Vector2) -> Vector2:
	return Vector2(sin(g.x), sin(g.y)) * EYE_R_UV

func look_at_angles(yaw: float, pitch_up: float) -> void:
	var w := clamp_gaze(yaw, pitch_up)
	if (not has_target or (w - want).length() > SHIFT_BLINK) and (w - gaze).length() > SHIFT_BLINK and _since_shift > SHIFT_BLINK_GAP:
		blink_now()
		_since_shift = 0.0
	want = w
	has_target = true

func release() -> void:
	has_target = false

func blink_now() -> void:
	if _t < 0.0 and not frozen:
		_t = 0.0
		blinks += 1

func _process(delta: float) -> void:
	step(delta)

func step(delta: float) -> void:
	_since_shift += delta
	# --- lids
	if _t >= 0.0:
		_t += delta
		if _t >= BLINK_T:
			_t = -1.0
			if _again:
				_again = false
				_next = DOUBLE_GAP
			else:
				_next = rng.randf_range(BLINK_MIN, BLINK_MAX)
				_again = rng.randf() < DOUBLE_CHANCE
	elif not frozen:
		_next -= delta
		if _next <= 0.0:
			blink_now()
	blink = 1.0 if shut else blink_curve(_t)
	# --- eyes
	if not has_target:
		_dart_t -= delta
		if _dart_t <= 0.0:
			_dart_t = rng.randf_range(DART_MIN, DART_MAX)
			# mostly back to centre, sometimes off to a side
			_dart = Vector2.ZERO if rng.randf() < 0.45 else Vector2(rng.randf_range(-DART_YAW, DART_YAW), rng.randf_range(-DART_PITCH, DART_PITCH))
		want = _dart
	gaze = gaze.lerp(want, clampf(GAZE_SPEED * delta, 0.0, 1.0))
	if eyes:
		eyes.set_shader_parameter("blink", blink)
		eyes.set_shader_parameter("look", gaze_uv(gaze))
