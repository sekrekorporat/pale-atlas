class_name TopVignette
extends CanvasLayer
## art15 P2.5 (spec 15, belfry_notes.png 3): while the camera is in a TOP zone the edges of the frame darken, so the
## lit room is the bright thing on screen and the field outside the walls drops back (real game: fixed top-down rooms
## sit on a lit floor with dark surroundings, automata GUIDE §1 @ 0:13:30). Radial: alpha 0 inside INNER of the
## half-diagonal, EDGE at the corners; fades in/out with the 0.6 s camera blend. Under the HUD (layer 0 < HUD 1).

const INNER := 0.55
const EDGE := 0.25 # art17a (spec 17 A2): a soft finish only; the dark frame + the pool of light (TopRoom) do the work
const FADE := 0.6

var strength := 0.0 # 0..1, eased toward the target
var rect: ColorRect
var forced := -1.0 # tests / look renders: >= 0 pins the strength

static var _shader: Shader

func _ready() -> void:
	layer = 0
	if _shader == null:
		_shader = Shader.new()
		_shader.code = """shader_type canvas_item;
uniform float strength = 0.0;
uniform float inner = 0.55;
uniform float edge = 0.45;
uniform vec2 aspect = vec2(1.7778, 1.0);
void fragment() {
	vec2 d = (UV - vec2(0.5)) * aspect;
	float r = length(d) / length(aspect * 0.5);
	float a = smoothstep(inner, 1.0, r) * edge * strength;
	COLOR = vec4(0.02, 0.025, 0.03, a);
}
"""
	rect = ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("inner", INNER)
	m.set_shader_parameter("edge", EDGE)
	rect.material = m
	add_child(rect)
	rect.visible = false

func _process(delta: float) -> void:
	var want := 0.0
	var p := get_tree().get_first_node_in_group("player") as Player
	if p != null and p.cam_mode == CameraZone.Mode.TOP:
		want = 1.0
	if forced >= 0.0:
		strength = forced
	else:
		strength = move_toward(strength, want, delta / FADE)
	rect.visible = strength > 0.001
	if rect.visible:
		var vs := get_viewport().get_visible_rect().size
		var m := rect.material as ShaderMaterial
		m.set_shader_parameter("strength", strength)
		m.set_shader_parameter("aspect", Vector2(vs.x / maxf(vs.y, 1.0), 1.0))
