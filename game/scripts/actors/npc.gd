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
	"Oona": {"model": "res://assets/characters/oona/oona.gltf", "scale": 0.92, "idle": "Idle", "talk": "Idle_Talking", "props": ["baker"], "iris": [Color(0.34, 0.19, 0.08), 0.088], "radius": 0.34},
	"Pip": {"model": "res://assets/characters/pip/pip.gltf", "scale": 0.7, "idle": "Idle_Talking", "talk": "Idle_Talking",
		"proportions": CHILD, "iris": [Color(0.3, 0.24, 0.1), 0.098], "radius": 0.2, "idle_speed": 1.25},
	"Wren": {"model": "res://assets/characters/wren/wren.gltf", "scale": 0.67, "idle": "Idle", "talk": "Idle_No",
		"proportions": CHILD, "iris": [Color(0.2, 0.11, 0.05), 0.098], "radius": 0.2},
	# art20 P2 (spec 20): Thistlecombe's townsfolk. Recolours of the four shipped models (0 new bytes): "tint" =
	# {material name: albedo} on duplicates of the model's own materials; other height and build; each does ONE job.
	# Albedo in sRGB like the imported ones (the models' own: Mirela coat ~(0.33, 0.25, 0.15), grey hair; Oona blue
	# dress ~(0.29, 0.33, 0.41); Pip ochre tunic; Wren red-brown dress): every townsperson differs from the cast and each other in coat AND hair
	# (Hobb sage / grey, Sefa plum / white, Ilse linen / auburn, Dunn charcoal / dark brown, Garrow fawn / black).
	# "repeat" = seconds of rest between plays of a one-shot clip; "turn": false = the body never turns (sitting).
	"Hobb": {"model": "res://assets/characters/pip/pip.gltf", "scale": 1.0, "idle": "Idle_FoldArms", "talk": "Idle_Talking",
		"tint": {"pip_tunic": Color(0.3, 0.36, 0.24), "pip_hair": Color(0.55, 0.53, 0.5), "pip_breeches": Color(0.25, 0.22, 0.18), "pip_brows": Color(0.46, 0.44, 0.41)},
		"proportions": {"Head": 0.97, "clavicle_l": 1.06, "clavicle_r": 1.06},
		"iris": [Color(0.24, 0.2, 0.14), 0.084], "radius": 0.3},
	"Sefa": {"model": "res://assets/characters/oona/oona.gltf", "scale": 0.9, "idle": "Sitting_Idle", "talk": "Sitting_Talking",
		"tint": {"oona_dress": Color(0.4, 0.24, 0.3), "oona_skirt": Color(0.4, 0.24, 0.3), "oona_apron": Color(0.66, 0.64, 0.58), "oona_sash": Color(0.45, 0.38, 0.28), "oona_hair": Color(0.68, 0.66, 0.62), "oona_brows": Color(0.55, 0.53, 0.5)},
		"iris": [Color(0.22, 0.25, 0.28), 0.084], "radius": 0.3, "turn": false},
	"Ilse": {"model": "res://assets/characters/wren/wren.gltf", "scale": 0.95, "idle": "Interact", "talk": "Idle_Talking",
		"tint": {"wren_dress": Color(0.62, 0.55, 0.42), "wren_skirt": Color(0.62, 0.55, 0.42), "wren_hair": Color(0.4, 0.22, 0.1)},
		"iris": [Color(0.18, 0.24, 0.2), 0.086], "radius": 0.28, "idle_speed": 0.5, "repeat": 2.0},
	"Dunn": {"model": "res://assets/characters/mirela/mirela.gltf", "scale": 1.0, "idle": "Idle", "talk": "Idle_Talking",
		"tint": {"mirela_coat": Color(0.27, 0.28, 0.3), "mirela_coatskirt": Color(0.27, 0.28, 0.3), "mirela_shawl": Color(0.55, 0.45, 0.3), "mirela_hair": Color(0.2, 0.14, 0.09), "mirela_brows": Color(0.16, 0.11, 0.07)},
		"proportions": {"clavicle_l": 1.04, "clavicle_r": 1.04},
		"iris": [Color(0.3, 0.2, 0.1), 0.086], "radius": 0.3},
	"Garrow": {"model": "res://assets/characters/pip/pip.gltf", "scale": 1.02, "idle": "Idle", "talk": "Idle_Talking",
		"tint": {"pip_tunic": Color(0.42, 0.36, 0.3), "pip_hair": Color(0.12, 0.1, 0.08), "pip_breeches": Color(0.28, 0.25, 0.21), "pip_brows": Color(0.1, 0.08, 0.06)},
		"proportions": {"Head": 0.96, "clavicle_l": 1.08, "clavicle_r": 1.08},
		"iris": [Color(0.2, 0.14, 0.08), 0.082], "radius": 0.3},
}
const TURN_SPEED := 5.0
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
