// Wildflowers (art05): one small upright card per flower, drawn in the shader: a thin stem and a round head in the
// instance colour. Sways with the grass.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords;

uniform float sway = 0.1;
uniform float pale_x = -100000.0;
uniform float pale_w = 14.0;
varying float px;

void vertex() {
	float w = 1.0 - UV.y;
	float ph = VERTEX.x * 0.31 + VERTEX.z * 0.23;
	VERTEX.x += sin(TIME * 1.3 + ph) * sway * w;
	VERTEX.z += cos(TIME * 1.05 + ph * 1.4) * sway * 0.7 * w;
	NORMAL = vec3(0.0, 1.0, 0.0);
	px = VERTEX.x;
}

void fragment() {
	vec2 q = UV - vec2(0.5, 0.26);
	float head = 1.0 - smoothstep(0.17, 0.22, length(q));
	float core = 1.0 - smoothstep(0.05, 0.08, length(q));
	float stem = (1.0 - smoothstep(0.02, 0.04, abs(UV.x - 0.5))) * step(0.3, UV.y);
	if (max(head, stem) < 0.5) {
		discard;
	}
	vec3 col = mix(vec3(0.22, 0.3, 0.12), COLOR.rgb, head);
	col = mix(col, vec3(0.85, 0.7, 0.25), core);
	float pale = 1.0 - smoothstep(pale_x - pale_w, pale_x, px);
	ALBEDO = mix(col, vec3(0.95, 0.94, 0.91), pale * 0.95);
	ROUGHNESS = 1.0;
	SPECULAR = 0.1;
}
