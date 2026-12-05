// World kit surface (art05). One PBR set (albedo with roughness in alpha + OpenGL normal map) laid onto any hard
// surface without UVs: the pattern follows the face itself (rows run level on walls, across the slope on roofs,
// north-up on floors), at a fixed size in metres, whatever the model's scale or turn. On top: darker toward the
// ground (cheap ambient occlusion and splash dirt), slow brightness drift so repeats do not show, moss on low and
// sheltered parts, and the Pale: west of `pale_x` everything drains to paper white.
shader_type spatial;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float tile = 0.5;
uniform vec3 tint : source_color = vec3(1.0);
uniform float rough_mul = 1.0;
uniform float normal_depth = 1.0;
uniform float grime = 0.3;
uniform float grime_height = 1.2;
uniform float macro = 0.2;
uniform float moss = 0.0;
uniform float turn = 0.0;
uniform float pale_x = -100000.0;
uniform float pale_w = 14.0;
// art17a (spec 17 A3): large flagstone tiles laid by world position on up-facing faces (tile_m 0 = off = the old look).
uniform float tile_m = 0.0;      // tile edge, metres
uniform float tile_flat = 0.0;   // 0..1: how far the texture's own small-stone pattern is evened out to its mean
uniform float tile_joint = 0.25; // albedo drop in a joint (x)
uniform float tile_jw = 0.035;   // joint width, metres
uniform float tile_var = 0.07;   // per-tile tone, +- (x)
// art17a (spec 17 A2): the room's pool of light painted into the floor, world-anchored (pool_k 0 = off).
uniform float pool_k = 0.0;
uniform vec4 pool_a = vec4(-8.0, -20.0, 8.0, 2.0);  // x0, z0, x1, z1: the nave
uniform vec4 pool_b = vec4(8.0, -12.0, 14.0, -6.0); // the vestry
uniform float pool_lo = 0.5;     // albedo factor at a wall
uniform float pool_w = 4.5;      // metres from the wall to full light
uniform float pool_wz = 4.5;     // the same at the end walls (north / south: the pool runs down the hall)
uniform float pool_hi = 1.0;     // albedo factor on the lit centre line (today: 1 = no gain)
// art18a (spec 18 A1): a ROUND pool instead of the rectangles: cx, cz, r_in, r_out (pool_hi inside r_in, pool_lo
// from r_out on). r_in < 0 = off (the nave's rectangles above). Used by the bell deck's own copy of "deck".
uniform vec4 pool_c = vec4(0.0, 0.0, -1.0, 0.0);
// art19a (spec 19 A1): the round pool stretched toward the light: pool_st.xy = unit direction on XZ (toward the fight
// sun, north-east), pool_st.z = factor on the distance along it (1 = round). A low light's pool is an ellipse that
// reaches toward the open side the light comes from; the side rims (west, south-east) keep the round fall and go dark,
// while the floor seen behind Teo (north and north-east of the seal) stays lit. Also: inside the fall the boards
// lose their sky sheen (SPECULAR x the same fall): the rim boards toward the bright horizon kept it (QA 18 A1).
uniform vec3 pool_st = vec3(0.0, -1.0, 1.0);
#ifdef CAM_FADE
// art12 (spec 12 P2): only the CamFade copy of this material is built with CAM_FADE (scripts/world/cam_fade.gd).
// A 4x4 Bayer screen-door: `cam_fade` of the pixels are dropped, so what stands behind shows through. It stays in the
// opaque pass (no sorting) and, unlike GeometryInstance3D.transparency, the Compatibility renderer really draws it.
uniform float cam_fade = 0.0;

float bayer2(vec2 a) {
	a = floor(a);
	return fract(a.x * 0.5 + a.y * a.y * 0.75);
}

// threshold (0.5 ... 15.5) / 16 for this screen pixel
float bayer4(vec2 p) {
	return bayer2(0.5 * p) * 0.25 + bayer2(p) + 0.03125;
}
#endif

varying vec3 wpos;
varying vec3 wnrm;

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
	wnrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
#ifdef CAM_FADE
	// Not in the directional shadow pass (orthographic): the faded stone keeps its shadow on the deck.
	if (cam_fade > 0.001 && PROJECTION_MATRIX[3][3] < 0.5 && bayer4(FRAGCOORD.xy) < cam_fade) {
		discard;
	}
#endif
	// The true face normal (from the surface itself), so smooth-shaded kit pieces still get a flat, unsmeared pattern.
	vec3 n = normalize(cross(dFdx(wpos), dFdy(wpos)));
	if (dot(n, wnrm) < 0.0) {
		n = -n;
	}
	vec3 down = vec3(0.0, -1.0, 0.0) + n * n.y;
	float len = length(down);
	vec3 side = vec3(1.0, 0.0, 0.0);
	if (len < 0.12) {
		down = vec3(0.0, 0.0, 1.0);
	} else {
		down /= len;
		side = normalize(cross(n, down));
	}
	vec2 uv = vec2(dot(wpos, side), dot(wpos, down)) * tile;
	vec3 tng = side;
	vec3 bin = -down;
	if (turn > 0.5) {
		uv = uv.yx;
		tng = down;
		bin = -side;
	}
	vec4 a = texture(albedo_tex, uv);
	float m = vnoise(wpos.xz * 0.31 + wpos.y * 0.17) * 0.65 + vnoise(wpos.xz * 1.3 + wpos.y * 0.9) * 0.35;
	vec3 col = a.rgb * tint * (1.0 + (m - 0.5) * 2.0 * macro);
	float low = 1.0 - smoothstep(0.0, grime_height, wpos.y);
	col *= 1.0 - grime * low * (0.6 + 0.4 * m);
	float mossy = moss * clamp(low * 0.7 + max(n.y, 0.0) * 0.5 + (m - 0.5) * 0.9, 0.0, 1.0);
	col = mix(col, vec3(0.16, 0.2, 0.09) * (0.6 + a.g), mossy * 0.8);
	float flat_n = 0.0;
	if (tile_m > 0.0 && n.y > 0.7) {
		// art17a A3: even the texture out to its own mean (the top mip), lay per-tile tone, wear and thin dark joints.
		vec3 avg = textureLod(albedo_tex, uv, 10.0).rgb * tint * (1.0 + (m - 0.5) * 2.0 * macro);
		col = mix(col, avg * (1.0 - grime * low * (0.6 + 0.4 * m)), tile_flat);
		vec2 tp = wpos.xz / tile_m;
		vec2 ti = floor(tp);
		vec2 tq = fract(tp);
		col *= 1.0 + (hash(ti * 1.37 + 0.5) - 0.5) * 2.0 * tile_var;
		col *= 1.0 + (vnoise(wpos.xz * 0.9 + ti * 3.1) - 0.5) * 0.08;
		float dj = min(min(tq.x, 1.0 - tq.x), min(tq.y, 1.0 - tq.y)) * tile_m;
		float fw = max(fwidth(wpos.x), fwidth(wpos.z));
		col *= 1.0 - tile_joint * (1.0 - smoothstep(tile_jw * 0.5 - fw, tile_jw * 0.5 + fw, dj));
		flat_n = tile_flat;
	}
	float pool_rim = 0.0; // art19a: how far into the round pool's fall this fragment is (0 = no round pool)
	if (pool_k > 0.0 && pool_c.z >= 0.0) {
		vec2 pd = wpos.xz - pool_c.xy;
		pd -= pool_st.xy * max(dot(pd, pool_st.xy), 0.0) * (1.0 - pool_st.z);
		float rk = smoothstep(pool_c.z, pool_c.w, length(pd));
		float fr = mix(pool_hi, pool_lo, rk);
		pool_rim = pool_k * rk;
		col *= mix(1.0, fr, pool_k);
	} else if (pool_k > 0.0) {
		float ez = pool_w / max(pool_wz, 0.01); // end-wall distances scaled so they reach full light at pool_wz
		float da = min(min(wpos.x - pool_a.x, pool_a.z - wpos.x), min(wpos.z - pool_a.y, pool_a.w - wpos.z) * ez);
		float db = min(min(wpos.x - pool_b.x, pool_b.z - wpos.x), min(wpos.z - pool_b.y, pool_b.w - wpos.z) * ez);
		// the nave gets the gain on its centre line; the vestry (pool_b) only the fall to its walls (no gain: look 11:46)
		float f = max(mix(pool_lo, pool_hi, smoothstep(0.0, pool_w, da)), mix(pool_lo, min(pool_hi, 1.0), smoothstep(0.0, pool_w, db)));
		col *= mix(1.0, f, pool_k);
	}
	float pale = 1.0 - smoothstep(pale_x - pale_w, pale_x, wpos.x + (m - 0.5) * 3.0);
	col = mix(col, vec3(0.94, 0.93, 0.9), pale * 0.92);
	ALBEDO = col;
	ROUGHNESS = clamp(mix(a.a * rough_mul, 1.0, max(mossy, pale)), 0.05, 1.0);
	METALLIC = 0.0;
	SPECULAR = 0.5 * mix(1.0, pool_lo, pool_rim); // art19a A1: 0.5 (Godot's default) everywhere but the deck's fall
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	NORMAL_MAP_DEPTH = normal_depth * (1.0 - pale) * (1.0 - flat_n * 0.8);
	TANGENT = normalize((VIEW_MATRIX * vec4(tng, 0.0)).xyz);
	BINORMAL = normalize((VIEW_MATRIX * vec4(bin, 0.0)).xyz);
}
