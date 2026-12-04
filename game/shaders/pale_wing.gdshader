// Pale paper sheet (the Cantor's stole, hymn-book pages and sleeves; formerly the Choir Moth's wings): a sheet of paper with inked veins and drawn eyes that blink. UV.x = span (root → tip),
// UV.y = chord (leading → trailing edge). `bend` curls the tip so a flap looks soft.
shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://shaders/pale_noise.gdshaderinc"

uniform vec3 paper : source_color = vec3(0.97, 0.96, 0.92);
uniform vec3 ink : source_color = vec3(0.10, 0.09, 0.12);
uniform vec3 iris : source_color = vec3(0.74, 0.72, 0.8);
uniform vec3 tell_color : source_color = vec3(1.0, 0.42, 0.55);
uniform vec3 ember : source_color = vec3(1.0, 0.42, 0.1);
uniform float tell = 0.0;
uniform float flash = 0.0;
uniform float dissolve = 0.0;
uniform float seed = 0.0;
uniform vec2 wing_size = vec2(3.2, 1.2);
uniform float bend = 0.0;
uniform float veins = 9.0;
uniform vec3 eye_a = vec3(0.3, 0.5, 0.0);
uniform vec3 eye_b = vec3(0.55, 0.5, 0.0);
uniform vec3 eye_c = vec3(0.78, 0.5, 0.0);
uniform vec3 eye_open = vec3(1.0, 1.0, 1.0);
// > 1 squeezes the eyes across the sheet (UV.y): the Cantor's stole bands run vertically, so its eyes stand upright.
uniform float eye_aspect = 1.0;

varying vec3 opos;

void vertex() {
	opos = VERTEX;
	VERTEX.y += bend * UV.x * UV.x;
}

// x = ink (lid line, pupil, iris ring), y = iris area, z = whole eye area
vec3 eye(vec2 uv, vec3 e, float open) {
	if (e.z <= 0.0) {
		return vec3(0.0);
	}
	vec2 dd = (uv - e.xy) * wing_size;
	dd.y *= eye_aspect;
	float o = max(open, 0.07);
	float r = length(vec2(dd.x, dd.y / o)) / e.z;
	float rc = length(dd) / e.z;
	float lid = smoothstep(0.74, 0.82, r) * (1.0 - smoothstep(0.94, 1.02, r));
	float inside = 1.0 - smoothstep(0.74, 0.82, r);
	float pupil = (1.0 - smoothstep(0.3, 0.37, rc)) * inside;
	float ring = smoothstep(0.5, 0.55, rc) * (1.0 - smoothstep(0.6, 0.65, rc)) * inside;
	return vec3(max(lid, max(pupil, ring * 0.8)), inside * (1.0 - pupil), 1.0 - smoothstep(0.94, 1.02, r));
}

void fragment() {
	float bn = burn_noise(opos, seed);
	float d = dissolve * 1.25 - 0.12;
	if (dissolve > 0.0 && bn < d) {
		discard;
	}
	float u = UV.x;
	float v = UV.y;
	float rag = vnoise(vec3(u * 13.0, seed, 0.5)) * 0.09 * smoothstep(0.08, 0.45, u);
	if (v > 1.0 - rag) {
		discard;
	}
	float n = vnoise(opos * 5.0 + seed);
	float inkv = 1.0 - smoothstep(0.02, 0.05, v);
	inkv = max(inkv, smoothstep(0.94 - rag, 0.985 - rag, v));
	inkv = max(inkv, smoothstep(0.965, 0.99, u));
	float vc = v * veins + sin(u * 2.6 + v * 3.0) * 0.5 + (n - 0.5) * 0.3;
	float vl = abs(fract(vc) - 0.5) * 2.0;
	float vw = mix(0.15, 0.05, u);
	inkv = max(inkv, (1.0 - smoothstep(vw, vw + 0.1, vl)) * 0.7 * smoothstep(0.02, 0.1, u));
	float cl = abs(fract(u * 6.0 + v * 1.3 + (n - 0.5) * 0.6) - 0.5) * 2.0;
	inkv = max(inkv, (1.0 - smoothstep(0.03, 0.1, cl)) * 0.3);
	inkv = max(inkv, (1.0 - smoothstep(0.0, 0.16, u)) * 0.65 * step(0.5, vnoise(opos * 38.0)));
	vec3 ea = eye(UV, eye_a, eye_open.x);
	vec3 eb = eye(UV, eye_b, eye_open.y);
	vec3 ec = eye(UV, eye_c, eye_open.z);
	float e_area = max(ea.z, max(eb.z, ec.z));
	float e_ink = max(ea.x, max(eb.x, ec.x));
	float e_iris = max(ea.y, max(eb.y, ec.y));
	inkv = mix(inkv, e_ink, e_area);
	vec3 col = mix(paper, ink, clamp(inkv, 0.0, 1.0));
	col *= 0.92 + 0.08 * vnoise(opos * 2.0 + seed);
	float pulse = 0.6 + 0.4 * sin(TIME * 24.0);
	vec3 iris_col = mix(iris, tell_color * (1.3 + pulse), clamp(tell, 0.0, 1.0));
	col = mix(col, iris_col, e_iris * (1.0 - e_ink));
	col = mix(col, tell_color * 1.5, clamp(tell, 0.0, 1.0) * inkv * 0.5);
	col = mix(col, vec3(1.9, 1.85, 1.7), clamp(flash, 0.0, 1.0));
	if (dissolve > 0.0) {
		float e = 1.0 - smoothstep(d, d + 0.13, bn);
		col = mix(col, ember * 1.7, e);
	}
	ALBEDO = col;
}
