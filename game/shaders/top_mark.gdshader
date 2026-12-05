// art17a (spec 17 PARALLEL A1/A3): soft marks laid on the floor of the top-down room, over the flood: the pale door
// thresholds (add light) and the dark inlay rings round the braziers / the square under the satchel (take light).
// One quad per mark, unshaded, no fog; `k` = the room's TOP blend, so every other view is unchanged.
// shape 0 = rectangle (half size `half`, soft edge `soft`), 1 = ring (outer radius half.x, width `ring_w`).
shader_type spatial;
render_mode unshaded, fog_disabled, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 col : source_color = vec3(1.0);
uniform float strength = 0.15; // alpha of the mark at its core
uniform float k = 0.0;
uniform int shape = 0;
uniform vec2 half_size = vec2(2.0, 0.4);
uniform float soft = 0.3;
uniform float ring_w = 0.12;

varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	float a;
	if (shape == 1) {
		float r = length(lpos.xz);
		float d = abs(r - (half_size.x - ring_w * 0.5)) - ring_w * 0.5;
		a = 1.0 - smoothstep(-0.015, 0.03, d);
	} else {
		vec2 q = abs(lpos.xz) - half_size;
		float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0);
		a = 1.0 - smoothstep(-soft * 0.5, soft * 0.5, d);
	}
	ALBEDO = col;
	ALPHA = clamp(a * strength * k, 0.0, 1.0);
}
