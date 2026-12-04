// Washing on the line (art05): a subdivided quad pinned along its top edge (UV.y = 0), the free hem swings in the wind.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint = vec3(1.0);
uniform float sway = 0.16;
uniform float weave = 0.0; // 1 = washing-line sheets: UV2 in metres for the weave, vertex colour = dye

varying vec2 wuv;

void vertex() {
	float w = UV.y * UV.y;
	wuv = mix(UV * 2.0, UV2 * 2.6, weave);
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float ph = wp.x * 0.9 + wp.z * 0.7;
	float push = (sin(TIME * 1.7 + ph) * 0.6 + sin(TIME * 2.9 + ph * 2.3 + UV.x * 5.0) * 0.4 + 0.5) * sway * w;
	VERTEX.z += push;
	NORMAL = normalize(NORMAL + vec3(cos(TIME * 2.9 + ph * 2.3 + UV.x * 5.0) * 0.5 * w, 0.0, 0.0));
}

void fragment() {
	vec4 a = texture(albedo_tex, wuv);
	// The linen set is pale and low in contrast: pull the weave out a little so it reads as cloth, not paper.
	// Washing (weave = 1): only the weave's light and dark is kept, the dye comes from the vertex colour.
	float l = dot(a.rgb, vec3(0.3, 0.59, 0.11));
	vec3 lin = mix(a.rgb, vec3(clamp(0.9 + (l - 0.65) * 4.5, 0.4, 1.08)), weave);
	ALBEDO = lin * tint * COLOR.rgb;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
