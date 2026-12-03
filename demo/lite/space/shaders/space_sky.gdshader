shader_type sky;

// Deep-space background: nebula wisps, a soft galactic band and sparse
// twinkling stars, all procedural so the demo ships no sky textures.
uniform vec3 deep_color : source_color = vec3(0.006, 0.010, 0.028);
uniform vec3 nebula_color : source_color = vec3(0.17, 0.08, 0.34);
uniform vec3 nebula_edge : source_color = vec3(0.05, 0.26, 0.42);
uniform float nebula_scale : hint_range(0.5, 8.0) = 2.6;
uniform float star_density : hint_range(0.980, 0.9999) = 0.9965;
uniform float star_brightness : hint_range(0.0, 3.0) = 1.35;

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
	for (int i = 0; i < 5; i++) {
		value += amplitude * noise3(p);
		p *= 2.07;
		amplitude *= 0.5;
	}
	return value;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float nebula = fbm(dir * nebula_scale * 2.4 + vec3(1.7, 4.2, 2.9));
	// A soft galactic band across the sky, brightest near the horizontal plane.
	float band = exp(-pow(dir.y * 2.1, 2.0));
	float wisps = smoothstep(0.46, 0.86, nebula) * (0.30 + 0.70 * band);

	vec3 color = deep_color;
	color = mix(color, nebula_color, wisps * 0.30);
	color = mix(color, nebula_edge, pow(wisps, 3.0) * 0.20);

	vec3 grid = dir * 190.0;
	vec3 cell = floor(grid);
	float star_seed = hash13(cell);
	if (star_seed > star_density) {
		vec3 jitter = vec3(hash13(cell + 1.3), hash13(cell + 7.9), hash13(cell + 3.1));
		float distance = length(grid - (cell + jitter));
		float sparkle = smoothstep(0.42, 0.0, distance);
		float twinkle = 0.55 + 0.45 * sin(TIME * 2.3 + star_seed * 80.0);
		vec3 star_color = mix(vec3(0.72, 0.82, 1.0), vec3(1.0, 0.86, 0.68), hash13(cell + 5.0));
		color += star_color * sparkle * twinkle * star_brightness;
	}

	COLOR = color;
}
