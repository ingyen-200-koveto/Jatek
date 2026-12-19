shader_type sky;
// Painted dusk-to-night sky: gradient, sun glow, drifting cloud banks, stars and a moon.

uniform vec3 zenith : source_color = vec3(0.25, 0.4, 0.65);
uniform vec3 horizon : source_color = vec3(0.95, 0.7, 0.45);
uniform vec3 ground_col : source_color = vec3(0.08, 0.09, 0.07);
uniform vec3 sun_col : source_color = vec3(1.0, 0.7, 0.4);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.75, 0.55);
uniform vec3 cloud_dark : source_color = vec3(0.35, 0.33, 0.4);
uniform float cloud_cover = 0.5;
uniform float night = 0.0;
uniform float flash = 0.0;
uniform vec3 moon_dir = vec3(-0.4, 0.45, -0.8);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 5; i++) {
		s += vn(p) * a;
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return s;
}

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col = mix(horizon, zenith, pow(clamp(h, 0.0, 1.0), 0.55));
	col = mix(col, ground_col, smoothstep(0.0, -0.08, h));
	vec3 sd = LIGHT0_DIRECTION;
	float sun = max(dot(d, sd), 0.0);
	col += sun_col * (pow(sun, 6.0) * 0.45 + pow(sun, 64.0) * 1.2) * (1.0 - night);
	col += sun_col * smoothstep(0.9995, 0.9999, sun) * 6.0 * (1.0 - night) * step(-0.02, sd.y);
	// clouds on a flat layer above the camera
	if (h > -0.02) {
		vec2 uv = d.xz / (h + 0.12) * 0.55 + vec2(TIME * 0.004, TIME * 0.0015);
		float c = fbm(uv * 1.6);
		float cov = smoothstep(1.0 - cloud_cover - 0.1, 1.0 - cloud_cover + 0.25, c);
		float lit = clamp(dot(normalize(vec3(uv.x, 1.0, uv.y)), sd) * 0.5 + 0.5, 0.0, 1.0);
		float edge = fbm(uv * 3.1 + 4.0);
		vec3 cc = mix(cloud_dark, cloud_lit, clamp(lit * 0.6 + pow(sun, 3.0) * 0.8 + edge * 0.2, 0.0, 1.0));
		col = mix(col, cc, cov * smoothstep(-0.02, 0.12, h) * 0.92);
		// stars and moon behind thin cloud
		float st = step(0.9965, hash(floor(d.xz / (h + 0.3) * 260.0))) * smoothstep(0.1, 0.4, h);
		col += vec3(0.8, 0.85, 1.0) * st * night * (1.0 - cov) * 0.9;
		float md = max(dot(d, normalize(moon_dir)), 0.0);
		col += vec3(0.75, 0.82, 1.0) * (smoothstep(0.9993, 0.9996, md) * 2.5 + pow(md, 80.0) * 0.25) * night * (1.0 - cov * 0.7);
	}
	col += vec3(0.7, 0.75, 1.0) * flash * smoothstep(-0.05, 0.3, h);
	COLOR = col;
}
