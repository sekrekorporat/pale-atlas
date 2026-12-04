// Dark glyph shot (art04): a wobbling blot of ink. Ignores fog on purpose: "dark = dodge" must stay dark in the
// Pale haze. The boiling pink line around it is pale_hull as next_pass.
shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
#include "res://shaders/pale_noise.gdshaderinc"

uniform vec3 ink : source_color = vec3(0.2, 0.05, 0.25);
uniform vec3 core : source_color = vec3(0.05, 0.02, 0.08);
uniform float wobble = 0.07;
uniform float seed = 0.0;

void vertex() {
	float w = vnoise(VERTEX * 4.5 + vec3(0.0, TIME * 1.1, seed)) - 0.5;
	VERTEX += NORMAL * w * wobble * 2.0;
}

void fragment() {
	float f = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	ALBEDO = mix(ink, core, f * f);
}
