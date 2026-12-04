## A ribbon that follows the real blade through a swing: every physics frame feed() takes the blade's base and tip
## (world space); the mesh joins the last few samples, newest brightest, fading toward the grip and with age.
## Between samples the blade direction is slerped, so a fast swing is an arc and not a fan of flat facets.
class_name BladeTrail
extends MeshInstance3D

const LIFE := 0.16
const SUBDIV := 4

var _im := ImmediateMesh.new()
var _mat := StandardMaterial3D.new()
var _samples: Array = [] # [base, tip, age]
var color := Color(1.0, 0.9, 0.7)

func _init() -> void:
	top_level = true
	mesh = _im
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.vertex_color_use_as_albedo = true
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.albedo_color = Color(1.7, 1.5, 1.2) # HDR: the trail blooms a little (glow threshold 1.25)
	material_override = _mat

func _ready() -> void:
	global_transform = Transform3D.IDENTITY

## Call every physics frame. `emitting` adds a sample; without it the ribbon just fades out.
func feed(base: Vector3, tip: Vector3, emitting: bool, delta: float) -> void:
	for s in _samples:
		s[2] += delta
	while not _samples.is_empty() and _samples[0][2] > LIFE:
		_samples.pop_front()
	if emitting:
		_samples.append([base, tip, 0.0])
	_rebuild()

func clear() -> void:
	_samples.clear()
	_im.clear_surfaces()

func segment_count() -> int:
	return maxi(_samples.size() - 1, 0)

func _rebuild() -> void:
	_im.clear_surfaces()
	if _samples.size() < 2:
		return
	global_transform = Transform3D.IDENTITY
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in _samples.size() - 1:
		var a: Array = _samples[i]
		var b: Array = _samples[i + 1]
		var da: Vector3 = a[1] - a[0]
		var db: Vector3 = b[1] - b[0]
		var steps := SUBDIV if i < _samples.size() - 2 else SUBDIV + 1
		for k in steps:
			var f := float(k) / SUBDIV
			var base: Vector3 = (a[0] as Vector3).lerp(b[0], f)
			var dir := da.normalized().slerp(db.normalized(), f) * lerpf(da.length(), db.length(), f)
			var age := lerpf(a[2], b[2], f)
			var al := clampf(1.0 - age / LIFE, 0.0, 1.0)
			_im.surface_set_color(Color(color.r, color.g, color.b, 0.0))
			_im.surface_add_vertex(base + dir * 0.25)
			_im.surface_set_color(Color(color.r, color.g, color.b, 0.85 * al * al))
			_im.surface_add_vertex(base + dir)
	_im.surface_end()
