shader_type spatial;
// The soft, wet body of a Roman snail: pale yellowish grey skin covered in elongated tubercles
// with darker grooves between them, a smoother, paler sole, greyer tentacles with black eyes.
// Vertex colour: r = foot (crawl wave), g = eye, b = sole, a = how far along a tentacle (sway).
render_mode cull_back;

instance uniform float seed = 0.0;
instance uniform float retract = 0.0;   // 0 = out crawling, 1 = pulled into the shell
instance uniform float crawl = 1.0;     // crawl animation strength
instance uniform float highlight = 0.0;

varying float eye;
varying float sole;
varying float tent;
varying vec3 lpos;
varying float obj_scale;

vec3 hash33(vec3 p) {
	p = vec3(dot(p, vec3(127.1, 311.7, 74.7)), dot(p, vec3(269.5, 183.3, 246.1)), dot(p, vec3(113.5, 271.9, 124.6)));
	return fract(sin(p) * 43758.5453);
}
float hash3(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
// distance to the nearest cell wall of a 3D Worley pattern: 0 in a groove, larger on a tubercle
float cells(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int x = -1; x <= 1; x++)
	for (int y = -1; y <= 1; y++)
	for (int z = -1; z <= 1; z++) {
		vec3 o = vec3(float(x), float(y), float(z));
		vec3 r = o + hash33(i + o) * 0.85 - f;
		float d = dot(r, r);
		if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
	}
	return sqrt(d2) - sqrt(d1);
}
vec3 bump(vec3 pos, vec3 n, float h) {
	vec3 dpdx = dFdx(pos);
	vec3 dpdy = dFdy(pos);
	vec3 r1 = cross(dpdy, n);
	vec3 r2 = cross(n, dpdx);
	float det = dot(dpdx, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	return normalize(abs(det) * n - g);
}

void vertex() {
	float t = TIME * 1.7 + seed * 11.0;
	float w = COLOR.a;
	// tentacles wave slowly, and now and then one dips
	VERTEX.x += sin(t + VERTEX.y * 6.0) * 0.05 * w * w;
	VERTEX.y += (sin(t * 0.7 + seed) * 0.03 - max(0.0, sin(t * 0.23 + seed * 2.0)) * 0.05) * w * w;
	// peristaltic wave along the foot
	VERTEX.z *= 1.0 + 0.05 * crawl * sin(TIME * 2.6 + seed * 5.0 - VERTEX.z * 9.0) * COLOR.r;
	// pull in towards the shell, tentacles first
	float r = clamp(retract * (1.0 + w), 0.0, 1.0);
	vec3 shell_c = vec3(0.08, 0.42, 0.22);   // inside the shell, just above its mouth
	VERTEX = mix(VERTEX, shell_c + (VERTEX - shell_c) * 0.25, r);
	eye = COLOR.g;
	sole = COLOR.b;
	tent = smoothstep(0.0, 0.15, w);
	lpos = VERTEX;
	obj_scale = length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	// tubercles: stretched along the body, finer on the head and tentacles
	vec3 q = lpos * vec3(46.0, 50.0, 13.0) + seed;
	float cw = cells(q);
	float tub = smoothstep(0.0, 0.5, cw);              // 0 in the grooves, 1 on top of a bump
	float fine = vnoise(lpos * 70.0 + seed);
	float h = mix(tub * 0.9 + fine * 0.15, fine * 0.25, max(sole, tent * 0.7));
	vec3 skin = vec3(0.58, 0.53, 0.42);
	vec3 groove = vec3(0.4, 0.36, 0.29);
	vec3 col = mix(groove, skin, tub);
	col *= 0.9 + 0.2 * vnoise(lpos * 6.0 + seed * 2.0);
	// a faint darker stripe down the back of the neck, paler flanks
	col *= 1.0 - 0.12 * smoothstep(0.08, 0.0, abs(lpos.x)) * smoothstep(-0.5, -0.9, lpos.z);
	col = mix(col, vec3(0.66, 0.62, 0.53), sole);
	col = mix(col, vec3(0.3, 0.28, 0.26) * (0.9 + 0.2 * fine), tent);
	col = mix(col, vec3(0.03, 0.03, 0.03), eye);
	ALBEDO = col;
	NORMAL = bump(VERTEX, NORMAL, h * 0.006 * obj_scale);
	// slime: wet and shiny, glossier in the grooves where it pools
	ROUGHNESS = mix(0.12, 0.3, tub) - eye * 0.08;
	SPECULAR = 0.65;
	CLEARCOAT = 0.3;
	CLEARCOAT_ROUGHNESS = 0.1;
	// light shines through the thin parts
	BACKLIGHT = vec3(0.3, 0.26, 0.2) * (0.6 + tent * 0.6);
	EMISSION = vec3(1.0, 0.85, 0.5) * highlight * 0.2;
}
