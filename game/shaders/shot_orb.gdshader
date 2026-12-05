// art17b B2 (spec 17): a glowing shot = ONE camera-facing quad: an opaque core, a bright rim at the core's edge and an
// additive halo out to 3x the core radius (peak 0.6 at the rim, falling to 0 at the quad's edge). Premultiplied alpha:
// the core and the hairline cover what is behind (alpha 1), rim and halo only ADD light (alpha 0), so the halo glows on
// a dark floor and the dark core / dark hairline still read on the white horizon. No real light, no glow post effect,
// fog disabled (the Pale haze would wash it out). Real game: enemy shots are glowing orbs with a core, a rim and a soft
// halo (automata_full/GUIDE.md section 1 @ 0:13:30); the colours are OURS (chalk = cold white-blue, ink = verdigris).
shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;

uniform vec3 core_col : source_color = vec3(0.96, 0.97, 1.0);
uniform vec3 glow_col : source_color = vec3(0.62, 0.84, 1.0); // rim + halo
uniform vec3 hair_col : source_color = vec3(0.10, 0.13, 0.17); // thin dark ring just inside the core's edge
uniform float hairline = 1.0;  // 0 = none (ink core is dark already)
uniform float rim_peak = 0.9;  // extra light at the rim on top of the halo's 0.6
uniform float halo_peak = 0.6;
uniform float core_frac = 0.3333; // core radius / quad radius (halo radius = 3x core)
uniform float wobble = 0.0;    // ink: the core's edge boils a little
uniform float flash = 0.0;     // 0..1 brighten (unused by default; kept for a cut/pop flash)

void vertex() {
	// camera-facing billboard that keeps the node's position (and its scale on x)
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float rc = core_frac;
	if (wobble > 0.0) {
		float a = atan(p.y, p.x);
		rc *= 1.0 + wobble * (sin(a * 5.0 + TIME * 7.0) * 0.6 + sin(a * 3.0 - TIME * 5.0) * 0.4);
	}
	float aa = fwidth(r) * 1.2 + 0.004;
	float core = 1.0 - smoothstep(rc - aa, rc, r);
	float hair = hairline * (smoothstep(rc - 0.07 - aa, rc - 0.07, r) * (1.0 - smoothstep(rc - aa, rc, r)));
	float t = clamp((r - rc) / (1.0 - rc), 0.0, 1.0);
	float outside = smoothstep(rc - aa, rc, r);
	float halo = halo_peak * (1.0 - t) * (1.0 - t * 0.35) * (1.0 - smoothstep(0.88, 1.0, r)) * outside;
	float rim = rim_peak * exp(-pow((r - rc) / 0.055, 2.0));
	vec3 cover = mix(core_col, hair_col, clamp(hair, 0.0, 1.0)) * (1.0 + flash);
	float a_cov = clamp(core + hair, 0.0, 1.0);
	vec3 add = glow_col * (halo + rim);
	ALBEDO = cover * a_cov + add * (1.0 - a_cov);
	ALPHA = a_cov;
}
