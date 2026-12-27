shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;

// Procedural planet surface: continents, polar caps and an atmospheric limb,
// with a day/night terminator driven by the planet's own clock.
uniform vec3 base_color : source_color = vec3(0.16, 0.32, 0.58);
uniform vec3 accent_color : source_color = vec3(0.45, 0.68, 0.40);
uniform vec3 atmosphere_color : source_color = vec3(0.42, 0.66, 1.0);
uniform vec3 phase_tint : source_color = vec3(0.5, 0.6, 0.9);
uniform float day_mix : hint_range(0.0, 1.0) = 1.0;
uniform float seed = 0.0;
// Gas giants read as bands, not continents.
uniform float banding : hint_range(0.0, 1.0) = 0.0;
// How much polar cap a world carries; Mercury barely has any.
uniform float polar_strength : hint_range(0.0, 1.0) = 1.0;
// A dimmed world steps out of the frame so the featured one leads.
uniform float dim : hint_range(0.0, 1.0) = 1.0;
// Restrained bounced light to keep the actual dark-side shape visible.
uniform float visibility_fill : hint_range(0.0, 0.35) = 0.0;

varying vec3 local_pos;

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float n000 = hash13(cell);
	float n100 = hash13(cell + vec3(1.0, 0.0, 0.0));
	float n010 = hash13(cell + vec3(0.0, 1.0, 0.0));
	float n110 = hash13(cell + vec3(1.0, 1.0, 0.0));
	float n001 = hash13(cell + vec3(0.0, 0.0, 1.0));
	float n101 = hash13(cell + vec3(1.0, 0.0, 1.0));
	float n011 = hash13(cell + vec3(0.0, 1.0, 1.0));
	float n111 = hash13(cell + vec3(1.0, 1.0, 1.0));
	float x00 = mix(n000, n100, f.x);
	float x10 = mix(n010, n110, f.x);
	float x01 = mix(n001, n101, f.x);
	float x11 = mix(n011, n111, f.x);
	return mix(mix(x00, x10, f.y), mix(x01, x11, f.y), f.z);
}

float fbm(vec3 p) {
	float value = 0.0;
	float amplitude = 0.5;
	for (int i = 0; i < 4; i++) {
		value += amplitude * noise3(p);
		p *= 2.07;
		amplitude *= 0.5;
	}
	return value;
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 p = normalize(local_pos);
	float continents = fbm(p * 2.6 + vec3(seed));
	float detail = fbm(p * 7.0 - vec3(seed * 0.7));
	float land = smoothstep(0.44, 0.58, continents + detail * 0.16);
	vec3 surface = mix(base_color, accent_color, land);

	// Gas giants read as bands across the latitude, not continents.
	float bands = sin(p.y * 16.0 + continents * 3.0) * 0.5 + 0.5;
	surface = mix(surface, accent_color, bands * banding * 0.5);

	// Ice caps: latitude falloff from the sphere's local up axis.
	float polar = smoothstep(0.70, 0.97, abs(p.y)) * polar_strength;
	surface = mix(surface, vec3(0.88, 0.93, 1.0), polar * 0.65);

	// The clock's own day fraction darkens the whole body; the star's light
	// still sculpts the visible side. The night floor keeps the dark limb
	// readable instead of letting the planet vanish.
	vec3 albedo = surface * mix(0.45, 1.0, day_mix);
	ROUGHNESS = 0.92;
	SPECULAR = 0.18;

	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 emission = surface * phase_tint * 0.06;
	emission += mix(surface, atmosphere_color, 0.25) * visibility_fill;
	emission += atmosphere_color * rim * (0.37 + 0.43 * day_mix);
	emission += surface * atmosphere_color * (1.0 - day_mix) * 0.06;

	ALBEDO = albedo * dim;
	EMISSION = emission * dim;
}
