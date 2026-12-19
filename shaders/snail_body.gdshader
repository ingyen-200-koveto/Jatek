shader_type spatial;
// Soft, wet snail body. Vertex colour: r = body, g = eye, a = how far along a tentacle (sway weight).
render_mode cull_back;

instance uniform float seed = 0.0;
instance uniform float retract = 0.0;   // 0 = out crawling, 1 = pulled into the shell
instance uniform float crawl = 1.0;     // crawl animation strength
instance uniform float highlight = 0.0;

varying float eye;
varying vec3 lpos;

float hash3(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	float t = TIME * 1.7 + seed * 11.0;
	float w = COLOR.a;
	// tentacles wave slowly
	VERTEX.x += sin(t + VERTEX.y * 6.0) * 0.06 * w * w;
	VERTEX.y += sin(t * 0.7 + seed) * 0.03 * w * w;
	// peristaltic wave along the foot
	VERTEX.z *= 1.0 + 0.05 * crawl * sin(TIME * 2.6 + seed * 5.0 - VERTEX.z * 9.0) * COLOR.r;
	// pull in towards the shell, tentacles first
	float r = clamp(retract * (1.0 + w), 0.0, 1.0);
	vec3 shell_c = vec3(0.0, 0.25, 0.15);
	VERTEX = mix(VERTEX, shell_c + (VERTEX - shell_c) * 0.25, r);
	eye = COLOR.g;
	lpos = VERTEX;
}

void fragment() {
	float n = vnoise(lpos * 22.0) * 0.6 + vnoise(lpos * 47.0) * 0.4;
	float grid = smoothstep(0.3, 0.7, vnoise(lpos * 13.0));
	vec3 col = mix(vec3(0.42, 0.37, 0.3), vec3(0.25, 0.22, 0.18), grid * 0.8);
	col *= 0.85 + n * 0.3;
	col = mix(col, vec3(0.05, 0.04, 0.04), eye);
	ALBEDO = col;
	ROUGHNESS = 0.18 + n * 0.12;
	SPECULAR = 0.7;
	NORMAL_MAP = normalize(vec3(0.5 + (n - 0.5) * 0.5, 0.5 + (grid - 0.5) * 0.35, 1.0));
	BACKLIGHT = vec3(0.25, 0.2, 0.15);
	EMISSION = vec3(1.0, 0.85, 0.5) * highlight * 0.2;
}
