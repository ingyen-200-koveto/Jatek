shader_type spatial;
// A thin stream of falling water: clear, with bright threads that run down it. UV.y goes down the fall in
// metres, UV.x round it.
render_mode cull_disabled, shadows_disabled, depth_draw_never;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	// it wavers more the further it has fallen
	float k = smoothstep(0.0, 0.40, UV.y);
	VERTEX.x += 0.004 * k * sin(TIME * 9.0 - UV.y * 26.0);
	VERTEX.z += 0.004 * k * sin(TIME * 7.3 - UV.y * 21.0 + 1.0);
	VERTEX += NORMAL * 0.0022 * k * sin(TIME * 17.0 - UV.y * 60.0 + UV.x * 6.283);
}

void fragment() {
	float down = UV.y * 9.0 - TIME * 13.0;
	float a = vn(vec2(UV.x * 9.0, down * 0.35)) * 0.6 + vn(vec2(UV.x * 23.0, down)) * 0.4;
	float thread = smoothstep(0.48, 0.78, a);
	float edge = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = mix(vec3(0.34, 0.40, 0.42), vec3(0.86, 0.90, 0.92), thread);
	ALPHA = clamp(0.16 + 0.42 * thread + 0.40 * edge * edge, 0.0, 0.85);
	ROUGHNESS = 0.06;
	SPECULAR = 0.7;
}
