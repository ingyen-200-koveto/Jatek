shader_type spatial;
// An old rail: rusty all over, and on top (UV.x = 1) worn bright where wheels still run now and then.
render_mode diffuse_burley;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float n = noise(vec2(UV.y * 9.0, UV.x * 6.0)) * 0.6 + noise(vec2(UV.y * 43.0, UV.x * 17.0)) * 0.4;
	float top = smoothstep(0.55, 1.0, UV.x);
	vec3 rust = mix(vec3(0.085, 0.040, 0.020), vec3(0.20, 0.095, 0.045), n);
	vec3 bare = mix(vec3(0.17, 0.155, 0.145), vec3(0.30, 0.29, 0.285), n);
	float worn = top * smoothstep(0.25, 0.6, n + 0.25);
	ALBEDO = mix(rust, bare, worn);
	METALLIC = 0.75 * worn;
	ROUGHNESS = mix(0.86, 0.34, worn);
	SPECULAR = 0.4;
}
