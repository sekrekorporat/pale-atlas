// Shared by the Pale-born shaders: value noise + the "erased from the cut" dissolve.
float pale_hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(pale_hash(i), pale_hash(i + vec3(1.0, 0.0, 0.0)), f.x),
			mix(pale_hash(i + vec3(0.0, 1.0, 0.0)), pale_hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(pale_hash(i + vec3(0.0, 0.0, 1.0)), pale_hash(i + vec3(1.0, 0.0, 1.0)), f.x),
			mix(pale_hash(i + vec3(0.0, 1.0, 1.0)), pale_hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

// Two octaves, object space, so the burn pattern sticks to the body.
float burn_noise(vec3 p, float seed) {
	return vnoise(p * 5.0 + seed) * 0.7 + vnoise(p * 17.0 + seed) * 0.3;
}
