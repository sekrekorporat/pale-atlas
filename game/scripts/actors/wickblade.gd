## Teo's wickblade (docs/STORY.md): a light single-edged sword with an ember burning in its hollow spine, and his
## mother's courier lantern. Built from primitives here; local +Z is the blade direction, origin in the grip.
class_name Wickblade
extends RefCounted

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
	pm.size = Vector3(0.012, 0.05, 0.86)
	pm.material = steel
	blade.mesh = pm
	blade.rotation.z = PI # point of the prism (the edge) downward
	blade.position = Vector3(0, -0.012, 0.57)
	root.add_child(blade)
	_box(root, Vector3(0.016, 0.012, 0.84), Vector3(0, 0.02, 0.56), dark)
	_box(root, Vector3(0.008, 0.008, 0.6), Vector3(0, 0.028, 0.5), _glow(Color(1.0, 0.55, 0.2), 3.0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var tip := MeshInstance3D.new()
	var tm := PrismMesh.new()
	tm.size = Vector3(0.012, 0.1, 0.062)
	tm.material = steel
	tip.mesh = tm
	tip.rotation.x = PI / 2
	tip.position = Vector3(0, 0.0, 1.05)
	root.add_child(tip)
	return root

static func build_lantern() -> Node3D:
	var root := Node3D.new()
	root.name = "CourierLantern"
	var brass := _mat(Color(0.45, 0.33, 0.14), 0.4, 0.8)
	_box(root, Vector3(0.07, 0.015, 0.07), Vector3(0, 0.055, 0), brass)
	_box(root, Vector3(0.07, 0.015, 0.07), Vector3(0, -0.055, 0), brass)
	_box(root, Vector3(0.05, 0.095, 0.05), Vector3.ZERO, _glow(Color(1.0, 0.72, 0.38), 2.2)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
