shader_type spatial;
// A worn cart track laid over any ground (art05, eval 03/04 SHOULD 3: replaces the flat white road wedge on the Downs).
// Soft, broken edges and two wheel ruts; grey-brown so it reads on the washed-out Pale ground and on the green one.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform vec3 tint : source_color = vec3(0.46, 0.42, 0.36);
uniform float strength = 0.62;
uniform sampler2D dirt : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float across = abs(UV.x - 0.5) * 2.0;
	float n = noise(wpos.xz * 0.9) * 0.6 + noise(wpos.xz * 3.1) * 0.4;
	float edge = 1.0 - smoothstep(0.42 + n * 0.3, 0.78 + n * 0.22, across);
	float ends = smoothstep(0.0, 0.08, UV.y) * smoothstep(1.0, 0.92, UV.y);
	float rut = smoothstep(0.13, 0.0, abs(across - 0.4));
	float g = dot(texture(dirt, wpos.xz * 0.33).rgb, vec3(0.333));
	ALBEDO = tint * (0.7 + g * 1.1) * (1.0 - rut * 0.22);
	ROUGHNESS = 1.0;
	SPECULAR = 0.08;
	ALPHA = clamp(edge * ends * strength * (0.75 + n * 0.5), 0.0, 1.0);
}
