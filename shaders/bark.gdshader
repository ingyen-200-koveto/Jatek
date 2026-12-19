shader_type spatial;
// Wet bark with vertical ridges and moss on the north side. Base colour from vertex colour.

varying vec3 wp;
varying vec3 wn;
varying vec3 vc;

float hash3(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vc = COLOR.rgb;
}

void fragment() {
	float n = vnoise(vec3(wp.x * 9.0, wp.y * 1.1, wp.z * 9.0));
	float n2 = vnoise(wp * 24.0);
	float ridges = smoothstep(0.25, 0.75, n);
	vec3 col = vc * (0.55 + 0.6 * ridges) * (0.85 + 0.3 * n2);
	float moss = smoothstep(0.1, 0.7, -wn.z + (n2 - 0.5) * 0.6) * smoothstep(3.5, 0.0, wp.y) * 0.8;
	col = mix(col, vec3(0.12, 0.17, 0.05) * (0.8 + 0.4 * n2), moss);
	ALBEDO = col;
	ROUGHNESS = 0.5 - 0.2 * n2;
	SPECULAR = 0.4;
	NORMAL_MAP = vec3(0.5 + (ridges - 0.5) * 0.7, 0.5, 1.0);
}
