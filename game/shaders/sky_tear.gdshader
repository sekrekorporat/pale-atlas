// art16a A1.2 (spec 16, boss_stage_notes.png 3): one tear of light high in the overcast on the Cantor's side
// (BelfrySet.boss_sky_dir(): yaw BOSS_SKY_YAW, pitch BOSS_SKY_PITCH). A far quad facing the deck: a ragged, soft slit
// of bright cloud with a broad faint halo round it, unshaded and fog-free, drawn after the horizon glow.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 core_col : source_color = vec3(1.0, 0.98, 0.93);
uniform vec3 halo_col : source_color = vec3(0.86, 0.88, 0.88);
uniform float fade = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;            // -1..1, x along the tear
	float t = TIME * 0.01;
	// ragged edges: the slit's half-height wobbles along its length
	float w = 0.22 + 0.12 * vnoise(vec2(q.x * 3.0 + t, 1.7)) - 0.1 * abs(q.x);
	float slit = 1.0 - smoothstep(w * 0.35, w, abs(q.y + 0.08 * sin(q.x * 2.1)));
	slit *= 1.0 - smoothstep(0.55, 1.0, abs(q.x));
	float halo = 1.0 - smoothstep(0.0, 1.0, length(q * vec2(0.85, 1.6)));
	float cloud = vnoise(q * vec2(5.0, 9.0) + vec2(t * 3.0, 0.0)) * 0.35 + 0.65;
	float a = max(slit * cloud, halo * 0.55);
	ALBEDO = mix(halo_col, core_col, clamp(slit * 1.2, 0.0, 1.0));
	ALPHA = clamp(a * fade, 0.0, 1.0);
}
