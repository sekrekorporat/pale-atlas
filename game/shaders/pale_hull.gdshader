// Ink outline (inverted hull) for the Pale-born; the width boils like a hand-drawn line.
shader_type spatial;
// fog_disabled: the line is ink on the picture, the Pale haze must not wash it out (the chalk body does take fog).
render_mode unshaded, cull_front, fog_disabled;
#include "res://shaders/pale_noise.gdshaderinc"

uniform vec3 ink : source_color = vec3(0.10, 0.09, 0.12);
uniform vec3 tell_color : source_color = vec3(1.0, 0.42, 0.55);
uniform float tell = 0.0;
uniform float flash = 0.0;
uniform float dissolve = 0.0;
uniform float width = 0.013;
uniform float min_px = 0.0022; // line never thinner than about 1.2 px at 720p: width grows with distance
uniform float wobble = 0.0;
uniform float seed = 0.0;

varying vec3 opos;

void vertex() {
	opos = VERTEX;
	if (wobble > 0.0) {
		float w = vnoise(VERTEX * 4.5 + vec3(0.0, TIME * 1.1, seed)) - 0.5;
		VERTEX += NORMAL * w * wobble * 2.0;
	}
	float boil = floor(TIME * 8.0);
	float dist = -(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z;
	float w_line = max(width, min(dist * min_px, 0.07));
	VERTEX += NORMAL * w_line * (0.55 + 0.9 * vnoise(opos * 9.0 + boil * 5.3));
}

void fragment() {
	float bn = burn_noise(opos, seed);
	if (dissolve > 0.0 && bn < dissolve * 1.25 - 0.12) {
		discard;
	}
	// The line itself turns a deep pink (kept below white so it still reads as a line on the pale ground).
	vec3 col = mix(ink, tell_color * vec3(0.95, 0.45, 0.7), clamp(tell, 0.0, 1.0));
	ALBEDO = mix(col, vec3(1.6), clamp(flash, 0.0, 1.0) * 0.5);
}
