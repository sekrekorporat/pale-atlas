// Standing flood water (parallel sprint, World B: the Drowned Belfry). No textures: two layers of slow value-noise
// ripples laid by world position give the normal (so the overcast sky slides over it), the colour goes from a
// murky shallow green-grey to a dark deep tone with the ripple height, pale scum drifts in patches, and the water
// is clearer straight down than at a glancing angle. Readable from the top-down camera: the floor shows through.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform vec3 shallow : source_color = vec3(0.34, 0.42, 0.4);
uniform vec3 deep : source_color = vec3(0.1, 0.15, 0.17);
uniform float clarity = 0.62;   // alpha looking straight down
uniform float ripple = 0.55;    // ripples per metre
uniform float speed = 0.22;
uniform float chop = 0.2;       // how hard the ripples bend the normal
uniform float scum = 0.5;
// art16a A2.2 (spec 16, belfry_water_notes.png 2): a slow net of glints on open water (0 = off, round 15's look):
// thin bright lines where two drifting noise fields cross their mid value, ~0.15 m/s.
uniform float glint = 0.0;
uniform float glint_lo = 0.9;      // ridge threshold: higher = thinner lines, fewer pixels
uniform float glint_speed = 0.15;
uniform vec3 glint_col : source_color = vec3(0.86, 0.9, 0.9);
// art17a (spec 17 A2): the top-down room's pool of light, world-anchored, same shape as world_surface's (0 = off).
uniform float pool_k = 0.0;
uniform vec4 pool_a = vec4(-8.0, -20.0, 8.0, 2.0);
uniform vec4 pool_b = vec4(8.0, -12.0, 14.0, -6.0);
uniform float pool_lo = 0.5;
uniform float pool_w = 4.5;
uniform float pool_wz = 4.5;     // the same at the end walls (north / south: the pool runs down the hall)
uniform float pool_hi = 1.0;     // albedo factor on the lit centre line
uniform float pool_spec = 1.0;   // specular x while pool_k is on (the sky's even sheen flattens the pool from above)

varying vec3 wpos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float wave(vec2 p) {
	float t = TIME * speed;
	// Three octaves, each turned against the last, so the noise lattice never lines up into squares from above.
	vec2 q = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p;
	vec2 r = mat2(vec2(0.28, 0.96), vec2(-0.96, 0.28)) * p;
	return vnoise(p * ripple * 0.9 + vec2(t, t * 0.6)) * 0.5 + vnoise(q * ripple * 2.3 - vec2(t * 0.8, -t * 0.5)) * 0.32
		+ vnoise(r * ripple * 5.1 + vec2(-t * 0.6, t * 0.9)) * 0.18;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float e = 0.22;
	float h0 = wave(p);
	float hx = wave(p + vec2(e, 0.0));
	float hz = wave(p + vec2(0.0, e));
	vec3 n = normalize(vec3((h0 - hx) / e * chop, 1.0, (h0 - hz) / e * chop));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - facing, 3.0);
	vec2 pd = mat2(vec2(0.6, 0.8), vec2(-0.8, 0.6)) * p;
	float drift = vnoise(pd * 0.33 + vec2(TIME * 0.03, 0.0)) * 0.65 + vnoise(p * 1.3 - vec2(0.0, TIME * 0.05)) * 0.35;
	float film = smoothstep(0.58, 0.86, drift) * scum;
	vec3 col = mix(deep, shallow, 0.3 + 0.4 * smoothstep(0.2, 0.85, h0));
	col = mix(col, vec3(0.56, 0.6, 0.55), film * 0.3);
	float a = clamp(clarity + fres * 0.3 + film * 0.2, 0.0, 0.96);
	if (glint > 0.0) {
		vec2 g1 = p * 1.15 + vec2(TIME * glint_speed, TIME * glint_speed * 0.35);
		vec2 g2 = mat2(vec2(0.6, -0.8), vec2(0.8, 0.6)) * p * 1.7 - vec2(TIME * glint_speed * 0.6, -TIME * glint_speed * 0.5);
		float r1 = 1.0 - abs(vnoise(g1) * 2.0 - 1.0);
		float r2 = 1.0 - abs(vnoise(g2) * 2.0 - 1.0);
		float net = smoothstep(glint_lo, 1.0, max(r1, r2)) * (1.0 - film) * glint;
		col = mix(col, glint_col, net);
		a = mix(a, 0.85, net);
	}
	if (pool_k > 0.0) {
		float ez = pool_w / max(pool_wz, 0.01);
		float da = min(min(p.x - pool_a.x, pool_a.z - p.x), min(p.y - pool_a.y, pool_a.w - p.y) * ez);
		float db = min(min(p.x - pool_b.x, pool_b.z - p.x), min(p.y - pool_b.y, pool_b.w - p.y) * ez);
		float f = max(mix(pool_lo, pool_hi, smoothstep(0.0, pool_w, da)), mix(pool_lo, min(pool_hi, 1.0), smoothstep(0.0, pool_w, db)));
		col *= mix(1.0, f, pool_k);
	}
	ALBEDO = col;
	ROUGHNESS = mix(0.06, 0.5, film);
	METALLIC = 0.0;
	SPECULAR = 0.7 * mix(1.0, pool_spec, pool_k);
	ALPHA = a;
}
