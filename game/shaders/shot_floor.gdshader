// art17b B2 (spec 17): the soft light a glowing shot throws on the floor under it, seen from the top camera: a flat
// additive disc (radius 2.5x the shot's core, <= 0.25 at the centre, smooth falloff). No real light (the web renderer
// must show it as is), fog disabled, never writes depth.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec3 glow_col : source_color = vec3(0.62, 0.84, 1.0);
uniform float peak = 0.22;

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float f = 1.0 - smoothstep(0.0, 1.0, r);
	ALBEDO = glow_col * peak * f * f;
	ALPHA = 1.0;
}
