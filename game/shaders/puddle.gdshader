// art11 (spec 11 P4a): rain puddles on the bell-chamber deck that read as water. Fresnel: seen at a grazing angle
// (far puddles from the fight camera) they go sky-bright (#b8c2c9, the lit horizon); seen from above (near ones)
// they go dark and glassy (#292e33, wet board). COLOR.a = 1 inside 70 % of the radius, 0 on the rim: soft edges.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform vec3 sky_col : source_color = vec3(0.72, 0.76, 0.79);  // #b8c2c9, the lit horizon
uniform vec3 deep_col : source_color = vec3(0.16, 0.18, 0.20); // #292e33, wet board
void fragment() {
	float f = pow(1.0 - clamp(dot(normalize(VIEW), NORMAL), 0.0, 1.0), 3.0);
	ALBEDO = mix(deep_col, sky_col, clamp(0.25 + 0.75 * f, 0.0, 1.0));
	// art11 call: spec smoothstep(0.0, 0.35) left the rim crisp in look.sh belfry (only ~10 % of the radius faded)
	ALPHA = smoothstep(0.0, 1.0, COLOR.a) * mix(0.55, 0.90, f);
}
