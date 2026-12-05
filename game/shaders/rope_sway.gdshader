// art16a A1.4 (spec 16, boss_stage_notes.png 5): bell ropes hanging from the beams to the deck's edge, all in one mesh
// (BelfrySet._ropes). Each rope sways +-0.1 m at its foot over a 4 s period, out of step with the others; the top
// stays put. Per vertex: COLOR.r = how far down the rope (0 top, 1 foot), COLOR.g = the rope's phase (0..1).
shader_type spatial;
render_mode cull_disabled, shadows_disabled;

uniform vec3 albedo : source_color = vec3(0.42, 0.35, 0.27);
uniform float sway = 0.1;     // metres at the foot
uniform float period = 4.0;

void vertex() {
	float k = COLOR.r;
	float ph = COLOR.g * 6.2831;
	float w = TIME * 6.2831 / period;
	VERTEX.x += sin(w + ph) * sway * k * k;
	VERTEX.z += cos(w * 0.7 + ph * 1.3) * sway * 0.5 * k * k;
}

void fragment() {
	ALBEDO = albedo;
	ROUGHNESS = 0.9;
}
