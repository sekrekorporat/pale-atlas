// art17a: the frame tone of shaders/top_frame.gdshader, OPAQUE. TopRoom swaps it in as the walls' material_override
// once the blend is complete (k = 1): one draw per wall instead of wall + overlay, depth written like any wall.
// Keep the tone/mottle maths identical to top_frame.gdshader (the blend ends on exactly this picture).
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;

uniform vec3 tone : source_color = vec3(0.16, 0.16, 0.17);
uniform float mottle = 0.1; // relative: +-10 % of the tone (+-0.015 luma at 0.15), large scale only

varying vec3 wpos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float m = vnoise(wpos.xz * 0.21 + vec2(wpos.y * 0.07, 3.1)) * 0.7 + vnoise(wpos.xz * 0.53 - vec2(1.7, wpos.y * 0.11)) * 0.3;
	ALBEDO = tone * (1.0 + (m - 0.5) * 2.0 * mottle);
}
