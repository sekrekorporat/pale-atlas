// art17a (spec 17 PARALLEL A1): the dark, quiet frame of a top-down room. Drawn as a material_overlay on every wall
// of the Belfry (and as the OutsideMask / south apron) while the camera is in TOP mode: one flat tone with a faint,
// large mottle, no light, no fog, so wall faces, piers and the ground beyond read as ONE mass round the lit floor
// (real game: black / dark grey round a lit floor, replicant_full GUIDE §7 @ 0:46:30, automata_full GUIDE §1 @ 0:13:30).
// `k` = the room's blend (0 = not drawn, today's look; 1 = full frame). Unshaded + fog_disabled: the web build draws
// it as is (no lights, no WorldEnvironment glow involved).
shader_type spatial;
render_mode unshaded, fog_disabled, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec3 tone : source_color = vec3(0.16, 0.16, 0.17);
uniform float k = 0.0;
uniform float mottle = 0.1; // relative: +-10 % of the tone (+-0.015 luma at 0.15), large scale only

varying vec3 wpos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float m = vnoise(wpos.xz * 0.21 + vec2(wpos.y * 0.07, 3.1)) * 0.7 + vnoise(wpos.xz * 0.53 - vec2(1.7, wpos.y * 0.11)) * 0.3;
	ALBEDO = tone * (1.0 + (m - 0.5) * 2.0 * mottle);
	ALPHA = clamp(k, 0.0, 1.0);
}
