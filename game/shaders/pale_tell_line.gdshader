// art19b B1 (spec 19 PARALLEL B1): the Cantor's attack lines. A thin flat strip drawn along the path a shot will
// take (the fan's lanes) or a ring on the floor (the bell): unshaded, no fog (it must read across the hazy chamber),
// no depth write. UV.x runs across the strip: `edge_w` of each side is drawn in `edge` (a cream rim on dark lines).
shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;

uniform vec3 core : source_color = vec3(0.97, 0.95, 0.88);
uniform vec3 edge : source_color = vec3(0.97, 0.95, 0.88);
uniform float edge_w = 0.0;
uniform float alpha = 0.35;

void fragment() {
	float e = step(0.5 - edge_w, abs(UV.x - 0.5));
	ALBEDO = mix(core, edge, e);
	ALPHA = alpha;
}
