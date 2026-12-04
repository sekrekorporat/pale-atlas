// Ground telegraph of the Pale-born (art04): the lunge lane is scrawled on the ground in pink chalk, two side lines,
// rough filling and chevrons running the way the hit will go. Re-drawn 8 times a second like their outlines.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
#include "pale_noise.gdshaderinc"

uniform vec3 tell_color : source_color = vec3(1.0, 0.42, 0.55);
uniform float alpha = 0.0;
uniform float len = 3.1; // metres along UV.y, so the chalk grain keeps its size

void fragment() {
	vec2 uv = UV;
	float boil = floor(TIME * 8.0);
	float wob = (vnoise(vec3(uv.y * len * 2.2, boil * 1.3, 2.0)) - 0.5) * 0.05;
	float x = uv.x + wob;
	float edge = smoothstep(0.0, 0.1, x) * smoothstep(1.0, 0.9, x) * smoothstep(0.0, 0.04, uv.y) * smoothstep(1.0, 0.9, uv.y);
	float grain = vnoise(vec3(x * 26.0, uv.y * len * 3.0, boil * 1.7));
	float streak = vnoise(vec3(x * 60.0, uv.y * len * 0.8, boil * 0.9 + 4.0));
	float chalk = smoothstep(0.3, 0.75, grain * 0.5 + streak * 0.6);
	float border = smoothstep(0.06, 0.0, abs(x - 0.09)) + smoothstep(0.06, 0.0, abs(x - 0.91));
	float c = fract(uv.y * len * 0.8 + abs(x - 0.5) * 1.3 - TIME * 2.2); // tips point away from the hare
	float chev = smoothstep(0.0, 0.08, c) * smoothstep(0.34, 0.22, c) * smoothstep(0.1, 0.25, grain + 0.2);
	ALBEDO = tell_color * (0.9 + 0.25 * chev);
	ALPHA = alpha * edge * clamp(chalk * 0.4 + chev * 0.55 + border * 0.9, 0.0, 1.0);
}
