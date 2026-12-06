## A talking human of the cast (docs/ART.md "Characters"): a Humanoid built by tools/assets/build_character.py plus
## what makes a person feel present: they stand in their own idle, turn to face Teo when he talks to them, follow him
## with their head when he walks by, and play a talk clip while their own line is on screen (they watch the
## DialogueBox themselves, so story scripts only place them). `Npc.create("Mirela")`.
class_name Npc
extends Node3D

## model, height scale (model metres × scale), idle + talk clips, bone scales (age), props, body radius.
## A child is not a small adult: a big head on a thin neck, narrow shoulders, short thin legs and arms, small hands.
## (Thigh scale shortens the whole leg; Humanoid.set_proportions lowers the model so the feet stay down.)
const CHILD := {"Head": 1.36, "neck_01": 0.9, "clavicle_l": 0.86, "clavicle_r": 0.86, "upperarm_l": 1.03, "upperarm_r": 1.03,
	"hand_l": 0.94, "hand_r": 0.94, "thigh_l": 0.87, "thigh_r": 0.87, "foot_l": 1.08, "foot_r": 1.08}
const CAST := {
	"Mirela": {"model": "res://assets/characters/mirela/mirela.gltf", "scale": 0.94, "idle": "Idle_FoldArms", "talk": "Idle_Talking",
		"props": ["patch", "satchel"], "iris": [Color(0.2, 0.27, 0.24), 0.086], "radius": 0.3},
	"Oona": {"model": "res://assets/characters/oona/oona.gltf", "scale": 0.92, "idle": "Idle_Apron", "talk": "Idle_Talking", "props": ["baker"], "iris": [Color(0.34, 0.19, 0.08), 0.088], "radius": 0.34},
	"Pip": {"model": "res://assets/characters/pip/pip.gltf", "scale": 0.7, "idle": "Idle_Talking", "talk": "Idle_Talking",
		"proportions": CHILD, "iris": [Color(0.3, 0.24, 0.1), 0.098], "radius": 0.2, "idle_speed": 1.25},
	"Wren": {"model": "res://assets/characters/wren/wren.gltf", "scale": 0.67, "idle": "Idle", "talk": "Idle_No",
		"proportions": CHILD, "iris": [Color(0.2, 0.11, 0.05), 0.098], "radius": 0.2},
	# art20 P2 (spec 20): Thistlecombe's townsfolk. Recolours of the four shipped models (0 new bytes): "tint" =
	# {material name: albedo} on duplicates of the model's own materials; other height and build; each does ONE job.
	# Albedo in sRGB like the imported ones (the models' own: Mirela coat ~(0.33, 0.25, 0.15), grey hair; Oona blue
	# dress ~(0.29, 0.33, 0.41); Pip ochre tunic; Wren red-brown dress): every townsperson differs from the cast and each other in coat AND hair
	# (Hobb sage / grey, Sefa plum / white, Ilse linen / auburn, Dunn charcoal / dark brown, Garrow fawn / black).
	# art24a A1 (spec 24 A1, QA 23 pre-flight: at 5-15 m people read by coat value, hair value and stance, not faces):
	# every adult in the hub has its OWN idle (Mirela fold, Oona hands on her apron, Hobb hands on hips, Sefa sits, Ilse
	# at the line, Dunn arms crossed low with a slow weight shift, Garrow hands behind his back + a brimmed hat), the
	# children keep theirs. The four new idles are built in code from the shared "Idle" (POSES below: no new file).
	# Value split: Hobb goes to light linen (market view: next to Mirela's dark coat), Sefa to pale heather with a plum
	# apron (START view: next to Oona's blue and Mirela's brown); Dunn stays charcoal.
	# art26a A0.3: Hobb's linen one step down (0.68 -> 0.52): in the street_square PLAY frame he and Sefa both read
	# ~0.49 rendered torso luma (spread 0.187 < 0.20 with Oona); START (Mirela / Oona / Sefa) is untouched.
	# "repeat" = seconds of rest between plays of a one-shot clip; "turn": false = the body never turns (sitting).
	"Hobb": {"model": "res://assets/characters/pip/pip.gltf", "scale": 1.0, "idle": "Idle_Akimbo", "talk": "Idle_Talking",
		"tint": {"pip_tunic": Color(0.52, 0.48, 0.4), "pip_hair": Color(0.55, 0.53, 0.5), "pip_breeches": Color(0.25, 0.22, 0.18), "pip_brows": Color(0.46, 0.44, 0.41)},
		"proportions": {"Head": 0.97, "clavicle_l": 1.06, "clavicle_r": 1.06},
		"iris": [Color(0.24, 0.2, 0.14), 0.084], "radius": 0.3},
	"Sefa": {"model": "res://assets/characters/oona/oona.gltf", "scale": 0.9, "idle": "Sitting_Idle", "talk": "Sitting_Talking",
		"tint": {"oona_dress": Color(0.68, 0.62, 0.64), "oona_skirt": Color(0.68, 0.62, 0.64), "oona_apron": Color(0.42, 0.26, 0.32), "oona_sash": Color(0.45, 0.38, 0.28), "oona_hair": Color(0.68, 0.66, 0.62), "oona_brows": Color(0.55, 0.53, 0.5)},
		"iris": [Color(0.22, 0.25, 0.28), 0.084], "radius": 0.3, "turn": false},
	"Ilse": {"model": "res://assets/characters/wren/wren.gltf", "scale": 0.95, "idle": "Interact", "talk": "Idle_Talking",
		"tint": {"wren_dress": Color(0.62, 0.55, 0.42), "wren_skirt": Color(0.62, 0.55, 0.42), "wren_hair": Color(0.4, 0.22, 0.1)},
		"iris": [Color(0.18, 0.24, 0.2), 0.086], "radius": 0.28, "idle_speed": 0.5, "repeat": 2.0},
	"Dunn": {"model": "res://assets/characters/mirela/mirela.gltf", "scale": 1.0, "idle": "Idle_FoldLow", "talk": "Idle_Talking", "idle_speed": 0.5,
		"tint": {"mirela_coat": Color(0.27, 0.28, 0.3), "mirela_coatskirt": Color(0.27, 0.28, 0.3), "mirela_shawl": Color(0.55, 0.45, 0.3), "mirela_hair": Color(0.2, 0.14, 0.09), "mirela_brows": Color(0.16, 0.11, 0.07)},
		"proportions": {"clavicle_l": 1.04, "clavicle_r": 1.04},
		"iris": [Color(0.3, 0.2, 0.1), 0.086], "radius": 0.3},
	"Garrow": {"model": "res://assets/characters/pip/pip.gltf", "scale": 1.02, "idle": "Idle_HandsBack", "talk": "Idle_Talking", "props": ["hat"],
		"tint": {"pip_tunic": Color(0.42, 0.36, 0.3), "pip_hair": Color(0.12, 0.1, 0.08), "pip_breeches": Color(0.28, 0.25, 0.21), "pip_brows": Color(0.1, 0.08, 0.06)},
		"proportions": {"Head": 0.96, "clavicle_l": 1.08, "clavicle_r": 1.08},
		"iris": [Color(0.2, 0.14, 0.08), 0.082], "radius": 0.3},
}
const TURN_SPEED := 5.0

## art24a A1: idles built in code (no new animation file): the shared "Idle" (breathing, head, spine) with both arms
## posed by a two-bone IK solve, baked as constant rotation keys for clavicle / upperarm / lowerarm / hand.
## Per side: [wrist target relative to the pelvis (skeleton rest space: +Z = the person's front, +X = their left),
## elbow pole relative to the shoulder]. "lean" = a slow side-to-side lean of the upper body (rad, one cycle per clip,
## the pelvis shifts the other way): a weight shift. Each clip is built once, on the first person who uses it, with
## that person's own shoulder scale (proportions), and added to the shared library (Humanoid.library()).
const POSES := {
	"Idle_HandsBack": {"base": "Idle", "l": [Vector3(0.035, 0.12, -0.165), Vector3(0.25, -0.2, -0.45)],
		"r": [Vector3(-0.035, 0.135, -0.18), Vector3(-0.25, -0.2, -0.45)]},
	"Idle_Apron": {"base": "Idle", "l": [Vector3(0.05, 0.14, 0.175), Vector3(0.4, -0.25, -0.15)],
		"r": [Vector3(-0.02, 0.155, 0.195), Vector3(-0.4, -0.25, -0.15)]},
	"Idle_FoldLow": {"base": "Idle", "l": [Vector3(-0.06, 0.2, 0.175), Vector3(0.35, -0.2, 0.1)],
		"r": [Vector3(0.06, 0.215, 0.225), Vector3(-0.35, -0.2, 0.1)], "lean": 0.045},
	"Idle_Akimbo": {"base": "Idle", "l": [Vector3(0.19, 0.07, 0.0), Vector3(0.45, -0.15, -0.25)],
		"r": [Vector3(-0.19, 0.07, 0.0), Vector3(-0.45, -0.15, -0.25)]},
}

## Wrist positions (skeleton space) the last make_pose_clip solved, per clip and side (tests read them).
static var pose_wrists := {}

static func make_pose_clip(h: Humanoid, clip: String, proportions := {}) -> void:
	var lib := Humanoid.library()
	if lib.has_animation(clip) or not POSES.has(clip):
		return
	var pz: Dictionary = POSES[clip]
	var base_name: String = pz.get("base", "Idle")
	var base: Animation = lib.get_animation(base_name)
	if base == null:
		return
	var a := base.duplicate() as Animation
	var sk := h.skeleton
	var pre := String(a.track_get_path(0)).get_slice(":", 0) # "<skeleton>" as the library's tracks name it
	# Solve against the base clip's own body at t = 0 (its spine and pelvis are not at rest: a rest solve put the
	# wrists 4-16 cm off once the clip played).
	h.anim.play(Humanoid.LIB + "/" + base_name, 0.0)
	h.anim.seek(0.0, true)
	var ip := sk.find_bone("pelvis")
	var pel := sk.get_bone_global_pose(ip)
	var rp := pel.basis.orthonormalized() * sk.get_bone_global_rest(ip).basis.orthonormalized().inverse()
	var wr := {}
	for side in ["l", "r"]:
		var sd: Array = pz[side]
		var q := _arm_ik(sk, side, pel.origin + rp * (sd[0] as Vector3), sd[1], float(proportions.get("clavicle_" + side, 1.0)))
		for bone in q:
			_const_rot(a, "%s:%s" % [pre, bone], q[bone])
		wr[side] = q["_wrist"]
	pose_wrists[clip] = wr
	if pz.has("lean"):
		_lean(a, sk, pre, float(pz["lean"]))
	lib.add_animation(clip, a)

## Two-bone IK on the current pose of the chest (spine_03). Returns {bone name: local rotation} for clavicle (rest),
## upperarm, lowerarm, hand (rest local: a straight wrist), and "_wrist" (where the wrist lands, skeleton space).
## The elbow bends like an elbow: the rig's T-pose arm (palm down) flexes toward the front, so the rest hinge = upper
## dir x FRONT, and the solved hinge = upper dir x forearm dir (frame-to-frame rotation, no twist guess).
## `cs` = the clavicle's pose scale (it lengthens the whole arm about the clavicle head). `pole_off` is in the chest's
## frame (rest axes turned with the chest).
static func _arm_ik(sk: Skeleton3D, side: String, target: Vector3, pole_off: Vector3, cs := 1.0) -> Dictionary:
	var ic := sk.find_bone("clavicle_" + side)
	var iu := sk.find_bone("upperarm_" + side)
	var il := sk.find_bone("lowerarm_" + side)
	var ih := sk.find_bone("hand_" + side)
	var isp := sk.get_bone_parent(ic)
	var chest := sk.get_bone_global_pose(isp)
	chest.basis = chest.basis.orthonormalized()
	var rc := chest.basis * sk.get_bone_global_rest(isp).basis.orthonormalized().inverse() # the chest's turn from rest
	var gc := chest * sk.get_bone_rest(ic)
	var gu := gc * sk.get_bone_rest(iu)
	var gl := gu * sk.get_bone_rest(il)
	var gh := gl * sk.get_bone_rest(ih)
	# solve in the unscaled arm: a target seen from the clavicle head shrinks by the clavicle scale
	var t := gc.origin + (target - gc.origin) / maxf(cs, 0.01)
	var sp := gu.origin
	var la := sp.distance_to(gl.origin)
	var lb := gl.origin.distance_to(gh.origin)
	var d := clampf(sp.distance_to(t), absf(la - lb) + 0.01, la + lb - 0.004)
	var u := (t - sp).normalized()
	var po := rc * pole_off
	var pv := po - u * po.dot(u)
	if pv.length() < 0.001:
		pv = Vector3(0, -1, 0) - u * u.y
	pv = pv.normalized()
	var cs_ := (la * la + d * d - lb * lb) / (2.0 * la * d)
	var sn := sqrt(maxf(0.0, 1.0 - cs_ * cs_))
	var e2 := sp + la * (cs_ * u + sn * pv)
	var t2 := sp + u * d
	var ur := (gl.origin - sp).normalized()
	var hr := ur.cross(rc * Vector3(0, 0, 1)).normalized()
	var un := (e2 - sp).normalized()
	var fn := (t2 - e2).normalized()
	var hn := un.cross(fn)
	if hn.length() < 0.0001:
		hn = hr
	hn = hn.normalized()
	var fr_rest := Basis(ur, hr, ur.cross(hr))
	var fr_new := Basis(un, hn, un.cross(hn))
	var q1 := fr_new * fr_rest.inverse()
	var bu := q1 * gu.basis.orthonormalized()
	var q2 := Basis(hn, un.angle_to(fn))
	var bl := q2 * q1 * gl.basis.orthonormalized()
	var bh := q2 * q1 * gh.basis.orthonormalized()
	return {
		"clavicle_" + side: sk.get_bone_rest(ic).basis.get_rotation_quaternion(),
		"upperarm_" + side: (gc.basis.orthonormalized().inverse() * bu).get_rotation_quaternion(),
		"lowerarm_" + side: (bu.inverse() * bl).get_rotation_quaternion(),
		"hand_" + side: (bl.inverse() * bh).get_rotation_quaternion(),
		"_wrist": gc.origin + (t2 - gc.origin) * cs,
	}

static func _const_rot(a: Animation, path: String, q) -> void:
	if not (q is Quaternion):
		return
	var tr := a.find_track(NodePath(path), Animation.TYPE_ROTATION_3D)
	if tr < 0:
		tr = a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(tr, NodePath(path))
	while a.track_get_key_count(tr) > 0:
		a.track_remove_key(tr, 0)
	a.rotation_track_insert_key(tr, 0.0, q)
	a.rotation_track_insert_key(tr, a.length, q)

## A slow lean of the chest to one side and back (one cycle per clip) about the skeleton's front axis, the neck
## leaning back the other way so the head stays level, the pelvis shifting 1.2 cm against it.
static func _lean(a: Animation, sk: Skeleton3D, pre: String, amp: float) -> void:
	var steps := maxi(8, int(a.length * 15.0))
	for spec in [["spine_02", 1.0], ["neck_01", -0.8]]:
		var bi := sk.find_bone(spec[0])
		var par := sk.get_bone_global_rest(sk.get_bone_parent(bi)).basis.orthonormalized()
		var path := NodePath("%s:%s" % [pre, spec[0]])
		var tr := a.find_track(path, Animation.TYPE_ROTATION_3D)
		var samples: Array[Quaternion] = []
		for k in steps + 1:
			var tm := a.length * k / steps
			samples.append(a.rotation_track_interpolate(tr, tm) if tr >= 0 else sk.get_bone_rest(bi).basis.get_rotation_quaternion())
		if tr < 0:
			tr = a.add_track(Animation.TYPE_ROTATION_3D)
			a.track_set_path(tr, path)
		while a.track_get_key_count(tr) > 0:
			a.track_remove_key(tr, 0)
		for k in steps + 1:
			var th: float = amp * float(spec[1]) * sin(TAU * k / steps)
			var dq := (par.inverse() * Basis(Vector3(0, 0, 1), th) * par).get_rotation_quaternion()
			a.rotation_track_insert_key(tr, a.length * k / steps, (dq * samples[k]).normalized())
	var pp := NodePath("%s:pelvis" % pre)
	var pt := a.find_track(pp, Animation.TYPE_POSITION_3D)
	if pt >= 0:
		var ps: Array[Vector3] = []
		for k in steps + 1:
			ps.append(a.position_track_interpolate(pt, a.length * k / steps))
		while a.track_get_key_count(pt) > 0:
			a.track_remove_key(pt, 0)
		for k in steps + 1:
			a.position_track_insert_key(pt, a.length * k / steps, ps[k] + Vector3(-0.012 * sin(TAU * k / steps) * signf(amp), 0, 0))
## Teo closer than this gets a look; closer than FACE_RANGE while this NPC's conversation runs gets the whole body.
const LOOK_RANGE := 7.0
const FACE_RANGE := 4.5

const LENS_R := 0.75 # the model hides while the camera is this close to the body's axis
var who := ""
var human: Humanoid
var look: HeadLook
var talking := false
## Yaw the body eases toward (model forward = +Z); `home_yaw` is where they return when Teo leaves.
var want_yaw := 0.0
var home_yaw := 0.0
var _player: Node3D
var _in_conversation := false

static func has(npc_name: String) -> bool:
	return CAST.has(npc_name) and ResourceLoader.exists(CAST[npc_name]["model"])

static func create(npc_name: String) -> Npc:
	var n := Npc.new()
	n.who = npc_name
	n.name = npc_name
	n._build()
	return n

func _build() -> void:
	var c: Dictionary = CAST[who]
	human = Humanoid.create(c["model"], c["scale"])
	human.set_proportions(c.get("proportions", {}))
	if c.has("tint"):
		_tint(c["tint"])
	if human.face and c.has("iris"):
		human.face.set_iris(c["iris"][0], c["iris"][1])
	add_child(human)
	if POSES.has(c["idle"]) and not human.has_clip(c["idle"]):
		make_pose_clip(human, c["idle"], c.get("proportions", {}))
	human.play(c["idle"], 0.0, c.get("idle_speed", 1.0))
	# Start each person at a different point of the loop so a group doesn't breathe in unison.
	human.anim.seek(fmod(float(who.hash() % 1000) / 1000.0 * human.clip_length(c["idle"]), maxf(human.clip_length(c["idle"]), 0.01)), true)
	look = HeadLook.new()
	look.name = "HeadLook"
	human.skeleton.add_child(look)
	var body := StaticBody3D.new()
	body.name = "Body"
	body.collision_layer = Layers.bit(Layers.WORLD)
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = c.get("radius", 0.3)
	cap.height = maxf(height(), cap.radius * 2.0)
	shape.shape = cap
	shape.position.y = cap.height / 2.0
	body.add_child(shape)
	add_child(body)
	for p in c.get("props", []):
		call("_prop_" + p)
	add_to_group("humans")

## art20 P2: recolour by material name on duplicates (the shipped person keeps their own materials).
func _tint(t: Dictionary) -> void:
	for mi: MeshInstance3D in human.model.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(s)
			if m == null:
				m = mi.mesh.surface_get_material(s)
			if m is BaseMaterial3D and t.has(m.resource_name):
				var key := "%s/%s/%s" % [CAST[who]["model"], m.resource_name, t[m.resource_name]]
				if not _tints.has(key):
					var d := (m as BaseMaterial3D).duplicate() as BaseMaterial3D
					d.albedo_color = t[m.resource_name]
					_tints[key] = d
				mi.set_surface_override_material(s, _tints[key])
				tinted += 1

## Tinted copies, shared and kept for the whole run (a copy freed with its scene while the renderer still had the
## instance queued printed "material is null" in headless runs).
static var _tints := {}
## Surfaces recoloured by _tint (tests read it).
var tinted := 0
## art20 P2: a one-shot job clip ("repeat") rests this long between plays.
var _rest := 0.0

## Standing height in metres (top of the head, hair not counted).
func height() -> float:
	var c: Dictionary = CAST[who]
	var top: float = human.bone_rest_pos("Head").y + 0.21 * float(c.get("proportions", {}).get("Head", 1.0))
	return (top - human.foot_drop) * float(c["scale"])

func eye_height() -> float:
	return height() - 0.11

func place(pos: Vector3, yaw := 0.0) -> void:
	position = pos
	rotation.y = yaw
	home_yaw = yaw
	want_yaw = yaw

## Turn the body toward a world point (eased in _process; `instant` for tests and cuts).
func face(point: Vector3, instant := false) -> void:
	var d := point - global_position
	if Vector2(d.x, d.z).length() < 0.05:
		return
	var parent_yaw := 0.0
	var par := get_parent() as Node3D
	if par:
		parent_yaw = par.global_rotation.y
	want_yaw = atan2(d.x, d.z) - parent_yaw
	if instant:
		rotation.y = want_yaw

func set_talking(on: bool) -> void:
	if on == talking:
		return
	talking = on
	var c: Dictionary = CAST[who]
	if on:
		human.play(c["talk"], 0.25)
	else:
		human.play(c["idle"], 0.35, c.get("idle_speed", 1.0))

func _process(delta: float) -> void:
	# art05: when the camera swings round Teo during a talk it can pass through a person, and the body would fill
	# the screen for those frames. Hide the model while the lens is inside it.
	var vcam := get_viewport().get_camera_3d()
	if vcam and human:
		var cd := vcam.global_position - global_position
		human.visible = not (Vector2(cd.x, cd.z).length() < LENS_R and cd.y > -0.2 and cd.y < 2.3)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node3D
	var box := get_tree().get_first_node_in_group("dialogue_box") as DialogueBox
	var speaking := box != null and box.panel.visible and box.current_speaker == who
	set_talking(speaking)
	var near := 99.0
	if _player:
		near = _player.global_position.distance_to(global_position)
	# A conversation is "ours" from our first line until the box closes; face Teo for all of it.
	if speaking and near < FACE_RANGE + 3.0:
		_in_conversation = true
	elif box == null or not box.panel.visible:
		_in_conversation = false
	# Tell Teo's camera who he is talking to (two-shot), and let go when the box closes.
	if _player is Player:
		var pl := _player as Player
		if _in_conversation and pl.talk_focus == null:
			pl.set_talk_focus(self)
		elif not _in_conversation and pl.talk_focus == self:
			pl.set_talk_focus(null)
	var c: Dictionary = CAST[who]
	if c.has("repeat") and not talking and not human.anim.is_playing():
		_rest += delta
		if _rest >= float(c["repeat"]):
			_rest = 0.0
			human.play(c["idle"], 0.2, c.get("idle_speed", 1.0), 0.0, true)
	if not c.get("turn", true):
		pass # seated: the head looks, the body stays on the bench
	elif _in_conversation and _player:
		face(_player.global_position)
	elif near > LOOK_RANGE:
		want_yaw = home_yaw
	rotation.y = lerp_angle(rotation.y, want_yaw, clampf(TURN_SPEED * delta, 0.0, 1.0))
	look.looking = _player != null and near < LOOK_RANGE
	if look.looking:
		look.target = _player.global_position + Vector3(0, 0.62, 0)
	# the eyes go first, the head follows (HeadLook leaves the eyes what it has not turned yet)
	if human.face:
		if look.looking and look.eye_valid:
			human.face.look_at_angles(look.eye_yaw, look.eye_pitch)
		else:
			human.face.release()

# ---------- props (bone attachments, built from primitives like the wickblade) ----------
static func _mat(c: Color, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

func _mesh_on(bone: String, mesh: Mesh, xf: Transform3D) -> MeshInstance3D:
	var slot := human.skeleton.get_node_or_null("On_" + bone) as BoneAttachment3D
	if slot == null:
		slot = human.attach(bone)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	slot.add_child(mi)
	mi.transform = human.rest_local(bone, xf)
	return mi

## Mirela's eye patch: a leather pad over her left eye and a thin strap round the head.
func _prop_patch() -> void:
	var head := human.bone_rest_pos("Head")
	var leather := _mat(Color(0.07, 0.06, 0.06), 0.55)
	var pad := SphereMesh.new()
	pad.radius = 0.5
	pad.height = 1.0
	pad.radial_segments = 12
	pad.rings = 6
	pad.material = leather
	var eye := head + Vector3(0.034, 0.105, 0.087)
	_mesh_on("Head", pad, Transform3D(Basis.from_euler(Vector3(-0.12, 0.3, 0.0)).scaled(Vector3(0.05, 0.04, 0.018)), eye)).name = "EyePatch"
	var strap := TorusMesh.new()
	strap.inner_radius = 0.097
	strap.outer_radius = 0.101
	strap.rings = 28
	strap.ring_segments = 6
	strap.material = leather
	# Tilted so it crosses the brow over the patch and sits low at the back of the skull.
	_mesh_on("Head", strap, Transform3D(Basis.from_euler(Vector3(0.0, 0.0, -0.36)) * Basis.from_scale(Vector3(0.79, 1.0, 1.02)), head + Vector3(0.0, 0.125, -0.008))).name = "PatchStrap"

## What says "baker" at a glance: a rolling pin pushed through the sash at her right hip and a linen cloth
## tucked in beside it (evals 03-05: nothing about Oona said what she does).
func _prop_baker() -> void:
	var hip := human.bone_rest_pos("pelvis")
	var wood := _mat(Color(0.62, 0.45, 0.27), 0.55)
	var lean := Basis.from_euler(Vector3(deg_to_rad(-8.0), 0, deg_to_rad(24.0)))
	var at := hip + Vector3(-0.115, 0.075, 0.15)
	var barrel := CylinderMesh.new()
	barrel.top_radius = 0.026
	barrel.bottom_radius = 0.026
	barrel.height = 0.24
	barrel.radial_segments = 10
	barrel.material = wood
	_mesh_on("pelvis", barrel, Transform3D(lean, at)).name = "RollingPin"
	for side in [1.0, -1.0]:
		var grip := CylinderMesh.new()
		grip.top_radius = 0.011
		grip.bottom_radius = 0.013
		grip.height = 0.075
		grip.radial_segments = 8
		grip.material = wood
		_mesh_on("pelvis", grip, Transform3D(lean if side > 0.0 else lean * Basis(Vector3.RIGHT, PI), at + lean.y * 0.155 * side))
	var linen := _mat(Color(0.85, 0.82, 0.74), 0.95)
	var cloth := BoxMesh.new()
	cloth.size = Vector3(0.1, 0.2, 0.012)
	cloth.material = linen
	_mesh_on("pelvis", cloth, Transform3D(Basis.from_euler(Vector3(deg_to_rad(6.0), deg_to_rad(-38.0), deg_to_rad(4.0))), hip + Vector3(0.13, -0.055, 0.125))).name = "BakerCloth"
	var stripe := BoxMesh.new()
	stripe.size = Vector3(0.102, 0.016, 0.014)
	stripe.material = _mat(Color(0.29, 0.34, 0.41), 0.9)
	_mesh_on("pelvis", stripe, Transform3D(Basis.from_euler(Vector3(deg_to_rad(6.0), deg_to_rad(-38.0), deg_to_rad(4.0))), hip + Vector3(0.13, -0.125, 0.127)))

## Her paper satchel: canvas bag on the right hip with a flap, map rolls sticking out, a strap across the chest.
func _prop_satchel() -> void:
	var hip := human.bone_rest_pos("pelvis")
	var canvas := _mat(Color(0.56, 0.5, 0.38), 0.92)
	var bag := BoxMesh.new()
	bag.size = Vector3(0.11, 0.26, 0.3)
	bag.material = canvas
	_mesh_on("pelvis", bag, Transform3D(Basis.IDENTITY, hip + Vector3(-0.25, -0.02, 0.0))).name = "Satchel"
	var flap := BoxMesh.new()
	flap.size = Vector3(0.125, 0.12, 0.31)
	flap.material = _mat(Color(0.3, 0.2, 0.13), 0.6)
	_mesh_on("pelvis", flap, Transform3D(Basis.IDENTITY, hip + Vector3(-0.253, 0.06, 0.0)))
	for k in 2:
		var roll := CylinderMesh.new()
		roll.top_radius = 0.022
		roll.bottom_radius = 0.022
		roll.height = 0.34
		roll.radial_segments = 8
		roll.material = _mat(Color(0.86, 0.82, 0.7), 0.9)
		_mesh_on("pelvis", roll, Transform3D(Basis.from_euler(Vector3(0.25 - k * 0.45, 0, 0.08)), hip + Vector3(-0.25, 0.17, -0.06 + k * 0.1)))
	# Strap: hip bag up to the left shoulder, front and back, on the upper spine so it follows the torso.
	var chest := human.bone_rest_pos("spine_03")
	for side in [1.0, -1.0]:
		var a := hip + Vector3(-0.22, 0.1, 0.1 * side)
		var b := chest + Vector3(0.11, 0.2, 0.05 * side - 0.02)
		var mid := (a + b) * 0.5 + Vector3(0, 0, 0.075 * side)
		for seg in [[a, mid], [mid, b]]:
			var s := BoxMesh.new()
			var d: Vector3 = seg[1] - seg[0]
			s.size = Vector3(0.035, d.length(), 0.008)
			s.material = _mat(Color(0.3, 0.2, 0.13), 0.6)
			var yb := d.normalized()
			var zb := Vector3(0, 0, side)
			var xb := yb.cross(zb).normalized()
			zb = xb.cross(yb).normalized()
			_mesh_on("spine_02", s, Transform3D(Basis(xb, yb, zb), (seg[0] + seg[1]) * 0.5))

## art24a A1.1: Garrow's silhouette: a wide-brimmed felt hat (built in code, no collider). Brim 0.42 m across, crown
## 0.12 m tall, tilted a little forward, a darker band. It rides the Head bone, so it nods with him.
func _prop_hat() -> void:
	var head := human.bone_rest_pos("Head")
	var felt := _mat(Color(0.17, 0.14, 0.11), 0.9)
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(7.0))
	var root := Node3D.new()
	root.name = "GarrowHat"
	var slot := human.attach("Head")
	slot.add_child(root)
	root.transform = human.rest_local("Head", Transform3D(tilt, head + Vector3(0.0, 0.0, 0.0)))
	var brim := CylinderMesh.new()
	brim.top_radius = 0.21
	brim.bottom_radius = 0.215
	brim.height = 0.016
	brim.radial_segments = 20
	brim.material = felt
	var bm := MeshInstance3D.new()
	bm.name = "Brim"
	bm.mesh = brim
	bm.position = Vector3(0, 0.155, 0.005)
	root.add_child(bm)
	var crown := CylinderMesh.new()
	crown.top_radius = 0.098
	crown.bottom_radius = 0.118
	crown.height = 0.125
	crown.radial_segments = 16
	crown.material = felt
	var cm := MeshInstance3D.new()
	cm.name = "Crown"
	cm.mesh = crown
	cm.position = Vector3(0, 0.222, -0.005)
	root.add_child(cm)
	var band := CylinderMesh.new()
	band.top_radius = 0.116
	band.bottom_radius = 0.12
	band.height = 0.026
	band.radial_segments = 16
	band.material = _mat(Color(0.08, 0.07, 0.06), 0.7)
	var bd := MeshInstance3D.new()
	bd.name = "Band"
	bd.mesh = band
	bd.position = Vector3(0, 0.175, -0.005)
	root.add_child(bd)
