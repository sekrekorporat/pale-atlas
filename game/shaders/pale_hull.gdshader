// Ink outline (inverted hull) for the Pale-born; the width boils like a hand-drawn line.
shader_type spatial;
render_mode unshaded, cull_front;
#include "res://shaders/pale_noise.gdshaderinc"

uniform vec3 ink : source_color = vec3(0.10, 0.09, 0.12);
uniform vec3 tell_color : source_color = vec3(1.0, 0.42, 0.55);
uniform float tell = 0.0;
uniform float flash = 0.0;
uniform float dissolve = 0.0;
uniform float width = 0.013;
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
	VERTEX += NORMAL * width * (0.55 + 0.9 * vnoise(opos * 9.0 + boil * 5.3));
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
