// Thistlecombe ground (art05): grass, trodden dirt and cobbles blended by a painted mask (R = cobbles, G = dirt,
// B = shade under walls and eaves), each a Poly Haven CC0 set. The blend edge follows the heights in the textures
// (stones stand proud of the dirt, grass creeps into the joints). West of `pale_x` the ground drains to paper white.
shader_type spatial;

uniform sampler2D mask_tex : filter_linear, repeat_disable;
uniform vec4 mask_rect = vec4(-64.0, -64.0, 128.0, 128.0); // x, z, width, depth in metres
uniform sampler2D grass_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D cobble_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D cobble_n : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 grass_tint : source_color = vec3(1.0);
uniform vec3 grass_tint2 : source_color = vec3(1.0); // second grass colour, in drifts a few metres across
uniform float mottle = 0.0; // 0 = one grass colour (the hub); > 0 = drifts of grass_tint2 and darker damp hollows
// art21 P2.1 (the Downs: the ground between tufts read as smooth soil): fine dark streaks of blades in the grass, 2-4 cm
// across and ~0.3 m long along one wind direction, world space. 0 = off (the hub's default: the hub looks as before).
// Anti-aliased by its own screen-space size: where a streak gets smaller than a pixel it fades to its mean darkening, and
// a coarser streak (12 cm x 1 m) carries the middle distance the same way. No texture, no draw call.
uniform float blade_detail = 0.0;
uniform vec3 dirt_tint : source_color = vec3(1.0);
uniform vec3 cobble_tint : source_color = vec3(1.0);
uniform float cobble_scale = 0.46; // repeats per metre
uniform float pale_x = -100000.0;
uniform float pale_w = 14.0;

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

float streaks(vec2 p) {
	vec2 wd = normalize(vec2(0.82, 0.57)); // the wind's direction over the Downs
	vec2 q = vec2(dot(p, vec2(-wd.y, wd.x)), dot(p, wd));
	vec2 f1 = q * vec2(1.0 / 0.03, 1.0 / 0.3);
	vec2 f2 = q * vec2(1.0 / 0.12, 1.0 / 1.0) + 17.0;
	float a1 = 1.0 - smoothstep(0.35, 1.2, length(fwidth(f1)));
	float a2 = 1.0 - smoothstep(0.35, 1.2, length(fwidth(f2)));
	float s1 = mix(0.5, smoothstep(0.25, 0.85, vnoise(f1)), a1);
	float s2 = mix(0.5, smoothstep(0.25, 0.85, vnoise(f2)), a2);
	return s1 * 0.6 + s2 * 0.4;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	vec4 mk = texture(mask_tex, (p - mask_rect.xy) / mask_rect.zw);
	float n1 = vnoise(p * 0.9);
	float n2 = vnoise(p * 0.13 + 7.0);
	// Two sizes of the grass set mixed, so the repeat never lines up over the big open ground.
	vec4 g = mix(texture(grass_tex, p * 0.31), texture(grass_tex, p * 0.083 + 0.37), 0.45);
	vec4 d = texture(dirt_tex, p * 0.36);
	vec4 c = texture(cobble_tex, p * cobble_scale);
	vec3 gn = texture(grass_n, p * 0.31).rgb;
	vec3 dn = texture(dirt_n, p * 0.36).rgb;
	vec3 cn = texture(cobble_n, p * cobble_scale).rgb;
	float drift = smoothstep(0.38, 0.7, vnoise(p * 0.23 + 3.1) * 0.7 + n1 * 0.3);
	float hollow = smoothstep(0.55, 0.85, vnoise(p * 0.085 - 11.0));
	g.rgb *= mix(grass_tint, grass_tint2, drift * mottle) * (0.78 + 0.44 * n2) * (1.0 - hollow * mottle * 0.22);
	if (blade_detail > 0.0) {
		g.rgb *= 1.0 - blade_detail * streaks(p);
	}
	d.rgb *= dirt_tint * (0.85 + 0.3 * n2);
	c.rgb *= cobble_tint * (0.88 + 0.24 * n2);
	float wd = smoothstep(0.35, 0.65, mk.g + (n1 - 0.5) * 0.5);
	// Stones win where they are bright (their tops); the joints take dirt and a little grass at the edge.
	float ch = dot(c.rgb, vec3(0.333));
	float wc = smoothstep(0.3, 0.7, mk.r + (n1 - 0.5) * 0.35 + (ch - 0.35) * 0.5);
	vec3 col = mix(g.rgb, d.rgb, wd);
	vec3 nm = mix(gn, dn, wd);
	float rough = mix(g.a, d.a, wd);
	col = mix(col, c.rgb, wc);
	nm = mix(nm, cn, wc);
	rough = mix(rough, c.a * 0.92, wc);
	col *= 1.0 - mk.b * 0.55;
	float pale = 1.0 - smoothstep(pale_x - pale_w, pale_x, wpos.x + (n2 - 0.5) * 6.0);
	col = mix(col, vec3(0.95, 0.94, 0.91), pale * 0.95);
	ALBEDO = col;
	ROUGHNESS = clamp(mix(rough, 1.0, pale), 0.05, 1.0);
	SPECULAR = 0.25;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = (1.0 + wc * 0.6) * (1.0 - pale);
	TANGENT = normalize((VIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
	BINORMAL = normalize((VIEW_MATRIX * vec4(0.0, 0.0, -1.0, 0.0)).xyz);
}
