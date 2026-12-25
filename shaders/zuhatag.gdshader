shader_type spatial;
// Water falling off the end of the mill's trough: clear where it leaves the wood, torn and white below.
render_mode cull_disabled, depth_draw_never, shadows_disabled;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

varying float down;

void vertex() {
	down = COLOR.r;
}

void fragment() {
	float t = TIME;
	float fast = mix(1.3, 3.4, down);
	vec2 q = vec2(UV.x * 26.0, UV.y * 5.0 - t * fast);
	float strand = noise(q) * 0.6 + noise(q * vec2(2.3, 1.7) + 7.0) * 0.4;
	float white = smoothstep(0.52 - 0.30 * down, 0.86 - 0.25 * down, strand);
	float edge = smoothstep(0.37, 0.30, abs(UV.x) + 0.10 * down * noise(vec2(UV.y * 9.0 - t * 4.0, 3.0)));
	ALBEDO = mix(vec3(0.10, 0.13, 0.12), vec3(0.80, 0.86, 0.90), white);
	ROUGHNESS = mix(0.06, 0.55, white);
	SPECULAR = 0.5;
	NORMAL = normalize(NORMAL + 0.35 * vec3(noise(q + 3.0) - 0.5, noise(q + 9.0) - 0.5, 0.0));
	ALPHA = edge * mix(0.42, 0.92, max(white, 0.35 * down)) * smoothstep(1.02, 0.94, down);
}
