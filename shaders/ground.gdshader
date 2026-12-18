shader_type spatial;
// Snow ground: soft drifts, bumpy normal and view-dependent glitter.
varying vec3 wpos;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float height(vec2 p) {
	return noise(p * 0.18) * 0.6 + noise(p * 0.9) * 0.25 + noise(p * 4.0) * 0.1 + noise(p * 16.0) * 0.015;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = wpos.xz;
	float h = height(p);
	float e = 0.05;
	float hx = height(p + vec2(e, 0.0)) - h;
	float hz = height(p + vec2(0.0, e)) - h;
	vec3 tn = normalize(vec3(-hx / e * 0.22, -hz / e * 0.22, 1.0));
	NORMAL_MAP = tn * 0.5 + 0.5;
	vec3 lo = vec3(0.74, 0.80, 0.90);
	vec3 hi = vec3(0.95, 0.97, 1.0);
	ALBEDO = mix(lo, hi, smoothstep(0.25, 0.75, h));
	ROUGHNESS = 0.82;
	SPECULAR = 0.45;
	vec2 cell = floor(p * 36.0);
	float r = hash(cell);
	float view = hash(cell + floor((CAMERA_POSITION_WORLD.xz + CAMERA_POSITION_WORLD.y) * 2.5));
	float sparkle = step(0.997, r * 0.35 + view * 0.65 + r * view * 0.0);
	float d = length(fract(p * 36.0) - 0.5);
	EMISSION = vec3(1.0, 0.98, 0.92) * sparkle * smoothstep(0.35, 0.0, d) * 2.5;
}
