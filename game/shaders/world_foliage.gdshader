// Leaf cards and grass tufts (art05): alpha-tested cards that sway in the wind. COLOR.rgb = tint per card or
// instance, COLOR.a = how much the vertex moves (0 at the root). Normals are given by the mesh (rounded over the
// whole crown, straight up for grass), so a tree shades as one soft volume instead of a pile of flat cards.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;

uniform sampler2D card : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float sway = 0.12;
uniform float gust = 1.0;
uniform float cutoff = 0.42;
uniform float far_solid = 0.0; // 1 = crowns: the cut-off drops with distance, so far crowns stay whole instead of dithering
uniform float pale_x = -100000.0;
uniform float pale_w = 14.0;
uniform float root_dark = 0.0; // grass: darker at the root (uv.y = 1)
uniform float solid = 0.0; // art10: 1 = real blade geometry, no card texture and no alpha test

varying vec3 vn;
varying float px;

void vertex() {
	float w = COLOR.a;
	float ph = VERTEX.x * 0.31 + VERTEX.z * 0.23;
	float g = 0.6 + 0.4 * sin(TIME * 0.35 * gust + ph * 0.21);
	VERTEX.x += (sin(TIME * 1.3 * gust + ph) + 0.3 * sin(TIME * 3.9 * gust + ph * 3.3)) * sway * w * g;
	VERTEX.z += cos(TIME * 1.05 * gust + ph * 1.4) * sway * 0.7 * w * g;
	vn = (VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	px = VERTEX.x;
}

void fragment() {
	vec4 c = texture(card, UV);
	if (solid > 0.5) {
		// lit like the cards it replaces: the card's mean opaque colour is sRGB 0.295/0.383/0.162, but a card is mostly seen
		// through its brighter mip/edge pixels, so this was matched by eye to round 9's olive cards (look.sh field).
		// spec 10 said vec3(0.86, 0.88, 0.80): straw-white blades, ~4x too bright; the card mean (0.08/0.13/0.03 linear): near-black.
		c = vec4(vec3(0.27, 0.30, 0.19) * (0.80 + 0.30 * (1.0 - UV.y)), 1.0);
	}
	float far = clamp((length(VERTEX) - 14.0) / 30.0, 0.0, 1.0) * far_solid;
	if (solid < 0.5 && c.a < cutoff * (1.0 - 0.72 * far)) {
		discard;
	}
	vec3 col = c.rgb * tint * COLOR.rgb * (1.0 - root_dark * UV.y * UV.y);
	float pale = 1.0 - smoothstep(pale_x - pale_w, pale_x, px);
	ALBEDO = mix(col, vec3(0.95, 0.94, 0.91), pale * 0.95);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
	NORMAL = normalize(vn);
}
