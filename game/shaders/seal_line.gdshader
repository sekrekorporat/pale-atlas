// art15 P4 (spec 15, boss_notes.png 1): the arena seal as a line of light on the deck, not a flat strip.
// A thin bright core (core_w m wide, x energy) inside a soft halo (halo_w m each side, alpha halo_a -> 0), both ends
// fading over `fade` m, a slow pulse 0.8 -> 1.0 every 1.6 s. `energy` is set by belfry.gd (2.5 steady, 4.0 flare).
// Drawn on a PlaneMesh len x (2 * halo_w); unshaded, no fog, no shadow, never writes depth.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_mix;

uniform vec3 col : source_color = vec3(0.949, 0.627, 0.290); // #f2a04a
uniform float energy = 2.5;
uniform float core_w = 0.06;
uniform float halo_w = 0.5;
uniform float halo_a = 0.35;
uniform float len = 3.0;
uniform float fade = 0.5;

varying vec2 lp;

void vertex() {
	lp = VERTEX.xz;
}

void fragment() {
	float d = abs(lp.y);
	float ends = clamp((len * 0.5 - abs(lp.x)) / fade, 0.0, 1.0);
	float core = 1.0 - smoothstep(core_w * 0.5, core_w * 0.5 + 0.012, d);
	float h = 1.0 - clamp(d / halo_w, 0.0, 1.0);
	float halo = halo_a * h * h;
	float pulse = 0.9 + 0.1 * sin(TIME * 6.2831853 / 1.6);
	ALBEDO = col * mix(1.0, energy * pulse, core);
	ALPHA = clamp(max(core, halo) * ends, 0.0, 1.0);
}
