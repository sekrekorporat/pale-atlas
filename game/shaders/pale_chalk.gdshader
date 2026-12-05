// The Pale-born are drawings: paper-white bodies, shade drawn as hatching, an ink line at the silhouette that
// "boils" (re-drawn ~8 times a second). tell = pink telegraph glow, flash = hit, dissolve = burns away like paper.
shader_type spatial;
render_mode unshaded, cull_back;
#include "res://shaders/pale_noise.gdshaderinc"

uniform vec3 paper : source_color = vec3(0.97, 0.96, 0.92);
uniform vec3 ink : source_color = vec3(0.10, 0.09, 0.12);
uniform vec3 tell_color : source_color = vec3(1.0, 0.42, 0.55);
uniform vec3 ember : source_color = vec3(1.0, 0.42, 0.1);
uniform float tell = 0.0;
uniform float lift = 1.0; // art23 P1.3: a waiting Pale's paper (not its ink) brighter than white, for the far read
uniform float flash = 0.0;
uniform float dissolve = 0.0;
uniform float hatch = 1.0;
uniform float hatch_scale = 105.0;
uniform float rim = 1.0;
uniform float wobble = 0.0;
uniform float dry = 0.0;
uniform float bands = 0.0;
uniform float hem_shade = 0.0; // art10: the Cantor's robe darkens toward the hem (model-space y from hem_top down to hem_bottom)
uniform float hem_top = -0.4;
uniform float hem_bottom = -1.6;
uniform vec2 band_range = vec2(0.0, 1.0);
uniform float seed = 0.0;
uniform vec3 light_dir = vec3(-0.45, 0.8, 0.35);

varying vec3 opos;
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	opos = VERTEX;
	if (wobble > 0.0) {
		float w = vnoise(VERTEX * 4.5 + vec3(0.0, TIME * 1.1, seed)) - 0.5;
		VERTEX += NORMAL * w * wobble * 2.0;
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

float stroke_line(float coord, float width) {
	float x = abs(fract(coord) - 0.5) * 2.0;
	return (1.0 - smoothstep(width - 0.1, width + 0.1, x)) * smoothstep(0.0, 0.12, width);
}

void fragment() {
	float boil = floor(TIME * 8.0);
	float bn = burn_noise(opos, seed);
	float d = dissolve * 1.25 - 0.12;
	if (dissolve > 0.0 && bn < d) {
		discard;
	}
	float n = vnoise(opos * 6.0 + seed);
	if (dry > 0.0) {
		// dry brush: the stroke breaks into streaks along its length and runs out toward the tail
		float st = vnoise(vec3(UV.x * 34.0, UV.y * 3.0, seed));
		if (st < dry * (0.18 + 0.62 * UV.y)) {
			discard;
		}
	}
	vec3 wn = normalize(wnrm);
	float s = dot(wn, normalize(light_dir));
	float inkv = COLOR.r;
	float lines = 0.0;
	if (hatch > 0.0) {
		// pencil hatching: thin parallel strokes in the shade, a second crossed layer in the deep shade,
		// broken into patches so it looks drawn by hand rather than printed
		float c1 = (opos.x * 0.8 + opos.y + opos.z * 0.45) * hatch_scale + n * 1.1;
		float c2 = (opos.x * -0.9 + opos.y * 0.7 + opos.z * 0.6) * hatch_scale * 0.85 + n * 1.1;
		float dark1 = smoothstep(0.2, -0.5, s);
		float dark2 = smoothstep(-0.35, -0.9, s);
		float patch = smoothstep(0.28, 0.5, vnoise(opos * 9.0 + seed + 3.0));
		lines = max(stroke_line(c1, dark1 * 0.5) * patch, stroke_line(c2, dark2 * 0.45)) * hatch * 0.8;
	}
	vec3 vdir = normalize(CAMERA_POSITION_WORLD - wpos);
	float ndv = clamp(dot(wn, vdir), 0.0, 1.0);
	float rn = vnoise(opos * 21.0 + boil * 3.7);
	float rimv = (1.0 - smoothstep(0.16, 0.3, ndv + (rn - 0.5) * 0.14)) * rim;
	lines = max(lines, rimv);
	if (bands > 0.0 && UV.y > band_range.x && UV.y < band_range.y) {
		float bc = (UV.y - band_range.x) / (band_range.y - band_range.x) * bands + (n - 0.5) * 0.25;
		lines = max(lines, stroke_line(bc, 0.16) * 0.9);
	}
	inkv = clamp(max(inkv, lines), 0.0, 1.0);
	vec3 col = mix(paper, ink, inkv);
	// soft drawn shade so the form still reads between the lines
	col *= mix(0.86, 1.0, smoothstep(-0.6, 0.5, s));
	if (hem_shade > 0.0) {
		col *= 1.0 - hem_shade * (1.0 - smoothstep(hem_bottom, hem_top, opos.y));
	}
	col = mix(col, col * lift, 1.0 - inkv);
	float pulse = 0.6 + 0.4 * sin(TIME * 24.0);
	col = mix(col, tell_color * mix(1.1 + pulse, 0.75 + 0.4 * pulse, inkv), clamp(tell, 0.0, 1.0) * (0.34 + 0.66 * inkv));
	col = mix(col, vec3(1.9, 1.85, 1.7), clamp(flash, 0.0, 1.0));
	if (dissolve > 0.0) {
		float e = 1.0 - smoothstep(d, d + 0.13, bn);
		col = mix(col, ember * 1.7, e);
		float char_edge = 1.0 - smoothstep(d + 0.13, d + 0.22, bn);
		col = mix(col, ink, char_edge * (1.0 - e) * 0.7);
	}
	ALBEDO = col;
}
