## Dodge afterimages for a Humanoid (docs/ART.md): a small pool of ghost copies of the model. Each spawn copies the
## live skeleton's pose into the next ghost, leaves it where the character was and fades it out. One translucent
## rim-lit material per ghost; alpha-blended (not additive) so it also reads against the paper-white Pale.
class_name Afterimage
extends Node3D

const SHADER := "
shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.55, 0.2, 1.0);
uniform float alpha = 0.5;
uniform float energy = 1.0;
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
	ALBEDO = tint.rgb * energy * (0.75 + 0.6 * rim);
	ALPHA = alpha * (0.5 + 0.5 * rim);
}"
const NORMAL_TINT := Color(0.95, 0.44, 0.13)
const PERFECT_TINT := Color(1.0, 0.8, 0.45)

static var _shader: Shader

var _ghosts: Array[Node3D] = []
var _skeletons: Array[Skeleton3D] = []
var _mats: Array[ShaderMaterial] = []
var _tweens: Array[Tween] = []
var _next := 0
## Ghosts spawned since the start (tests read this).
var spawned := 0

static func create(model_path: String, pool := 6) -> Afterimage:
	var a := Afterimage.new()
	a.name = "Afterimages"
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER
	var ps: PackedScene = load(model_path)
	for i in pool:
		var g: Node3D = ps.instantiate()
		g.name = "Ghost%d" % i
		g.top_level = true
		g.visible = false
		var mat := ShaderMaterial.new()
		mat.shader = _shader
		for mi in g.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = mat
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		a.add_child(g)
		a._ghosts.append(g)
		a._skeletons.append(Humanoid._find_skeleton(g))
		a._mats.append(mat)
		a._tweens.append(null)
	return a

## Leave a ghost of `src` in its current pose. `strength` 0..1: 0 = a normal dodge, 1 = a perfect evade.
func spawn(src: Humanoid, strength := 0.0, life := 0.26) -> void:
	var i := _next
	_next = (_next + 1) % _ghosts.size()
	spawned += 1
	var g := _ghosts[i]
	var sk := _skeletons[i]
	for b in src.skeleton.get_bone_count():
		sk.set_bone_pose(b, src.skeleton.get_bone_pose(b))
	g.global_transform = src.model.global_transform
	g.visible = true
	var mat := _mats[i]
	mat.set_shader_parameter("tint", NORMAL_TINT.lerp(PERFECT_TINT, strength))
	mat.set_shader_parameter("energy", lerpf(1.0, 1.9, strength)) # > the glow threshold: a perfect evade blooms
	mat.set_shader_parameter("alpha", lerpf(0.72, 0.92, strength))
	if _tweens[i]:
		_tweens[i].kill()
	var t := create_tween()
	t.tween_property(mat, "shader_parameter/alpha", 0.0, life).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(func(): g.visible = false)
	_tweens[i] = t

## How many ghosts are on screen right now.
func visible_count() -> int:
	var n := 0
	for g in _ghosts:
		if g.visible:
			n += 1
	return n
