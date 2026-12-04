// The Pale behind the west road (art05): a soft white curtain that thins out to nothing at its top and ends, so
// the village's sky does not stop at a hard edge.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, shadows_disabled;

void fragment() {
	ALBEDO = vec3(0.96, 0.95, 0.92);
	ALPHA = 0.6 * smoothstep(0.0, 0.8, UV.y) * smoothstep(0.0, 0.2, UV.x) * smoothstep(1.0, 0.8, UV.x);
}
