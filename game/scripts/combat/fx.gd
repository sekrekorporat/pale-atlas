## Small shared game-feel helpers: hit-stop, floating damage numbers, puffs.
class_name Fx
extends RefCounted

static var _stop_token := 0

## Freeze the game for `ms` unscaled milliseconds (hit-stop). A newer call takes over from an older one.
## Uses a token, not the wall clock, so it also behaves under --fixed-fps (headless tests).
static func hit_stop(tree: SceneTree, ms := 60, scale := 0.05) -> void:
	_stop_token += 1
	var mine := _stop_token
	Engine.time_scale = scale
	await tree.create_timer(ms / 1000.0, true, false, true).timeout
	if mine == _stop_token:
		Engine.time_scale = 1.0

static func number(parent: Node, pos: Vector3, amount: float, color := Color(1, 1, 1)) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var l := Label3D.new()
	l.text = str(int(round(amount)))
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 48
	l.outline_size = 10
	l.modulate = color
	l.outline_modulate = Color(0.1, 0.1, 0.12, 0.9)
	parent.add_child(l)
	l.global_position = pos + Vector3(randf_range(-0.3, 0.3), 0.0, randf_range(-0.3, 0.3))
	var t := l.create_tween()
	t.tween_property(l, "global_position", l.global_position + Vector3(0, 1.2, 0), 0.7)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.7).set_delay(0.25)
	t.tween_callback(l.queue_free)

## A quick expanding sphere flash (hit sparks / cuts / deaths) without particles.
static func puff(parent: Node, pos: Vector3, color: Color, size := 0.6, time := 0.25) -> void:
	if parent == null or not parent.is_inside_tree():
		return
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	s.radial_segments = 12
	s.rings = 6
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	s.material = mat
	m.mesh = s
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	m.global_position = pos
	m.scale = Vector3.ONE * size * 0.3
	var t := m.create_tween()
	t.tween_property(m, "scale", Vector3.ONE * size, time)
	t.parallel().tween_property(mat, "albedo_color:a", 0.0, time)
	t.tween_callback(m.queue_free)

static func unshaded(color: Color, emission := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if emission > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission
	mat.roughness = 0.9
	return mat
