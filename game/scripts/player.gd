## Teo: third-person player with Phase 1 combat.
## States: MOVE (ground), AIR, ATTACK, DODGE, HURT, DEAD.
## Light combo (3 hits) / heavy attack with wind-up, active and recovery windows, an input buffer,
## dodge with i-frames that can cancel attack recovery, lock-on, and the ember shot (magic).
class_name Player
extends CharacterBody3D

signal hp_changed(hp: float, max_hp: float)
signal died
signal lock_changed(target: Node3D)

enum State { MOVE, AIR, ATTACK, DODGE, HURT, DEAD }

## name: [damage, windup, active, recover, lunge speed, knockback, arc degrees, reach]
const LIGHT := [
	[10.0, 0.08, 0.10, 0.20, 3.5, 3.0, 120.0, 2.1],
	[12.0, 0.08, 0.10, 0.22, 3.5, 3.0, 130.0, 2.1],
	[20.0, 0.20, 0.12, 0.30, 6.0, 9.0, 200.0, 2.4], # art24 P1.1: wind-up 0.14 -> 0.20, recover 0.36 -> 0.30 (still 0.62 s)
]
const HEAVY := [32.0, 0.34, 0.14, 0.48, 4.0, 12.0, 160.0, 2.7]
const BUFFER_TIME := 0.25
const COMBO_RESET := 0.45

@export var run_speed := 6.5
@export var accel := 10.0
@export var air_control := 0.35
@export var jump_velocity := 5.2
@export var mouse_sensitivity := 0.0028
@export var stick_sensitivity := 2.6
@export var pitch_min := -1.2
@export var pitch_max := 0.25
@export var max_hp := 100.0
@export var dodge_speed := 13.0
@export var dodge_time := 0.32
@export var iframe_time := 0.30
@export var ember_cooldown := 0.55

@onready var cam_yaw: Node3D = $CamYaw
## art17 P2 (spec 17, QA 16 v3): a scene may limit the lock-on camera's yaw: lock_yaw_guard(teo_pos, want_yaw) returns
## the yaw to use (Belfry: the camera stays inside the stair passage while Teo stands in it). Empty = no limit.
var lock_yaw_guard := Callable()
## art18 P1h: lock camera side offset (m at the target; ~17 deg at 2 m, 30 deg at 1.2 m, none beyond 8 m)
const LOCK_SIDE_M := 0.6
var _lock_side := 1.0
var _lock_side_for: Node3D
var _lock_off := 0.0
@onready var cam_pitch: Node3D = $CamYaw/CamPitch
@onready var arm: SpringArm3D = $CamYaw/CamPitch/SpringArm3D
@onready var camera: Camera3D = $CamYaw/CamPitch/SpringArm3D/Camera3D
@onready var body: Node3D = $Body

## Set by a dialogue choice list (art14, SIDE b): Teo stands still and does not attack; gravity still runs.
var input_locked := false
var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
var state := State.MOVE
var health: Health
var hurtbox: Hurtbox
var lock_target: Node3D
var spawn_point := Vector3.ZERO

# attack state
var attack: Array = []
var attack_kind := ""
var combo_step := 0
var phase := 0 # 0 windup, 1 active, 2 recover
var phase_t := 0.0
var hit_ids := {}
var combo_timer := 0.0
var buffered := ""
var buffer_t := 0.0
# dodge / hurt / magic
var dodge_dir := Vector3.ZERO
var state_t := 0.0
var iframes := 0.0
var ember_cd := 0.0
var dodge_cd := 0.0
var _flick_ready := true
var _ghost_t := 0.0
var _perfect_cd := 0.0
const PERFECT_WINDOW := 0.15
var shake := 0.0
var sword_pivot: Node3D
## The rigged character model (docs/ART.md). Animation follows `state` in _animate_model().
var model: Humanoid
var sword: Node3D
var scabbard: Node3D
var scarf: Scarf
var afterimages: Afterimage
var trail: BladeTrail
var _oneshot_t := 0.0 # a short clip that plays over MOVE/AIR (landing, ember cast, the tail of the roll, jump start)
var _dodge_strength := 0.0
var _hand_slot: BoneAttachment3D
var _back_slot: BoneAttachment3D
var _hand_xf: Transform3D
var _back_xf: Transform3D
## Seconds the wickblade stays in hand after the last swing or hit; at 0 Teo slings it on his back.
const SWORD_OUT_TIME := 5.0
var sword_out_t := 0.0
const MODEL := "res://assets/characters/teo/teo.gltf"
const MODEL_SCALE := 0.93
## Teo is 17: a slightly larger head and narrower shoulders than the adult base body (Humanoid.set_proportions).
const PROPORTIONS := {"Head": 1.07, "clavicle_l": 0.88, "clavicle_r": 0.88, "upperarm_l": 1.0 / 0.88, "upperarm_r": 1.0 / 0.88}
## Ground speed (m/s) at which each locomotion clip's planted foot stands still, measured with
## tools/assets/stride_speed.py (× MODEL_SCALE). Playback speed = real speed / this, so feet do not slide.
const STRIDE_WALK := 0.95
const STRIDE_JOG := 5.6
const STRIDE_SPRINT := 7.4
## light 1-3 and heavy: [clip, playback speed, contact time in the clip]. The contact time is when the blade tip
## moves fastest (measured with dev/contact_times.gd; tests/anim_test.gd re-measures it). The combat windows in
## LIGHT/HEAVY are the authority: the clip is started late (attack_clip_start) so that its contact moment falls
## CONTACT_AT of the way into the active window. Speeds stay <= 1.5.
const ATTACK_CLIPS := {
	"light1": ["Sword_Regular_A", 1.0, 0.237], "light2": ["Sword_Regular_B", 1.0, 0.263],
	"light3": ["Sword_Regular_C", 1.3, 0.646], "heavy": ["Sword_Attack", 1.0, 0.396],
}
const CONTACT_AT := 0.35
# art24 P1.1: light 3's clip now starts 0.331 s in (was 0.409: 0.646 - 1.3 x (0.20 + 0.35 x 0.12)), so the raise over
# the head is played, not skipped; contact lands 0.242 s after the swing starts (anim_test measures it in play).
## Dodge: the Roll clip from the moment he leaves the ground, at this speed; the dive covers the 0.32 s of the dodge
## and the get-up plays on for ROLL_TAIL before locomotion blends back in.
const ROLL_FROM := 0.26
const ROLL_SPEED := 2.0
const ROLL_TAIL := 0.14
const JUMP_START_FROM := 0.3
const LAND_TIME := 0.34
var slash_arc: MeshInstance3D
var _slash_mat: StandardMaterial3D
# P2 camera modes (CameraZone). view_cam is the camera that renders; it blends between the orbit rig's camera
# (the SpringArm one) and the fixed transform of the current zone.
const CAM_BLEND_TIME := 0.6
var cam_mode: int = CameraZone.Mode.ORBIT
var cam_zone: CameraZone
var cam_blend := 1.0
var view_cam: Camera3D
var _zones: Array = []
var _prev_mode: int = CameraZone.Mode.ORBIT
var _prev_zone: CameraZone

func _ready() -> void:
	InputSetup.ensure()
	add_to_group("player")
	spawn_point = global_position
	collision_layer = Layers.bit(Layers.PLAYER_BODY)
	collision_mask = Layers.mask([Layers.WORLD, Layers.ENEMY_BODY])
	arm.add_excluded_object(get_rid())
	health = Health.new()
	health.max_hp = max_hp
	add_child(health)
	health.died.connect(_on_died)
	health.evaded.connect(_on_evaded)
	health.damaged.connect(func(_a, _s): hp_changed.emit(health.hp, health.max_hp))
	health.healed.connect(func(_a): hp_changed.emit(health.hp, health.max_hp))
	hurtbox = Hurtbox.new()
	hurtbox.name = "Hurtbox"
	add_child(hurtbox)
	var hs := CapsuleShape3D.new()
	hs.radius = 0.35
	hs.height = 1.6
	hurtbox.setup(health, 1, hs)
	hurtbox.hit_taken.connect(_on_hit)
	_build_sword()
	_build_model()
	view_cam = Camera3D.new()
	view_cam.name = "ViewCam"
	view_cam.top_level = true
	view_cam.fov = camera.fov
	view_cam.near = camera.near
	view_cam.far = camera.far
	add_child(view_cam)
	view_cam.global_transform = camera.global_transform
	view_cam.make_current()

func _build_sword() -> void:
	sword_pivot = Node3D.new()
	sword_pivot.position = Vector3(0.0, 0.15, 0.0)
	body.add_child(sword_pivot)
	var blade := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.06, 0.05, 1.15)
	bm.material = Fx.unshaded(Color(0.85, 0.85, 0.9), 0.2)
	blade.mesh = bm
	blade.position = Vector3(0.45, 0.0, 0.75)
	sword_pivot.add_child(blade)
	var ember := MeshInstance3D.new()
	var em := BoxMesh.new()
	em.size = Vector3(0.03, 0.06, 0.5)
	em.material = Fx.unshaded(Color(1.0, 0.65, 0.3), 2.5)
	ember.mesh = em
	ember.position = Vector3(0.45, 0.03, 0.6)
	sword_pivot.add_child(ember)
	sword_pivot.rotation.y = deg_to_rad(70)
	# Slash trail: a flat arc ribbon matching the current attack's arc and reach, shown in active frames.
	slash_arc = MeshInstance3D.new()
	_slash_mat = StandardMaterial3D.new()
	_slash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_slash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_slash_mat.vertex_color_use_as_albedo = true
	_slash_mat.albedo_color = Color(1, 0.96, 0.85, 0.0)
	_slash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	slash_arc.material_override = _slash_mat
	slash_arc.position = Vector3(0, 0.15, 0)
	slash_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slash_arc.visible = false # art18 P1f: the fan is gone; the blade trail (actors/blade_trail.gd) is the only swing mark
	body.add_child(slash_arc)

## Swap the greybox capsule for the rigged model; the wickblade goes into the right hand.
func _build_model() -> void:
	if not ResourceLoader.exists(MODEL):
		return
	for n in ["Mesh", "Nose"]:
		var old := body.get_node_or_null(n)
		if old:
			old.visible = false
	model = Humanoid.create(MODEL, MODEL_SCALE)
	model.set_proportions(PROPORTIONS)
	model.position.y = -0.9
	if model.face:
		model.face.set_iris(Color(0.27, 0.17, 0.07), 0.09)
	head_look = HeadLook.new()
	head_look.name = "HeadLook"
	head_look.speed = 4.0
	model.skeleton.add_child(head_look)
	blade_raise = BladeRaise.new() # art24 P1.1: light 3 lifts the blade over the head before it falls
	blade_raise.name = "BladeRaise"
	blade_raise.grip = Wickblade.hand_xf(model)
	model.skeleton.add_child(blade_raise)
	body.add_child(model)
	sword_pivot.visible = false
	sword = Wickblade.build()
	_hand_slot = model.attach("hand_r")
	_back_slot = model.attach("spine_03")
	_hand_xf = Wickblade.hand_xf(model)
	# On the back: grip over the right shoulder (his right is -X), blade down toward the left hip, ember spine out.
	# Steep enough that the tip stays above the knees and inside the hip line, and well behind the body plane.
	var bz := Vector3(0.36, -0.93, 0.0).normalized()
	var by := Vector3(0, 0, -1)
	_back_xf = model.rest_local("spine_03", Transform3D(Basis(by.cross(bz), by, bz),
		model.bone_rest_pos("spine_03") + Vector3(-0.19, 0.3, -0.14)))
	scabbard = Wickblade.build_scabbard()
	_back_slot.add_child(scabbard)
	scabbard.transform = _back_xf
	_back_slot.add_child(sword)
	sword.transform = _back_xf
	scarf = Scarf.create(model, body, MODEL_SCALE)
	scarf.blocker = scabbard # the tail hangs over the scabbard, not through it
	scarf.blocker_to = Wickblade.TIP
	add_child(scarf)
	afterimages = Afterimage.create(MODEL)
	add_child(afterimages)
	trail = BladeTrail.new()
	add_child(trail)
	var lamp := Wickblade.build_lantern()
	var hip := model.attach("pelvis")
	hip.add_child(lamp)
	lamp.transform = model.rest_local("pelvis", Transform3D(Basis.IDENTITY, model.bone_rest_pos("pelvis") + Vector3(0.2, 0.0, -0.06)))

static var _arc_cache := {}

## Flat ribbon in the XZ plane from angle +arc/2 to -arc/2 around +Z (the facing), alpha rising toward the end
## of the swing so it reads as a trail. Mirror with scale.x for swings in the other direction.
static func arc_mesh(arc_deg: float, r_in: float, r_out: float) -> ArrayMesh:
	var key := "%d_%.2f_%.2f" % [arc_deg, r_in, r_out]
	if _arc_cache.has(key):
		return _arc_cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 18
	var half := deg_to_rad(arc_deg * 0.5)
	for i in seg:
		var a0 := lerpf(half, -half, float(i) / seg)
		var a1 := lerpf(half, -half, float(i + 1) / seg)
		var c0 := Color(1, 1, 1, pow(float(i) / seg, 1.6))
		var c1 := Color(1, 1, 1, pow(float(i + 1) / seg, 1.6))
		var p0i := Vector3(sin(a0), 0, cos(a0)) * r_in
		var p0o := Vector3(sin(a0), 0, cos(a0)) * r_out
		var p1i := Vector3(sin(a1), 0, cos(a1)) * r_in
		var p1o := Vector3(sin(a1), 0, cos(a1)) * r_out
		for v in [[p0i, c0], [p0o, c0], [p1o, c1], [p0i, c0], [p1o, c1], [p1i, c1]]:
			st.set_color(v[1])
			st.add_vertex(v[0])
	var m := st.commit()
	_arc_cache[key] = m
	return m

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_turn_camera(-event.relative.x * mouse_sensitivity, -event.relative.y * mouse_sensitivity)
	elif event.is_action_pressed("attack_light"):
		press("light")
	elif event.is_action_pressed("attack_heavy"):
		press("heavy")
	elif event.is_action_pressed("dodge"):
		press("dodge")
	elif event.is_action_pressed("magic"):
		press("magic")
	elif event.is_action_pressed("lock_on"):
		toggle_lock()
	elif event.is_action_pressed("lock_switch"):
		switch_lock(1)
	elif event.is_action_pressed("heal"):
		press("heal")

## Single entry point for actions (keyboard, pad and tests all go through here).
func press(action: String) -> void:
	if input_locked:
		buffered = ""
		return
	match action:
		"light", "heavy", "dodge":
			buffered = action
			buffer_t = BUFFER_TIME
		"magic":
			_try_magic()
		"heal":
			eat_salt()
		"jump":
			if state == State.MOVE and is_on_floor():
				velocity.y = jump_velocity
				state = State.AIR
				if model: # push-off from the take-off frame of the clip, then the air loop takes over
					model.play("Jump_Start", 0.05, 1.2, JUMP_START_FROM, true)
					_oneshot_t = 0.22

## Dialogue two-shot (art04, eval 03 SHOULD 2): while an Npc talks with Teo, the orbit camera swings to an
## over-the-shoulder angle and moves in, so Teo no longer hides the speaker; it goes back when the talk ends.
var talk_focus: Node3D
## Teo's own head and eyes: on the person he talks to, or on the locked enemy while he is not mid-swing.
var head_look: HeadLook
var blade_raise: BladeRaise

## art24 P1.1 (NieR gap 6.1): 2B's third light cut holds the blade raised over her head 2 frames at 30 fps and lands
## 0.20 s after the raise; the Sword_Regular_C clip never takes the tip above Teo's head before its swing (probe: 0.17-
## 0.34 m below the top of the head from 0.33 s to 0.60 s). On top of the clip, this lifts the whole right arm about
## the shoulder toward skeleton up by `w` x MAX (never closer than 15 deg to straight up), so the tip clears the head.
## A SkeletonModifier3D like HeadLook: the clip's pose comes back every frame; the BoneAttachment (the blade) follows.
class BladeRaise extends SkeletonModifier3D:
	const MAX := deg_to_rad(46.0)
	var w := 0.0
	var grip := Transform3D()
	var applied_frames := 0
	func _process_modification_with_delta(_delta: float) -> void:
		if w <= 0.001:
			return
		var sk := get_skeleton()
		if sk == null:
			return
		var ua := sk.find_bone("upperarm_r")
		var hand := sk.find_bone("hand_r")
		if ua < 0 or hand < 0:
			return
		var g := sk.get_bone_global_pose(ua)
		var tip: Vector3 = sk.get_bone_global_pose(hand) * grip * Vector3(0, 0, Wickblade.TIP)
		var v := tip - g.origin
		var axis := v.cross(Vector3.UP)
		if axis.length() < 0.001:
			return
		var ang := minf(w * MAX, maxf(v.angle_to(Vector3.UP) - deg_to_rad(15.0), 0.0))
		if ang <= 0.0:
			return
		applied_frames += 1
		sk.set_bone_global_pose(ua, Transform3D(Basis(axis.normalized(), ang) * g.basis, g.origin))

## How far light 3's raise is up (0-1) at `e` s into the swing: up over the first 0.08 s, held, let go from 0.17 s to
## 0.235 s (just before the contact at 0.242 s) so the clip's own swing carries the blade down through the hit.
func raise_weight() -> float:
	if state != State.ATTACK or attack_kind != "light" or attack != LIGHT[2]:
		return 0.0
	var e := float(attack[1]) - phase_t if phase == 0 else (float(attack[1]) + float(attack[2]) - phase_t if phase == 1 else 9.0)
	return smoothstep(0.0, 0.08, e) * (1.0 - smoothstep(0.17, 0.235, e))
	if phase == 0:
		var t := float(attack[1]) - phase_t
		return smoothstep(0.0, 0.08, t)
	if phase == 1:
		var t1 := float(attack[2]) - phase_t
		return 1.0 - smoothstep(0.0, 0.05, t1)
	return 0.0

## Called every frame from _animate. Returns what he looks at (null = nothing), for tests.
func _update_gaze() -> Node3D:
	if head_look == null:
		return null
	var at: Node3D = null
	var h := 0.6
	if is_instance_valid(talk_focus):
		at = talk_focus
		h = (at as Npc).eye_height() if at is Npc else TALK_HEAD
	elif is_instance_valid(lock_target) and (state == State.MOVE or state == State.AIR):
		at = lock_target
	head_look.looking = at != null
	if at:
		head_look.target = at.global_position + Vector3(0, h, 0)
	if model.face:
		if at and head_look.eye_valid:
			model.face.look_at_angles(head_look.eye_yaw, head_look.eye_pitch)
		else:
			model.face.release()
	return at
var _talk_side := 0.0
var _talk_return := 0.0
var _talk_check := 0.0
var _talk_drop := 0.0
const TALK_DROP := 0.5
var _talk_before := Vector3.ZERO # yaw, pitch, arm length before the talk
const TALK_ANGLE := 0.85
const TALK_ARM := 2.9
const TALK_PITCH := -0.16
## Nothing solid closer than this to a two-shot camera spot.
const TALK_CLEAR := 0.8
const TALK_HEAD := 1.5
## Without a two-shot the speaker stays within this horizontal angle of the view centre.
const TALK_KEEP := 0.36
const TALK_FALLBACK_PITCH := -0.42
## In a two-shot the speaker may be at most this far (rad, horizontal) from the view centre.
const TALK_FRAME := 0.5
## art21: the narrower / wider fallback swings must keep the speaker this close to the view centre (QA20-05: <= 0.35 measured).
const TALK_ALT_FRAME := 0.34
## art21: the fallback swings sit a little farther back (a wider swing at the same distance pushes the speaker off centre).
const TALK_ARM_ALT := 3.3

func set_talk_focus(n: Node3D) -> void:
	if n == talk_focus:
		return
	if n != null and not is_instance_valid(talk_focus) and _talk_return <= 0.0:
		_talk_before = Vector3(cam_yaw.rotation.y, cam_pitch.rotation.x, arm.spring_length if arm else 4.5)
		_talk_side = 0.0
		_talk_check = 0.0
	if n == null and talk_focus != null:
		_talk_return = 0.9
	talk_focus = n

## Free distance behind Teo for a camera at this yaw (two-shot pitch), so the camera never picks the side with a
## wall or a waystone right behind it.
## art21 (QA20-05): swept with the SpringArm's own shape (cast_motion), not a ray: the arm sweeps a sphere, so a ray
## slipped past a cart / an awning edge the arm then hit (Dunn: hit length 0.59 of 2.91, speaker 0.61 rad off centre).
func _talk_room(yaw: float) -> float:
	var dir := Vector3(sin(yaw) * cos(TALK_PITCH), -sin(TALK_PITCH), cos(yaw) * cos(TALK_PITCH))
	var from := arm.global_position
	var reach := TALK_ARM_ALT + 0.4
	var space := get_world_3d().direct_space_state
	if arm.shape:
		var sq := PhysicsShapeQueryParameters3D.new()
		sq.shape = arm.shape
		sq.transform = Transform3D(Basis.IDENTITY, from)
		sq.motion = dir * reach
		sq.collision_mask = arm.collision_mask
		sq.exclude = [get_rid()]
		var r := space.cast_motion(sq) # [safe, unsafe] fractions of the motion, both 1.0 when nothing is in the way
		return reach * (r[0] if r.size() > 0 else 1.0)
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * reach, arm.collision_mask)
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	return reach if hit.is_empty() else from.distance_to(hit["position"])

## Is `n` the speaker (or a part of them)? Their own collider must not count as "something in the way".
func _is_talk_part(n: Object) -> bool:
	var node := n as Node
	return node != null and is_instance_valid(talk_focus) and (node == talk_focus or talk_focus.is_ancestor_of(node))

## Where the speaker's face is, for framing and line-of-sight tests.
func talk_point() -> Vector3:
	return talk_focus.global_position + Vector3(0, TALK_HEAD, 0)

## A two-shot spot is good when (a) the arm can reach it, (b) nothing solid is within TALK_CLEAR of the camera there
## (so a waystone or a wall never fills the frame) and (c) the camera can actually see the speaker's face from it.
## art05 (eval 04 MUST 1): the old test was one ray along the arm, which a pillar beside the arm slipped past.
func _talk_spot_ok(yaw: float, frame := TALK_FRAME, arm_len := TALK_ARM) -> bool:
	if _talk_room(yaw) < arm_len:
		return false
	var dir := Vector3(sin(yaw) * cos(TALK_PITCH), -sin(TALK_PITCH), cos(yaw) * cos(TALK_PITCH))
	var spot := arm.global_position + dir * arm_len
	var space := get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = TALK_CLEAR
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = ball
	sq.transform = Transform3D(Basis.IDENTITY, spot)
	sq.collision_mask = arm.collision_mask
	sq.exclude = [get_rid()]
	for hit in space.intersect_shape(sq, 8):
		if not _is_talk_part(hit["collider"]):
			return false
	# (d) From that spot the speaker must sit well inside the picture (Teo is the view centre): far apart, a 49 degree
	# swing would push them out of the side of the frame.
	var d := talk_point() - spot
	if absf(angle_difference(atan2(-dir.x, -dir.z), atan2(d.x, d.z))) > frame:
		return false
	return _sees_talker(spot)

## Debug/test helper: why a side was refused ("" = fine).
func talk_spot_report(yaw: float) -> String:
	var dir := Vector3(sin(yaw) * cos(TALK_PITCH), -sin(TALK_PITCH), cos(yaw) * cos(TALK_PITCH))
	var spot := arm.global_position + dir * TALK_ARM
	var out := "room %.2f" % _talk_room(yaw)
	var ball := SphereShape3D.new()
	ball.radius = TALK_CLEAR
	var sq := PhysicsShapeQueryParameters3D.new()
	sq.shape = ball
	sq.transform = Transform3D(Basis.IDENTITY, spot)
	sq.collision_mask = arm.collision_mask
	sq.exclude = [get_rid()]
	for hit in get_world_3d().direct_space_state.intersect_shape(sq, 8):
		out += " near:%s" % (hit["collider"] as Node).get_path()
	var d := talk_point() - spot
	out += " frame %.2f sees %s" % [absf(angle_difference(atan2(-dir.x, -dir.z), atan2(d.x, d.z))), _sees_talker(spot)]
	return out

func _sees_talker(from: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, talk_point(), arm.collision_mask)
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or _is_talk_part(hit["collider"])

## Horizontal angle (rad) between where the camera looks and where the speaker is, seen from the camera.
func talk_off_axis() -> float:
	var d := talk_point() - camera.global_position
	var f := -camera.global_basis.z
	return absf(angle_difference(atan2(f.x, f.z), atan2(d.x, d.z)))

func _talk_camera(delta: float) -> void:
	var r := clampf(3.5 * delta, 0.0, 1.0)
	if is_instance_valid(talk_focus) and cam_mode == CameraZone.Mode.ORBIT and not is_instance_valid(lock_target):
		var to := talk_focus.global_position - global_position
		to.y = 0.0
		var base := atan2(-to.x, -to.z)
		var standing := to.length() > 0.3 and Vector2(velocity.x, velocity.z).length() < 1.0
		if standing:
			_talk_check -= delta
			if _talk_check <= 0.0:
				_talk_check = 0.4
				# Prefer the side the camera is already on; take the other when this one is blocked; neither = no two-shot.
				var prefer := _talk_side if _talk_side != 0.0 else (1.0 if angle_difference(base, cam_yaw.rotation.y) >= 0.0 else -1.0)
				if _talk_spot_ok(base + prefer * TALK_ANGLE):
					_talk_side = prefer
				elif _talk_spot_ok(base - prefer * TALK_ANGLE):
					_talk_side = -prefer
				else:
					# art21 (QA20-05): both usual sides blocked (now that the arm's sphere is swept, a cart beside Teo
					# counts): try a narrower and a wider swing on each side before giving up the two-shot, keeping the
					# speaker within TALK_ALT_FRAME of the view centre there.
					_talk_side = 0.0
					var sg := signf(prefer)
					for k in [0.6 * sg, -0.6 * sg, 1.2 * sg, -1.2 * sg, 1.35 * sg, -1.35 * sg, 0.3 * sg, -0.3 * sg]:
						if _talk_spot_ok(base + k * TALK_ANGLE, TALK_ALT_FRAME, TALK_ARM_ALT):
							_talk_side = k
							break
		else:
			# Teo walked off or is swinging: drop the two-shot, the plain camera takes over below.
			_talk_side = 0.0
			_talk_check = 0.0
		if _talk_side != 0.0:
			cam_yaw.rotation.y = lerp_angle(cam_yaw.rotation.y, base + _talk_side * TALK_ANGLE, r)
			cam_pitch.rotation.x = lerpf(cam_pitch.rotation.x, TALK_PITCH, r)
			arm.spring_length = lerpf(arm.spring_length, TALK_ARM if absf(_talk_side) == 1.0 else TALK_ARM_ALT, r)
		else:
			# No two-shot (blocked on both sides, or Teo is moving): normal distance, looking down a little more so
			# the speaker shows over Teo's head, and the camera turns just enough to keep the speaker in the frame.
			arm.spring_length = lerpf(arm.spring_length, _talk_before.z, r)
			cam_pitch.rotation.x = lerpf(cam_pitch.rotation.x, minf(_talk_before.y, TALK_FALLBACK_PITCH), r)
			if to.length() > 0.3 and (talk_off_axis() > TALK_KEEP or not _sees_talker(camera.global_position)):
				cam_yaw.rotation.y = lerp_angle(cam_yaw.rotation.y, base, clampf(2.6 * delta, 0.0, 1.0))
	elif _talk_return > 0.0:
		_talk_return -= delta
		if cam_mode == CameraZone.Mode.ORBIT and not is_instance_valid(lock_target):
			cam_pitch.rotation.x = lerpf(cam_pitch.rotation.x, _talk_before.y, r)
		arm.spring_length = lerpf(arm.spring_length, _talk_before.z, r) if _talk_return > 0.0 else _talk_before.z

func _turn_camera(yaw: float, pitch: float) -> void:
	cam_yaw.rotation.y += yaw
	cam_pitch.rotation.x = clampf(cam_pitch.rotation.x + pitch, pitch_min, pitch_max)

# ---------------------------------------------------------------- main loop

func _physics_process(delta: float) -> void:
	_update_camera(delta)
	_update_near_fade(delta)
	buffer_t = maxf(buffer_t - delta, 0.0)
	if buffer_t <= 0.0:
		buffered = ""
	combo_timer = maxf(combo_timer - delta, 0.0)
	ember_cd = maxf(ember_cd - delta, 0.0)
	dodge_cd = maxf(dodge_cd - delta, 0.0)
	_perfect_cd = maxf(_perfect_cd - delta, 0.0)
	iframes = maxf(iframes - delta, 0.0)
	health.invulnerable = iframes > 0.0 or state == State.DEAD
	_heal_tick(delta)
	if Input.is_action_just_pressed("jump") and not _talking_calm():
		press("jump")

	if not is_on_floor():
		velocity.y -= gravity * delta
	match state:
		State.MOVE, State.AIR:
			_state_move(delta)
		State.ATTACK:
			_state_attack(delta)
		State.DODGE:
			_state_dodge(delta)
		State.HURT:
			_state_hurt(delta)
		State.DEAD:
			velocity.x = 0.0
			velocity.z = 0.0
	if cam_mode == CameraZone.Mode.SIDE and is_instance_valid(cam_zone):
		var ln := cam_zone.lane_normal()
		velocity -= ln * velocity.dot(ln)
	var vy_pre := velocity.y
	move_and_slide()
	if state == State.AIR and is_on_floor():
		state = State.MOVE
		# art18 P2b: the landing, for the landing sound (sfx.gd polls these) and the knee dip at any speed
		landed_frame = Engine.get_physics_frames()
		land_speed = maxf(-vy_pre, 0.0)
		_land_dip_t = LAND_DIP_TIME
	elif state == State.MOVE and not is_on_floor() and velocity.y < -2.0:
		state = State.AIR
	if cam_mode == CameraZone.Mode.SIDE and is_instance_valid(cam_zone):
		# Lane lock: pull back onto the lane line (no sideways drift, knockback included).
		var n := cam_zone.lane_normal()
		var off := (global_position - cam_zone.global_position).dot(n)
		global_position -= n * off * clampf(12.0 * delta, 0.0, 1.0)
	_update_lock()
	_update_view(delta)
	_animate(delta)
	_check_waystones(delta)
	if global_position.y < -30.0:
		respawn()

func _input_dir() -> Vector3:
	if input_locked:
		return Vector3.ZERO
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if cam_mode == CameraZone.Mode.SIDE and is_instance_valid(cam_zone):
		# K2: side-scroll = left/right along the lane only (jump is separate).
		return cam_zone.lane_axis() * clampf(input.x, -1.0, 1.0)
	var basis := cam_yaw.global_basis
	if is_instance_valid(lock_target) and _lock_off != 0.0:
		basis = Basis(Vector3.UP, -_lock_off) * basis # art18 P1h: forward still walks at the target
	if cam_mode == CameraZone.Mode.TOP and is_instance_valid(cam_zone):
		basis = cam_zone.top_basis() # 8-way, relative to the fixed screen
	var dir := basis * Vector3(input.x, 0.0, input.y)
	dir.y = 0.0
	return dir.normalized() * minf(input.length(), 1.0)

## art24 P1.2 (NieR gap 6.2): the turn plant. Input reversed by more than PLANT_ANGLE while running faster than
## PLANT_MIN_SPEED on the ground (not attacking, dodging or locked on): for PLANT_TIME Teo keeps his facing, brakes to
## PLANT_END_SPEED x run speed, leans back PLANT_LEAN and holds the run clip; then his speed turns to the new way (the
## planted foot pushes off), he turns at PLANT_TURN_RATE for PLANT_TURN_TIME and accelerates as before. A dodge or
## attack press cancels the plant at once. 2B: 6-8 frames at 30 fps (LgRIzMbgv38 @ 0:44:30-0:45:10).
const PLANT_ANGLE := deg_to_rad(120.0)
const PLANT_MIN_SPEED := 4.0
const PLANT_TIME := 0.12
const PLANT_END_SPEED := 0.4
const PLANT_LEAN := 0.15
const PLANT_TURN_RATE := 24.0
const PLANT_TURN_TIME := 0.25
## art25 P3.1 (QA24-01): a second flick right after the push-off lerped the kept speed through zero and the clip ran
## Sprint -> Jog -> Walk -> Idle -> Walk -> Jog in 5 frames. For PLANT_CLIP_FLOOR s after a plant the locomotion clip
## may not fall below Walk while the stick is held, and it switches at most once per PLANT_CLIP_GAP s.
const PLANT_CLIP_FLOOR := 0.2
const PLANT_CLIP_GAP := 0.1
var _plant_floor := 0.0
var _loco_gap := 0.0
var plant_t := 0.0
var plant_count := 0
var _plant_dir := Vector3.ZERO
var _plant_turn := 0.0

func _plant_wanted(dir: Vector3) -> bool:
	if plant_t > 0.0 or state != State.MOVE or not is_on_floor() or is_instance_valid(lock_target) or dir.length() < 0.5:
		return false
	var v := Vector2(velocity.x, velocity.z)
	return v.length() > PLANT_MIN_SPEED and absf(v.angle_to(Vector2(dir.x, dir.z))) > PLANT_ANGLE

func _state_move(delta: float) -> void:
	var dir := _input_dir()
	if _plant_wanted(dir):
		plant_t = PLANT_TIME
		plant_count += 1
	if plant_t > 0.0:
		if buffered != "" or state != State.MOVE or not is_on_floor():
			plant_t = 0.0 # a dodge / attack press (or a fall) cancels the plant at once, nothing is eaten
		else:
			plant_t -= delta
			if dir.length() > 0.1:
				_plant_dir = dir.normalized()
			var v := Vector2(velocity.x, velocity.z)
			var sp := move_toward(v.length(), run_speed * PLANT_END_SPEED, run_speed * (1.0 - PLANT_END_SPEED) / (PLANT_TIME - 0.01) * delta)
			v = v.normalized() * sp
			velocity.x = v.x
			velocity.z = v.y
			if plant_t <= 0.0:
				plant_t = 0.0
				_plant_turn = PLANT_TURN_TIME
				_plant_floor = PLANT_CLIP_FLOOR
				if _plant_dir.length() > 0.1: # push off the planted foot: the speed he kept now goes the new way
					velocity.x = _plant_dir.x * sp
					velocity.z = _plant_dir.z * sp
			return
	_plant_turn = maxf(_plant_turn - delta, 0.0)
	_plant_floor = maxf(_plant_floor - delta, 0.0)
	_loco_gap = maxf(_loco_gap - delta, 0.0)
	var target := dir * run_speed
	var k := accel * (1.0 if is_on_floor() else air_control) * delta
	var flat := Vector2(velocity.x, velocity.z).lerp(Vector2(target.x, target.z), clampf(k, 0.0, 1.0))
	velocity.x = flat.x
	velocity.z = flat.y
	if dir.length() > 0.1:
		_face(dir, delta, PLANT_TURN_RATE if _plant_turn > 0.0 else 12.0)
	if buffered == "dodge":
		_start_dodge()
	elif buffered == "light" or buffered == "heavy":
		_start_attack(buffered)

func _face(dir: Vector3, delta: float, rate: float) -> void:
	if dir.length() > 0.01:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(dir.x, dir.z), clampf(rate * delta, 0.0, 1.0))

func _facing() -> Vector3:
	return Vector3(sin(body.rotation.y), 0, cos(body.rotation.y))

# ---------------------------------------------------------------- attacks

func _start_attack(kind: String) -> void:
	buffered = ""
	buffer_t = 0.0
	if kind == "heavy":
		attack = HEAVY
		combo_step = 0
	else:
		if combo_timer <= 0.0 or combo_step >= LIGHT.size():
			combo_step = 0
		attack = LIGHT[combo_step]
		combo_step += 1
	attack_kind = kind
	_early_recover = false
	phase = 0
	phase_t = attack[1]
	hit_ids.clear()
	state = State.ATTACK
	# Snap toward the lock target, or the stick direction, at the start of a swing.
	var want := _input_dir()
	if is_instance_valid(lock_target):
		want = lock_target.global_position - global_position
		want.y = 0.0
	if want.length() > 0.05:
		body.rotation.y = atan2(want.x, want.z)
	sword_pivot.rotation.y = deg_to_rad(70 if combo_step % 2 == 1 else -70)
	var reach: float = attack[7]
	slash_arc.mesh = arc_mesh(float(attack[6]), 0.5, reach)
	slash_arc.scale = Vector3(1.0 if combo_step % 2 == 1 else -1.0, 1.0, 1.0)
	_slash_mat.albedo_color = Color(1.0, 0.72, 0.4, 0.0) if kind == "heavy" else Color(1, 0.96, 0.85, 0.0)
	if model:
		_draw_sword()
		_oneshot_t = 0.0
		var key := "heavy" if kind == "heavy" else "light%d" % combo_step
		var c: Array = ATTACK_CLIPS[key]
		model.play(c[0], 0.06, c[1], attack_clip_start(key), true, String(c[0]) + "_Rec") # A and B have recovery clips
		trail.color = Color(1.0, 0.62, 0.3) if kind == "heavy" else Color(1.0, 0.9, 0.7)

## Where in its clip an attack starts so that the clip's contact moment lands CONTACT_AT into the active window.
static func attack_clip_start(key: String) -> float:
	var c: Array = ATTACK_CLIPS[key]
	var a: Array = HEAVY if key == "heavy" else LIGHT[int(key.right(1)) - 1]
	return maxf(float(c[2]) - float(c[1]) * (float(a[1]) + CONTACT_AT * float(a[2])), 0.0)

func _state_attack(delta: float) -> void:
	phase_t -= delta
	var lunge: float = attack[4]
	var fwd := _facing()
	var arc: float = attack[6]
	match phase:
		0: # wind-up: slow down, raise the blade
			velocity.x = lerpf(velocity.x, 0.0, 0.3)
			velocity.z = lerpf(velocity.z, 0.0, 0.3)
			if phase_t <= 0.0:
				phase = 1
				phase_t = attack[2]
		1: # active: lunge, sweep the blade, test hits every frame
			velocity.x = fwd.x * lunge
			velocity.z = fwd.z * lunge
			var p := 1.0 - phase_t / float(attack[2])
			var side := 1.0 if combo_step % 2 == 1 else -1.0
			sword_pivot.rotation.y = deg_to_rad(side * lerpf(arc * 0.5, -arc * 0.5, clampf(p, 0.0, 1.0)))
			_apply_hits()
			if phase_t <= 0.0:
				phase = 2
				phase_t = attack[3]
		2: # recovery: can be cancelled by dodge, or chained by the next buffered light attack
			_slash_mat.albedo_color.a = maxf(_slash_mat.albedo_color.a - delta * 4.0, 0.0)
			velocity.x = lerpf(velocity.x, 0.0, 0.25)
			velocity.z = lerpf(velocity.z, 0.0, 0.25)
			if buffered == "dodge":
				_end_attack()
				_start_dodge()
				return
			var chain_open := phase_t < float(attack[3]) * 0.6
			# A lone light cut: the chain window has opened and nothing is buffered, so bring the blade down now
			# instead of holding the clip's follow-through (it read as a heavy wind-up, eval 02). A late press
			# inside the window still chains: the next swing blends in from wherever the arm is.
			var big := attack_kind == "heavy" or combo_step >= LIGHT.size()
			if chain_open and buffered == "" and attack_kind == "light" and model and not _early_recover and not big:
				_early_recover = true
				model.play("Sword_Idle", 0.14)
			# The finisher and the heavy cut have no recovery clip of their own (evals 02-05: they held the
			# follow-through and then popped to idle). Let the follow-through hang for the first part of the
			# recovery, then bring the blade back to guard slowly, so the weight comes down before control returns.
			if big and model and not _early_recover and phase_t < float(attack[3]) * BIG_SETTLE_AT:
				_early_recover = true
				model.play("Sword_Idle", BIG_SETTLE_BLEND)
			if chain_open and buffered == "light" and attack_kind == "light" and combo_step < LIGHT.size():
				combo_timer = COMBO_RESET
				_start_attack("light")
				return
			if chain_open and buffered == "heavy":
				_start_attack("heavy")
				return
			if phase_t <= 0.0:
				_end_attack()

func _end_attack() -> void:
	_slash_mat.albedo_color.a = 0.0
	combo_timer = COMBO_RESET
	if combo_step >= LIGHT.size():
		combo_step = 0
	state = State.MOVE if is_on_floor() else State.AIR

## Hit everything in the swing's arc this frame (once per swing per target). Cuts white glyph-shots.
func _apply_hits() -> void:
	var reach: float = attack[7]
	var half_arc := deg_to_rad(float(attack[6]) * 0.5 + 15.0)
	var fwd := _facing()
	var origin := global_position
	var landed := false
	var killed := false
	for hb in get_tree().get_nodes_in_group("hurtbox"):
		var h := hb as Hurtbox
		if h == null or h.team == 1 or not h.monitorable:
			continue
		var owner3d := h.get_parent() as Node3D
		if owner3d == null or hit_ids.has(owner3d.get_instance_id()):
			continue
		if not _in_arc(owner3d.global_position, origin, fwd, reach + 0.4, half_arc):
			continue
		hit_ids[owner3d.get_instance_id()] = true
		var kb := (owner3d.global_position - origin)
		kb.y = 0.0
		kb = kb.normalized() * float(attack[5]) * knock_scale
		if h.take_hit(float(attack[0]), kb, self, 1):
			landed = true
			# art18 P1a: the spark sits on the enemy's near side at chest height, so it never hides the body
			var dir := owner3d.global_position - origin
			dir.y = 0.0
			dir = dir.normalized() if dir.length() > 0.01 else fwd
			var big := attack_kind == "heavy" or combo_step >= LIGHT.size()
			Fx.spark(get_parent(), owner3d.global_position + Vector3(0, 0.7, 0) - dir * 0.35, dir, 1 if big else 0)
			if h.health != null and h.health.is_dead():
				killed = true
	for s in get_tree().get_nodes_in_group("glyph_shots"):
		var shot := s as GlyphShot
		if shot and _in_arc(shot.global_position, origin, fwd, reach + 0.3, half_arc):
			shot.cut()
	if landed:
		shake = float(hit_shake["light"]) if attack_kind == "light" else float(hit_shake["strong"])
		Fx.hit_stop(get_tree(), hit_stop_ms(attack_kind, combo_step, killed))

## art18 P1d: the hit-stop says how big the hit was: light 55 ms, combo finisher 80, heavy 100, +35 on a kill.
## art27 M2.1: the feel numbers are static vars (defaults = the shipped take) so a look take, the feel rig and the game
## read one table; Fx.apply_feel(take) sets a whole take by name.
## art27 M2 pick = take T4 (short stop + the enemy goes + sparks stay; round 26 = Fx.FEEL_T0): 30 / 50 / 65 ms, +20 on a kill.
static var hit_stop_table := {"light": 30, "finisher": 50, "heavy": 65, "kill": 20}
static var knock_scale := 1.5
static var hit_shake := {"light": 0.10, "strong": 0.35}

static func hit_stop_ms(kind: String, step: int, kill: bool) -> int:
	var key := "heavy" if kind == "heavy" else ("finisher" if step >= LIGHT.size() else "light")
	return int(hit_stop_table[key]) + (int(hit_stop_table["kill"]) if kill else 0)

func _in_arc(p: Vector3, origin: Vector3, fwd: Vector3, reach: float, half_arc: float) -> bool:
	var d := p - origin
	if absf(d.y) > 2.2:
		return false
	d.y = 0.0
	var dist := d.length()
	if dist > reach:
		return false
	if dist < 0.6:
		return true
	return fwd.angle_to(d / dist) <= half_arc

# ---------------------------------------------------------------- dodge, magic, hurt

func _start_dodge() -> void:
	if dodge_cd > 0.0:
		return # stays buffered for up to BUFFER_TIME, so a slightly early press still dodges
	buffered = ""
	buffer_t = 0.0
	var dir := _input_dir()
	if dir.length() < 0.1:
		dir = -_facing() # no stick: backstep
	dodge_dir = dir.normalized()
	state = State.DODGE
	state_t = dodge_time
	iframes = iframe_time
	health.invulnerable = true
	_dodge_strength = 0.0
	_ghost_t = 0.0
	if model:
		model.play("Roll", 0.05, ROLL_SPEED, ROLL_FROM, true)
		_oneshot_t = dodge_time + ROLL_TAIL
	else:
		body.scale = Vector3(1.0, 0.75, 1.0)

func _state_dodge(delta: float) -> void:
	state_t -= delta
	_ghost_t -= delta
	if _ghost_t <= 0.0:
		_ghost_t = 0.06
		_afterimage()
	var k := clampf(state_t / dodge_time, 0.0, 1.0)
	velocity.x = dodge_dir.x * dodge_speed * (0.4 + 0.6 * k)
	velocity.z = dodge_dir.z * dodge_speed * (0.4 + 0.6 * k)
	if state_t <= 0.0:
		body.scale = Vector3.ONE
		dodge_cd = 0.12
		state = State.MOVE if is_on_floor() else State.AIR

## A hit that lands in the first moments of a dodge: brief slow motion and a free ember shot.
func _on_evaded(_source: Node) -> void:
	if state != State.DODGE or dodge_time - state_t > PERFECT_WINDOW or _perfect_cd > 0.0:
		return
	_perfect_cd = 1.5
	ember_cd = 0.0
	iframes = maxf(iframes, 0.5)
	Fx.text(get_parent(), global_position + Vector3(0, 1.6, 0), "evade", Color(1.0, 0.8, 0.5))
	Fx.hit_stop(get_tree(), 450, 0.3)
	perfect_dodges += 1
	_dodge_strength = 1.0 # the rest of this dodge leaves bright ghosts
	if model:
		afterimages.spawn(model, 1.0, 0.6)

var perfect_dodges := 0

func _afterimage() -> void:
	if model:
		afterimages.spawn(model, _dodge_strength, 0.4 if _dodge_strength > 0.5 else 0.26)
		return
	var g := MeshInstance3D.new()
	var m := CapsuleMesh.new()
	m.radius = 0.4
	m.height = 1.8
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.85, 0.85, 0.95, 0.35)
	m.material = mat
	g.mesh = m
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(g)
	g.global_position = global_position
	g.scale = body.scale
	var t := g.create_tween()
	t.tween_property(mat, "albedo_color:a", 0.0, 0.25)
	t.tween_callback(g.queue_free)

func _try_magic() -> void:
	if ember_cd > 0.0 or state == State.DEAD or state == State.HURT:
		return
	ember_cd = ember_cooldown
	var dir := _facing()
	if is_instance_valid(lock_target):
		dir = (lock_target.global_position + Vector3(0, 0.6, 0)) - (global_position + Vector3(0, 0.4, 0))
	elif _input_dir().length() < 0.1 and cam_mode == CameraZone.Mode.ORBIT:
		dir = -cam_yaw.global_basis.z
		dir.y = 0.0
	EmberShot.spawn(get_parent(), global_position + Vector3(0, 0.4, 0) + _facing() * 0.6, dir, lock_target)
	# Cast gesture, only when he is standing or strolling (no upper-body layer yet: a running cast keeps the run clip).
	if model and state == State.MOVE and Vector2(velocity.x, velocity.z).length() < 2.0:
		model.play("Spell_Simple_Shoot", 0.05, 1.4, 0.0, true)
		_oneshot_t = 0.3

func _on_hit(_amount: float, kb: Vector3, _source: Node) -> void:
	shake = 0.3
	if state == State.DEAD:
		return
	_slash_mat.albedo_color.a = 0.0
	state = State.HURT
	# art18 P2a: the HURT state lasts as long as its clip (Hit_Chest 0.333 s, Hit_Head 0.433 s, Hit_Knockback for a
	# |kb| >= 9 shove, cap 0.8 s); i-frames = max(0.6, length + 0.15)
	var clip := hurt_clip(kb.length())
	state_t = HURT_LEN.get(clip, 0.35)
	if model:
		if not model.has_clip(clip):
			clip = "Hit_Head"
		if model.has_clip(clip) and model.clip_length(clip) > 0.05:
			state_t = minf(model.clip_length(clip), 0.8)
		model.play(clip, 0.04, 1.0, 0.0, true)
		_oneshot_t = 0.0
		_draw_sword()
	iframes = maxf(0.6, state_t + 0.15) # short mercy window after a hit
	# art18 P1d: Teo's own hit gets a 70 ms hit-stop, at most once per 0.5 s
	var now := Fx.game_ms() # art24 P-1: physics frames on the frame clock (headless tests), wall time in play
	if now - _hurt_stop_ms >= 500:
		_hurt_stop_ms = now
		Fx.hit_stop(get_tree(), 70)
	velocity.x = kb.x
	velocity.z = kb.z

## art26 P0: stone salt (R / D-pad up). One bite: salt -1, +HEAL_HP over HEAL_TIME s; Teo keeps moving and fighting, a
## hit does not stop it. A soft chalk-cream rim on Teo for HEAL_RIM s (an overlay on his meshes; never pink, never a
## white-out). Full hp or no salt: nothing happens but the HUD's pips give a small shake.
const HEAL_HP := 35.0
const HEAL_TIME := 1.0
const HEAL_RIM := 0.4
const HEAL_CREAM := Color(0.97, 0.95, 0.88)
var heal_left := 0.0          # hp still to come from the bites in progress
var _heal_rate := 0.0
var _rim_t := -1.0
var _rim_mat: ShaderMaterial
var _rim_meshes: Array = []
const RIM_SHADER := """
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(0.97, 0.95, 0.88);
uniform float alpha = 0.0;
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = tint;
	ALPHA = alpha * rim;
}
"""

func eat_salt() -> bool:
	if health == null or health.is_dead() or state == State.DEAD or input_locked or is_instance_valid(talk_focus):
		return false
	# art27 M0 (QA26-01): the heal still in flight counts, so a mashed R does not waste a second salt
	if Save.salt() <= 0 or health.hp + heal_left >= health.max_hp - 0.01:
		get_tree().call_group("hud", "salt_refused")
		return false
	Save.set_salt(Save.salt() - 1)
	heal_left += HEAL_HP
	_heal_rate = HEAL_HP / HEAL_TIME
	if has_node("/root/Sfx"):
		get_node("/root/Sfx").play("flare", 1.6, -8.0)
	_rim_start()
	get_tree().call_group("hud", "salt_bitten", health.hp / health.max_hp)
	print("Player: salt eaten (%d left), hp %.1f" % [Save.salt(), health.hp])
	return true

func _heal_tick(delta: float) -> void:
	if heal_left > 0.0:
		if health.is_dead():
			heal_left = 0.0
		else:
			var a := minf(heal_left, _heal_rate * delta)
			heal_left -= a
			health.heal(a)
			if heal_left < 0.0001:
				heal_left = 0.0
	if _rim_t >= 0.0:
		_rim_t += delta
		var k := clampf(1.0 - _rim_t / HEAL_RIM, 0.0, 1.0)
		if _rim_mat:
			_rim_mat.set_shader_parameter("alpha", 0.85 * k)
		if _rim_t >= HEAL_RIM:
			_rim_t = -1.0
			for mi in _rim_meshes:
				if is_instance_valid(mi) and (mi as GeometryInstance3D).material_overlay == _rim_mat:
					(mi as GeometryInstance3D).material_overlay = null
			_rim_meshes.clear()

func rim_on() -> bool:
	return _rim_t >= 0.0

func _rim_start() -> void:
	if _rim_mat == null:
		var sh := Shader.new()
		sh.code = RIM_SHADER
		_rim_mat = ShaderMaterial.new()
		_rim_mat.shader = sh
		_rim_mat.set_shader_parameter("tint", HEAL_CREAM)
	_rim_mat.set_shader_parameter("alpha", 0.85)
	_rim_t = 0.0
	if model == null:
		return
	_rim_meshes.clear()
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.material_overlay == null or mi.material_overlay == _rim_mat:
			mi.material_overlay = _rim_mat
			_rim_meshes.append(mi)

const HURT_LEN := {"Hit_Chest": 0.333, "Hit_Head": 0.433, "Hit_Knockback": 0.8}
var _hurt_stop_ms := -100000

## art18 P2a: which hurt clip a shove of this size plays (a hard knock snaps the head back, a light one folds the chest).
static func hurt_clip(kb_len: float) -> String:
	if kb_len >= 9.0:
		return "Hit_Knockback"
	return "Hit_Head" if kb_len > 6.0 else "Hit_Chest"

func _state_hurt(delta: float) -> void:
	state_t -= delta
	velocity.x = lerpf(velocity.x, 0.0, 0.15)
	velocity.z = lerpf(velocity.z, 0.0, 0.15)
	if state_t <= 0.0:
		state = State.MOVE

func _on_died() -> void:
	state = State.DEAD
	died.emit()
	if model:
		body.rotation.x = 0.0
		model.play("Death01", 0.08, 1.4, 0.0, true)
	else:
		body.rotation.x = deg_to_rad(-80)
	await get_tree().create_timer(1.6).timeout
	respawn()

func respawn() -> void:
	global_position = spawn_point + Vector3(0, 0.5, 0)
	velocity = Vector3.ZERO
	body.rotation.x = 0.0
	body.scale = Vector3.ONE
	health.reset()
	iframes = 1.0
	if model:
		_sheathe_sword()
		scarf.reset.call_deferred()
	state = State.MOVE
	hp_changed.emit(health.hp, health.max_hp)

var _anim_t := 0.0

## Procedural body motion until there are real animations: lean into swings, lean back on wind-up,
## a small bob while running, a forward tilt in the air.
func _animate(delta: float) -> void:
	if state == State.DEAD:
		return
	var flat_speed := Vector2(velocity.x, velocity.z).length()
	if model:
		_update_gaze()
		if sword_out_t > 0.0 and state != State.ATTACK:
			sword_out_t -= delta
			if sword_out_t <= 0.0:
				_sheathe_sword()
		_oneshot_t = maxf(_oneshot_t - delta, 0.0)
		_animate_model(flat_speed)
		if blade_raise:
			blade_raise.w = raise_weight()
		_feed_trail(delta)
		if scarf: # hold the tail along his back through the roll (and its get-up), let it go again after
			var rolling := state == State.DODGE or (model.current == "Roll" and _oneshot_t > 0.0)
			scarf.tuck = move_toward(scarf.tuck, 1.0 if rolling else 0.0, delta * (14.0 if rolling else 3.0))
	var lean := 0.0
	var bob := 0.0
	match state:
		State.ATTACK:
			lean = -0.18 if phase == 0 else (0.32 if phase == 1 else 0.12)
			if attack_kind == "heavy" and phase == 0:
				lean = -0.3
		State.DODGE:
			lean = 0.35
		State.HURT:
			lean = -0.25
		State.AIR:
			lean = 0.1
		_:
			lean = clampf(flat_speed / run_speed, 0.0, 1.0) * 0.12
			_anim_t += delta * (6.0 + flat_speed * 1.6)
			bob = absf(sin(_anim_t)) * 0.07 * clampf(flat_speed / run_speed, 0.0, 1.0)
	if model: # the clips carry the motion; keep only a hint of the lean so swings still read from far away
		lean *= 0.25
		bob = 0.0
	if plant_t > 0.0 and state == State.MOVE:
		lean = -PLANT_LEAN # art24 P1.2: weight back onto the planted foot
	body.rotation.x = lerpf(body.rotation.x, lean, clampf(18.0 * delta, 0.0, 1.0))
	if _land_dip_t > 0.0:
		_land_dip_t = maxf(_land_dip_t - delta, 0.0)
		# 6 frames: straight down to -LAND_DIP, back up by the end (a sin hump, no lerp lag)
		bob -= LAND_DIP * sin(PI * (1.0 - _land_dip_t / LAND_DIP_TIME))
		body.position.y = bob
		return
	body.position.y = lerpf(body.position.y, bob, clampf(20.0 * delta, 0.0, 1.0))

## Animation follows state. One-shot clips (attack, roll, hit, death) are started where the state starts;
## this picks the looping clip for moving and falling.
func _animate_model(flat_speed: float) -> void:
	var was_air := _was_air
	_was_air = state == State.AIR
	match state:
		State.MOVE:
			if was_air and flat_speed < 2.5: # touch-down: knees give; skipped when he lands running
				model.play("Jump_Land", 0.06, 1.7, 0.08, true)
				_oneshot_t = LAND_TIME
			if plant_t > 0.0:
				return # art24 P1.2: the run clip holds through the plant
			if _oneshot_t > 0.0:
				if flat_speed > 3.0 and model.current != "Roll":
					_oneshot_t = 0.0 # he is off again: do not hold a landing or cast pose while sliding
				else:
					return
			if _plant_floor > 0.0:
				# art25 P3.1: just after a plant, with the stick held: no Idle, and one clip change per PLANT_CLIP_GAP
				var want := "Walk" if flat_speed < 2.0 else ("Jog_Fwd" if flat_speed < 6.0 else "Sprint")
				var held := _input_dir().length() > 0.1
				if held and want != model.current:
					if _loco_gap > 0.0 and model.current in ["Walk", "Jog_Fwd", "Sprint"]:
						return
					_loco_gap = PLANT_CLIP_GAP
				if held:
					match want:
						"Walk":
							model.play("Walk", 0.2, clampf(flat_speed / STRIDE_WALK, 0.7, 1.9))
						"Jog_Fwd":
							model.play("Jog_Fwd", 0.18, clampf(flat_speed / STRIDE_JOG, 0.55, 1.2))
						_:
							model.play("Sprint", 0.18, clampf(flat_speed / STRIDE_SPRINT, 0.8, 1.2))
					return
			if flat_speed < 0.35:
				model.play("Sword_Idle" if sword_out_t > 0.0 else "Idle", 0.25)
			elif flat_speed < 2.0:
				model.play("Walk", 0.2, clampf(flat_speed / STRIDE_WALK, 0.7, 1.9))
			elif flat_speed < 6.0:
				model.play("Jog_Fwd", 0.18, clampf(flat_speed / STRIDE_JOG, 0.55, 1.2))
			else:
				model.play("Sprint", 0.18, clampf(flat_speed / STRIDE_SPRINT, 0.8, 1.2))
		State.AIR:
			if _oneshot_t > 0.0 and (model.current == "Jump_Start" or model.current == "Roll"):
				return
			model.play("Jump", 0.2)

var _was_air := false
## art18 P2b (spec 18): physics frame of the last touch-down (-1 = none yet) and the downward speed then (m/s).
## Read by sfx.gd (B2 step 3, landing sound per surface); never written outside _physics_process.
var landed_frame := -1
var land_speed := 0.0
## Knee dip over the run: the body drops LAND_DIP m for 6 frames after every landing (the Jump_Land clip only plays
## below 2.5 m/s; above it a run cycle carried on with no weight at all, QA 17 (c)).
const LAND_DIP := 0.06
const LAND_DIP_TIME := 0.1
var _land_dip_t := 0.0
## Heavy cut / combo finisher: the blade starts back to guard when this fraction of the recovery is left, over this blend.
const BIG_SETTLE_AT := 0.62
const BIG_SETTLE_BLEND := 0.26
## True once a light attack's recovery has started blending back to the guard (see _state_attack, phase 2).
var _early_recover := false

## The blade ribbon: fed from the real sword while a swing is in its wind-up end, active frames and follow-through.
func _feed_trail(delta: float) -> void:
	var swinging := state == State.ATTACK and sword_in_hand() and phase == 1 # art18 P1f: active window only
	trail.feed(sword.global_transform * Vector3(0, 0, 0.16), sword.global_transform * Vector3(0, 0, Wickblade.TIP), swinging, delta)

func _draw_sword() -> void:
	sword_out_t = SWORD_OUT_TIME
	if sword.get_parent() != _hand_slot:
		sword.reparent(_hand_slot, false)
		sword.transform = _hand_xf

func _sheathe_sword() -> void:
	sword_out_t = 0.0
	if sword.get_parent() != _back_slot:
		sword.reparent(_back_slot, false)
		sword.transform = _back_xf

func sword_in_hand() -> bool:
	return model != null and sword.get_parent() == _hand_slot

## The clip the model is playing ("" with the greybox capsule). Tests and debug overlays read this.
func anim_name() -> String:
	return model.current if model else ""

## Standing near a lit waystone makes it the respawn point and slowly restores health (C7).
func _check_waystones(delta: float) -> void:
	if state == State.DEAD:
		return
	for w in get_tree().get_nodes_in_group("waystones"):
		var n := w as Node3D
		if n.has_meta("lit") and not n.get_meta("lit"):
			continue
		var flat := n.global_position - global_position
		flat.y = 0.0
		if flat.length() < 2.6:
			var p := n.global_position
			p.y = global_position.y
			spawn_point = p - flat.normalized() * 1.8
			if health.hp < health.max_hp:
				health.heal(25.0 * delta)
			return

# ---------------------------------------------------------------- lock-on + camera

func lock_candidates() -> Array:
	var out := []
	for e in get_tree().get_nodes_in_group("enemies"):
		var n := e as Node3D
		if n == null or not n.is_inside_tree():
			continue
		if n.has_method("get") and n.get("health") and n.health.is_dead():
			continue
		var d := global_position.distance_to(n.global_position)
		if d < 22.0:
			out.append(n)
	var cam_fwd := -cam_yaw.global_basis.z
	out.sort_custom(func(a, b): return _lock_score(a, cam_fwd) < _lock_score(b, cam_fwd))
	return out

func _lock_score(n: Node3D, cam_fwd: Vector3) -> float:
	var d := n.global_position - global_position
	d.y = 0.0
	var ang := cam_fwd.angle_to(d.normalized()) if d.length() > 0.01 else 0.0
	return d.length() + ang * 6.0

func toggle_lock() -> void:
	if cam_mode != CameraZone.Mode.ORBIT:
		return # K3: lock-on is off in fixed camera modes
	if is_instance_valid(lock_target):
		lock_target = null
	else:
		var c := lock_candidates()
		lock_target = c[0] if c.size() > 0 else null
	lock_changed.emit(lock_target)

func switch_lock(direction: int) -> void:
	if cam_mode != CameraZone.Mode.ORBIT:
		return
	var c := lock_candidates()
	if c.is_empty():
		return
	var i := c.find(lock_target)
	lock_target = c[posmod(i + direction, c.size())] if i >= 0 else c[0]
	lock_changed.emit(lock_target)

func _update_lock() -> void:
	if is_instance_valid(lock_target):
		var dead: bool = lock_target.get("health") != null and lock_target.health.is_dead()
		if dead or global_position.distance_to(lock_target.global_position) > 26.0:
			lock_target = null
			var c := lock_candidates()
			if c.size() > 0 and dead:
				lock_target = c[0]
			lock_changed.emit(lock_target)
	# art18 P1c: the amber ring over the target is gone; CombatMarks draws four corner brackets instead

## Lock-on pitch (art05, eval 04 MUST 2): the usual look-down, but never so low that a target above Teo (the Choir
## Moth flies at 3.2 m) leaves the top of the frame. Measured from where the camera really is, so it also holds
## when a wall has pushed the camera in close.
const LOCK_PITCH := -0.38
const LOCK_TOP := 0.26 # the target's aim point stays at most this far (rad) above the view centre
const LOCK_PITCH_MAX := 0.5
const LOCK_AIM_H := 0.6
const LOCK_SQUEEZE_AT := 0.6 # arm shorter than this share of its length = squeezed
const LOCK_SHOULDER := 0.55
const LOCK_YAW_MAX_DEG := 300.0 # QA18-07: the lock camera never swings faster than this (retarget after a kill)
var _lock_shoulder := 0.0

func lock_pitch() -> float:
	if not is_instance_valid(lock_target) or camera == null:
		return LOCK_PITCH
	var d := lock_target.global_position + Vector3(0, LOCK_AIM_H, 0) - camera.global_position
	var elev := atan2(d.y, maxf(Vector2(d.x, d.z).length(), 0.01))
	return clampf(maxf(LOCK_PITCH, elev - LOCK_TOP), pitch_min, LOCK_PITCH_MAX)

## art09 (eval 08 SHOULD 5b): after a dodge against a wall the camera can end up inside Teo's head. The lock-on maths
## stay as they are (camera_test / belfry_test pin them); instead Teo goes out of view while the camera is that close:
## under 0.7 m from his head, back above 0.9 m.
## art12 (QA11-10): the old fade set GeometryInstance3D.transparency, which the Compatibility renderer never draws (the
## screen was the inside of his hair). Now his meshes sit alone on visual layer 20 and the view camera drops that layer
## from its cull mask while it is this close (nothing else in the game uses visual layers or cull masks). `near_fade`
## still ramps 0 -> 0.8 over 0.15 s for anything that reads it.
const NEAR_FADE_IN := 0.7
const NEAR_FADE_OUT := 0.9
const NEAR_FADE_MAX := 0.8
const TEO_VIS_LAYER := 1 << 19
var near_fade := 0.0
var near_hidden := false
var _near_fading := false
var _near_cam: Camera3D
var _fade_meshes: Array[GeometryInstance3D] = []

func head_point() -> Vector3:
	return global_position + Vector3(0, 0.7, 0) # origin stands 0.9 m above the feet: head ~1.6 m above the ground

func _update_near_fade(delta: float) -> void:
	if view_cam == null:
		return
	var d := view_cam.global_position.distance_to(head_point())
	if d < NEAR_FADE_IN:
		_near_fading = true
	elif d > NEAR_FADE_OUT:
		_near_fading = false
	_set_near_hidden(_near_fading)
	var goal := NEAR_FADE_MAX if _near_fading else 0.0
	near_fade = move_toward(near_fade, goal, NEAR_FADE_MAX * delta / 0.15)

func _set_near_hidden(h: bool) -> void:
	if h == near_hidden and _near_cam == view_cam:
		return
	if h:
		# art14 P4 (QA12-12): collect from the whole Player, not only `model`: the scarf strip (top_level), the extra body
		# meshes, the dodge afterimages and anything carried (lantern, satchel) were left at the lens. Re-collected on
		# every hide so things attached later are caught too.
		_fade_meshes.clear()
		for n in find_children("*", "GeometryInstance3D", true, false):
			var gi := n as GeometryInstance3D
			gi.layers = TEO_VIS_LAYER
			_fade_meshes.append(gi)
	if is_instance_valid(_near_cam):
		_near_cam.cull_mask |= TEO_VIS_LAYER
	near_hidden = h
	_near_cam = view_cam
	if h and view_cam:
		view_cam.cull_mask &= ~TEO_VIS_LAYER

func _update_camera(delta: float) -> void:
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if is_instance_valid(lock_target):
		# While locked, a right-stick flick switches target instead of turning the camera.
		if _flick_ready and absf(look.x) > 0.8:
			_flick_ready = false
			switch_lock(1 if look.x > 0 else -1)
		elif absf(look.x) < 0.3:
			_flick_ready = true
		look = Vector2.ZERO
	if look != Vector2.ZERO:
		_turn_camera(-look.x * stick_sensitivity * delta, -look.y * stick_sensitivity * delta)
	var squeeze := 0.0
	if is_instance_valid(lock_target):
		# Frame player + target: turn the camera so the target sits ahead and a little off-centre.
		var to := lock_target.global_position - global_position
		to.y = 0.0
		if to.length() > 0.5:
			var want_yaw := atan2(-to.x, -to.z)
			# art18 P1h (spec 18 ADDENDUM 2): the camera turns a little off the Teo -> target line so the target
			# stands BESIDE Teo on screen (right of him unless the camera already sat on the other side), not behind.
			if lock_target != _lock_side_for:
				_lock_side_for = lock_target
				_lock_side = -1.0 if angle_difference(want_yaw, cam_yaw.rotation.y) <= -0.1 else 1.0
			_lock_off = 0.0
			if not lock_target.is_in_group("boss"):
				var dist := to.length()
				_lock_off = _lock_side * asin(clampf(LOCK_SIDE_M / maxf(dist, 0.8), 0.0, 0.57)) * clampf((8.0 - dist) / 2.0, 0.0, 1.0)
			want_yaw += _lock_off
			if lock_yaw_guard.is_valid():
				want_yaw = float(lock_yaw_guard.call(global_position, want_yaw))
			# QA18-07: same 6/s lerp, but the step is capped at 300 deg/s (a retarget swing after a kill takes >= 0.6 s)
			var yaw_step := angle_difference(cam_yaw.rotation.y, want_yaw) * clampf(6.0 * delta, 0.0, 1.0)
			var yaw_cap := deg_to_rad(LOCK_YAW_MAX_DEG) * delta
			cam_yaw.rotation.y += clampf(yaw_step, -yaw_cap, yaw_cap)
		cam_pitch.rotation.x = lerpf(cam_pitch.rotation.x, lock_pitch(), clampf(3.0 * delta, 0.0, 1.0))
		# Squeezed against a wall (stairwell, corridor): the camera would sit on Teo's back and he would hide the
		# target, so it slides over his shoulder instead.
		if arm and arm.spring_length > 0.1:
			squeeze = clampf(1.0 - arm.get_hit_length() / (arm.spring_length * LOCK_SQUEEZE_AT), 0.0, 1.0)
	_lock_shoulder = lerpf(_lock_shoulder, squeeze * LOCK_SHOULDER, clampf(4.0 * delta, 0.0, 1.0))
	_talk_camera(delta)
	_update_fight_frame(delta)
	# Shake decays in real time so hit-stop doesn't freeze it.
	shake = maxf(shake - delta * 1.6, 0.0)
	if view_cam:
		view_cam.h_offset = randf_range(-1.0, 1.0) * shake * 0.35 + _lock_shoulder
		# In a two-shot the frame drops a little, so the two of them stand above the dialogue box.
		var drop := TALK_DROP if is_instance_valid(talk_focus) and _talk_side != 0.0 else 0.0
		_talk_drop = lerpf(_talk_drop, drop, clampf(3.5 * delta, 0.0, 1.0))
		view_cam.v_offset = randf_range(-1.0, 1.0) * shake * 0.35 - _talk_drop

# ---------------------------------------------------------------- camera modes (P2)

func enter_cam_zone(z: CameraZone) -> void:
	if not _zones.has(z):
		_zones.append(z)
	_set_zone(z)

func exit_cam_zone(z: CameraZone) -> void:
	_zones.erase(z)
	_zones = _zones.filter(func(x): return is_instance_valid(x))
	_set_zone(_zones.back() if _zones.size() > 0 else null)

func camera_mode_name() -> String:
	return ["orbit", "side", "top"][cam_mode]

func _set_zone(z: CameraZone) -> void:
	if z == cam_zone:
		return
	_prev_mode = cam_mode
	_prev_zone = cam_zone
	cam_zone = z
	cam_mode = z.mode if z else CameraZone.Mode.ORBIT
	# Start the new blend from wherever the view is now (handles a switch in the middle of a blend).
	cam_blend = 0.0
	if cam_mode == CameraZone.Mode.ORBIT and _prev_zone and view_cam:
		# Hand the orbit rig the yaw the fixed camera was looking along, so the blend back is short.
		var f := -view_cam.global_basis.z
		f.y = 0.0
		if f.length() > 0.1:
			cam_yaw.rotation.y = atan2(-f.x, -f.z)
	if cam_mode != CameraZone.Mode.ORBIT and is_instance_valid(lock_target):
		lock_target = null
		lock_changed.emit(null)

func _mode_transform(mode: int, zone: CameraZone) -> Transform3D:
	if mode == CameraZone.Mode.ORBIT or not is_instance_valid(zone):
		return camera.global_transform
	return zone.view_transform(global_position)

func _update_view(delta: float) -> void:
	if view_cam == null:
		return
	var target := _mode_transform(cam_mode, cam_zone)
	if cam_blend < 1.0:
		cam_blend = minf(cam_blend + delta / CAM_BLEND_TIME, 1.0)
		var from := _mode_transform(_prev_mode, _prev_zone)
		var w := smoothstep(0.0, 1.0, cam_blend)
		target = from.interpolate_with(target, w)
	# art16 P2: a staged shot (boss reveal, death beat) blends over whatever the mode camera does, like a zone
	if _stage_w > 0.0 or _stage_goal > 0.0:
		var rate := 1.0 / maxf(_stage_blend, 0.001)
		_stage_w = move_toward(_stage_w, _stage_goal, delta * rate)
		if _stage_w > 0.0:
			target = target.interpolate_with(_stage_xf, smoothstep(0.0, 1.0, _stage_w))
	view_cam.global_transform = target

# ---------------------------------------------------------------- stage camera (art16 P2)
## A fixed shot the scene asks for (belfry.gd: the Cantor's reveal, his death beat). view_cam blends to `xf` over
## `blend` s and holds it; clear_stage_cam() blends back to the mode camera (orbit / lock-on / zone), which kept
## running underneath, so lock-on and zones resume where they are.
var _stage_xf := Transform3D()
var _stage_w := 0.0
var _stage_goal := 0.0
var _stage_blend := 0.25

func set_stage_cam(xf: Transform3D, blend: float) -> void:
	_stage_xf = xf
	_stage_goal = 1.0
	_stage_blend = maxf(blend, 0.001)
	if blend <= 0.0:
		_stage_w = 1.0

func clear_stage_cam(blend: float) -> void:
	_stage_goal = 0.0
	_stage_blend = maxf(blend, 0.001)
	if blend <= 0.0:
		_stage_w = 0.0

func stage_cam_on() -> bool:
	return _stage_goal > 0.0 or _stage_w > 0.0

## art16 P2b: a framing the scene asks for in a fight (Belfry phase 2): the orbit/lock-on arm goes to `arm_len` m
## and the pitch to `pitch_deg` over `blend` s and stays; clear_fight_frame() blends the arm back (the lock-on pitch
## lerp takes the pitch back by itself).
var _frame_on := false
var _frame_w := 0.0
var _frame_blend := 0.8
var _frame_arm := 7.5
var _frame_pitch := 0.0
var _frame_from := Vector2.ZERO # arm, pitch when the framing started / ended
var _frame_base_arm := -1.0

func set_fight_frame(arm_len: float, pitch_deg: float, blend: float) -> void:
	if arm == null:
		return
	if _frame_base_arm < 0.0:
		_frame_base_arm = arm.spring_length
	_frame_on = true
	_frame_w = 0.0
	_frame_blend = maxf(blend, 0.001)
	_frame_arm = arm_len
	_frame_pitch = deg_to_rad(pitch_deg)
	_frame_from = Vector2(arm.spring_length, cam_pitch.rotation.x)

func clear_fight_frame(blend: float) -> void:
	if not _frame_on or arm == null:
		return
	_frame_on = false
	_frame_w = 0.0
	_frame_blend = maxf(blend, 0.001)
	_frame_from = Vector2(arm.spring_length, cam_pitch.rotation.x)

func fight_frame_on() -> bool:
	return _frame_on

func _update_fight_frame(delta: float) -> void:
	if arm == null or _frame_base_arm < 0.0:
		return
	_frame_w = minf(_frame_w + delta / _frame_blend, 1.0)
	var w := smoothstep(0.0, 1.0, _frame_w)
	if _frame_on:
		arm.spring_length = lerpf(_frame_from.x, _frame_arm, w)
		cam_pitch.rotation.x = lerp_angle(_frame_from.y, _frame_pitch, w)
	else:
		arm.spring_length = lerpf(_frame_from.x, _frame_base_arm, w)
		if _frame_w >= 1.0:
			_frame_base_arm = -1.0


## art13 (QA12-09): Space advances a dialogue line; outside a fight it must not also make Teo hop. In a fight (any
## enemy alive in the scene) the jump still works, a bell ring may roll in under a line.
func _talking_calm() -> bool:
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	if box == null or not box.panel.visible:
		return false
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and not (e as Node).is_queued_for_deletion():
			return false
	return true
