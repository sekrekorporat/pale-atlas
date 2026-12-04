## Teo's wickblade (docs/STORY.md): a light single-edged sword with an ember burning in its hollow spine, and his
## mother's courier lantern. Built from primitives here; local +Z is the blade direction, origin in the grip.
class_name Wickblade
extends RefCounted

## Distance from the grip origin to where the blade ends (the tip prism adds ~0.08). Short enough to carry on the back.
const BLADE := 0.88
const TIP := BLADE + 0.08

static func _mat(c: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

static func _glow(c: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m

static func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	b.material = mat
	mi.mesh = b
	mi.position = pos
	parent.add_child(mi)
	return mi

## Where the wickblade sits in a Humanoid's right hand (a transform for a child of `attach("hand_r")`).
## Rest pose is a T-pose, palms down, character facing +Z: grip across the palm, blade pointing forward.
static func hand_xf(h: Humanoid) -> Transform3D:
	var palm := h.bone_rest_pos("hand_r").lerp(h.bone_rest_pos("middle_01_r"), 0.75) + Vector3(0, -0.035, 0)
	return h.rest_local("hand_r", Transform3D(Basis.IDENTITY, palm))

static func build() -> Node3D:
	var root := Node3D.new()
	root.name = "Wickblade"
	var steel := _mat(Color(0.62, 0.64, 0.68), 0.28, 0.9)
	var dark := _mat(Color(0.12, 0.1, 0.09), 0.6, 0.3)
	var leather := _mat(Color(0.2, 0.12, 0.08), 0.7, 0.0)
	# grip, pommel, guard
	var grip := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = 0.016
	gm.bottom_radius = 0.018
	gm.height = 0.2
	gm.radial_segments = 8
	gm.material = leather
	grip.mesh = gm
	grip.rotation.x = PI / 2
	grip.position.z = 0.02
	root.add_child(grip)
	_box(root, Vector3(0.03, 0.04, 0.03), Vector3(0, 0, -0.09), dark)
	_box(root, Vector3(0.03, 0.11, 0.022), Vector3(0, 0.005, 0.13), dark)
	# blade: single edge down (-Y), hollow spine up top with the ember showing through
	var blade := MeshInstance3D.new()
	var pm := PrismMesh.new() # triangular section = an edge
	pm.size = Vector3(0.012, 0.05, BLADE - 0.14)
	pm.material = steel
	blade.mesh = pm
	blade.rotation.z = PI # point of the prism (the edge) downward
	blade.position = Vector3(0, -0.012, 0.14 + (BLADE - 0.14) * 0.5)
	root.add_child(blade)
	_box(root, Vector3(0.016, 0.012, BLADE - 0.16), Vector3(0, 0.02, 0.14 + (BLADE - 0.16) * 0.5), dark)
	_box(root, Vector3(0.008, 0.008, BLADE - 0.4), Vector3(0, 0.028, 0.2 + (BLADE - 0.4) * 0.5), _glow(Color(1.0, 0.55, 0.2), 1.7)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tip := MeshInstance3D.new()
	var tm := PrismMesh.new()
	tm.size = Vector3(0.012, 0.1, 0.062)
	tm.material = steel
	tip.mesh = tm
	tip.rotation.x = PI / 2
	tip.position = Vector3(0, 0.0, BLADE + 0.05)
	root.add_child(tip)
	return root

## The scabbard that stays on Teo's back: same local frame as the sword (+Z along the blade), open at the guard.
static func build_scabbard() -> Node3D:
	var root := Node3D.new()
	root.name = "Scabbard"
	var leather := _mat(Color(0.17, 0.1, 0.07), 0.62, 0.0)
	var brass := _mat(Color(0.45, 0.33, 0.14), 0.4, 0.8)
	var strap := _mat(Color(0.2, 0.13, 0.09), 0.7, 0.0)
	var top := 0.16
	var length := TIP - top + 0.02
	_box(root, Vector3(0.03, 0.075, length), Vector3(0, -0.004, top + length * 0.5), leather)
	_box(root, Vector3(0.036, 0.083, 0.035), Vector3(0, -0.004, top + 0.017), brass)          # throat
	_box(root, Vector3(0.034, 0.079, 0.05), Vector3(0, -0.004, top + length - 0.02), brass)    # chape
	for z in [top + 0.12, top + 0.42]:                                                         # the two strap loops
		_box(root, Vector3(0.04, 0.088, 0.03), Vector3(0, -0.004, z), strap)
	return root

static func build_lantern() -> Node3D:
	var root := Node3D.new()
	root.name = "CourierLantern"
	var brass := _mat(Color(0.45, 0.33, 0.14), 0.4, 0.8)
	_box(root, Vector3(0.07, 0.015, 0.07), Vector3(0, 0.055, 0), brass)
	_box(root, Vector3(0.07, 0.015, 0.07), Vector3(0, -0.055, 0), brass)
	_box(root, Vector3(0.05, 0.095, 0.05), Vector3.ZERO, _glow(Color(1.0, 0.72, 0.38), 1.5)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_box(root, Vector3(0.008, 0.1, 0.008), Vector3(sx * 0.03, 0, sz * 0.03), brass)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.7, 0.4)
	l.light_energy = 0.5
	l.omni_range = 3.5
	l.shadow_enabled = false
	root.add_child(l)
	return root
