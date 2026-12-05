// art16a A1.1 (spec 16, boss_stage_notes.png 1): the white below the bell tower, seen from the deck. A flat sheet of
// pale mist far under the parapet: unshaded and fog-free (the haze would grey it), luma ~0.72-0.82 in the web frame,
// a slow drift of large soft swirls in it (own value noise, 0.02-0.05 m/s), feathered into the sky at its far rim
// through COLOR.a. Big wavelengths only: the sheet is seen at 1-4 degrees, where fine noise would shimmer.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 base_col : source_color = vec3(0.86, 0.87, 0.86);
uniform vec3 shade_col : source_color = vec3(0.74, 0.77, 0.79);
uniform float drift = 0.035;   // m/s
uniform float fade = 1.0;      // whole-sheet alpha (tweened in by BelfrySet.boss_light)

varying vec3 wpos;
varying float edge;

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
	edge = COLOR.a;
}

void fragment() {
	vec2 p = wpos.xz;
	vec2 d = vec2(TIME * drift, TIME * drift * 0.4);
	float n = vnoise(p / 46.0 + d / 46.0) * 0.6 + vnoise(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / 19.0 - d / 19.0) * 0.4;
	vec3 col = mix(shade_col, base_col, smoothstep(0.25, 0.8, n));
	ALBEDO = col;
	ALPHA = clamp(edge * fade, 0.0, 1.0);
}
