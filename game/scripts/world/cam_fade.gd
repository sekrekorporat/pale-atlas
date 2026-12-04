class_name CamFade
extends RefCounted
## art12 (spec 12 P2): the ONLY place that fades scenery standing between the camera and what it frames.
## Why: `GeometryInstance3D.transparency` is not drawn by the Compatibility renderer (QA11-01: pier at 0, 0.8 and 1.0
## rendered pixel-identical), so rounds 10-11 faded nothing on screen. Here the fade lives in the material:
## - ShaderMaterial (world_surface: every belfry box, pier and tower stone): a per-node copy built on the shader's
##   CAM_FADE variant (`#ifdef CAM_FADE` in the shader = a 4x4 Bayer screen-door `discard`, opaque pass, no sorting);
##   uniform `cam_fade` = strength. The normal shader is untouched, so nothing else pays for the discard.
## - StandardMaterial3D: a per-node copy with alpha blending, albedo alpha = 1 - f, depth draw always.
## f < 0.02 puts the node's original material back. Colliders are never touched.

const MIN_F := 0.02
static var _variants := {} # Shader -> Shader (CAM_FADE variant), shared by every copy of that shader

## Remembers the node's material and makes its own fade copy. Safe to call twice. Returns false if the node has no
## material we can fade (then set_fade does nothing).
static func register(n: GeometryInstance3D) -> bool:
	if n == null:
		return false
	if n.has_meta("cam_fade"):
		return (n.get_meta("cam_fade") as Dictionary)["copy"] != null
	var orig := _slot(n)
	var d := {"orig": orig, "copy": _fade_copy(orig), "f": 0.0}
	n.set_meta("cam_fade", d)
	if not n.is_in_group("cam_fade"):
		n.add_to_group("cam_fade")
	return d["copy"] != null

## Fade strength 0..1 (0.8 = 80 % of the pixels let what is behind show through).
static func set_fade(n: GeometryInstance3D, f: float) -> void:
	if n == null:
		return
	if not n.has_meta("cam_fade") and not register(n):
		return
	var d: Dictionary = n.get_meta("cam_fade")
	if d["copy"] == null:
		return
	f = clampf(f, 0.0, 1.0)
	d["f"] = f
	if f < MIN_F:
		if _slot(n) != d["orig"]:
			_set_slot(n, d["orig"])
		return
	var c: Material = d["copy"]
	if c is ShaderMaterial:
		(c as ShaderMaterial).set_shader_parameter("cam_fade", f)
	elif c is BaseMaterial3D:
		var b := c as BaseMaterial3D
		b.albedo_color.a = 1.0 - f
	if _slot(n) != c:
		_set_slot(n, c)

static func current(n: GeometryInstance3D) -> float:
	if n == null or not n.has_meta("cam_fade"):
		return 0.0
	return float((n.get_meta("cam_fade") as Dictionary)["f"])

## True while the node draws its own original material (not the fade copy).
static func on_original(n: GeometryInstance3D) -> bool:
	if n == null or not n.has_meta("cam_fade"):
		return true
	return _slot(n) == (n.get_meta("cam_fade") as Dictionary)["orig"]

## Eases the node toward `goal` at `rate` strength per second (0.8 / 0.15 s = the spec's 0.15 s blend).
static func ease_to(n: GeometryInstance3D, goal: float, delta: float, rate := 0.8 / 0.15) -> void:
	set_fade(n, move_toward(current(n), goal, rate * delta))

# ---------- internals ----------
static func _slot(n: GeometryInstance3D) -> Material:
	if n is CSGPrimitive3D:
		return (n as CSGPrimitive3D).material
	if n.material_override != null:
		return n.material_override
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null and (n as MeshInstance3D).mesh.get_surface_count() > 0:
		var mi := n as MeshInstance3D
		var m := mi.get_surface_override_material(0)
		return m if m != null else mi.mesh.surface_get_material(0)
	return null

static func _set_slot(n: GeometryInstance3D, m: Material) -> void:
	if n is CSGPrimitive3D:
		(n as CSGPrimitive3D).material = m
	else:
		n.material_override = m

static func _fade_copy(orig: Material) -> Material:
	if orig is ShaderMaterial:
		var sm := orig as ShaderMaterial
		var v := variant(sm.shader)
		if v == null:
			return null
		var c := ShaderMaterial.new()
		c.shader = v
		for u in sm.shader.get_shader_uniform_list():
			var val = sm.get_shader_parameter(u.name)
			if val != null:
				c.set_shader_parameter(u.name, val)
		c.render_priority = sm.render_priority
		c.set_shader_parameter("cam_fade", 0.0)
		return c
	if orig is BaseMaterial3D:
		var b := (orig as BaseMaterial3D).duplicate() as BaseMaterial3D
		b.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		b.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
		return b
	return null

## The CAM_FADE build of a shader that has an `#ifdef CAM_FADE` block (null if it has none).
static func variant(s: Shader) -> Shader:
	if s == null:
		return null
	if _variants.has(s):
		return _variants[s]
	var v: Shader = null
	var code := s.code
	if code.contains("#ifdef CAM_FADE") and code.contains("shader_type spatial;"):
		v = Shader.new()
		v.code = code.replace("shader_type spatial;", "shader_type spatial;\n#define CAM_FADE")
	_variants[s] = v
	return v
