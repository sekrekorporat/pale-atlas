shader_type spatial;
// The cast's eyes, drawn instead of textured (parallel sprint pchr, docs/ART.md "Faces").
// tools/assets/build_character.py gives each eyeball front-projected UVs: (0.5, 0.5) is the point that looks
// straight ahead, +u = the model's +X, +v = down, and the eyeball's radius is EYE_R_UV (0.187) wide. The lid's skin
// colour (linear) arrives in the vertex colour, so one shader serves every face.
// `look` slides the iris over the ball (FaceLife sets it, in UV units, +x = model +X, +y = up); `blink` 0..1 brings
// the upper lid down: the ball is painted in the lid colour from the top, with a dark lash line on its edge.
uniform vec3 iris_color : source_color = vec3(0.33, 0.2, 0.1);
uniform vec2 look = vec2(0.0);
uniform float blink : hint_range(0.0, 1.0) = 0.0;
uniform float iris_r = 0.088;
// v of the upper and lower rim of the lid opening (the socket in the skin mesh hides everything outside it).
uniform float lid_top = 0.41;
uniform float lid_bottom = 0.6;
// How far the resting upper lid already hangs over the eye (0 = wide open). Tired or old eyes sit lower.
uniform float lid_rest : hint_range(0.0, 0.6) = 0.12;

varying vec3 lid;

// The lid sits back in the socket and gets less light than the cheek, so it is lifted a little to match the skin.
uniform float lid_gain = 1.3;

void vertex() {
	// The renderer hands vertex colours over already taken sRGB -> linear, so the linear colour the build wrote
	// came out far too dark (a maroon patch on every blink). Undo that conversion here.
	lid = min(pow(COLOR.rgb, vec3(1.0 / 2.2)) * lid_gain, vec3(1.0));
}

void fragment() {
	vec2 c = UV - vec2(0.5);
	vec2 p = c - vec2(look.x, -look.y);
	float d = length(p);
	// sclera: off-white, shaded toward the corners and under the upper lid so it does not glow out of the socket
	vec3 col = vec3(0.8, 0.78, 0.75) * (1.0 - 0.5 * smoothstep(0.05, 0.19, length(c))) * mix(0.72, 1.0, smoothstep(lid_top, lid_top + 0.09, UV.y));
	float iris = 1.0 - smoothstep(iris_r - 0.008, iris_r + 0.004, d);
	float rim = smoothstep(iris_r * 0.62, iris_r, d);
	// lighter toward the lower half (light falls in from above and pools at the bottom of the iris)
	vec3 ic = iris_color * mix(1.35, 0.4, rim) * (1.0 + 0.35 * clamp(p.y / iris_r, -1.0, 1.0));
	col = mix(col, ic, iris);
	col = mix(col, vec3(0.015), 1.0 - smoothstep(iris_r * 0.4, iris_r * 0.5, d));
	// catch light: sits up and to one side, follows the iris only a little
	float glint = 1.0 - smoothstep(0.012, 0.022, length(p * 0.45 + c * 0.55 - vec2(-0.028, -0.034)));
	float line = mix(lid_top + (lid_bottom - lid_top) * lid_rest, lid_bottom + 0.03, blink);
	float cover = 1.0 - smoothstep(line - 0.008, line + 0.008, UV.y);
	float lash = 1.0 - smoothstep(0.0, 0.028, abs(UV.y - line));
	col = mix(col, lid, cover);
	// the lash line is strong on an open eye and only a crease on a shut one
	col = mix(col, lid * 0.22, lash * mix(0.85, 0.45, blink));
	ALBEDO = col;
	ROUGHNESS = mix(0.22, 0.75, cover);
	SPECULAR = 0.5;
	EMISSION = vec3(glint * (1.0 - cover) * (1.0 - lash) * 0.55);
}
