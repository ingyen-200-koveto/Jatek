shader_type spatial;
// The soft, wet body of a Roman snail: greyish brown skin covered in elongated tubercles with dark
// grooves between them, a smoother, paler sole, greyer tentacles with black eyes. The tubercles
// are big enough to read from standing height and break the wet sheen into little highlights.
// Vertex colour: r = foot (crawl wave), g = eye, b = sole, a = how far along a tentacle (sway).
render_mode cull_back;

instance uniform float seed = 0.0;
instance uniform float retract = 0.0;   // 0 = out crawling, 1 = pulled into the shell
instance uniform float crawl = 1.0;     // crawl animation strength
instance uniform float highlight = 0.0;
instance uniform float sense = 0.0;
instance uniform vec3 skin_tint = vec3(1.0);   // albino, red-blooded ramshorn, golden ...
instance uniform float glow = 0.0;             // the snail of the storms shines from within

varying float eye;
varying float sole;
varying float tent;
varying float mantle;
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
// x: distance to the nearest cell wall of a 3D Worley pattern: 0 in a groove, larger on a tubercle;
// y: a number of the tubercle's own
vec2 cells(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	vec3 own = i;
	for (int x = -1; x <= 1; x++)
	for (int y = -1; y <= 1; y++)
	for (int z = -1; z <= 1; z++) {
		vec3 o = vec3(float(x), float(y), float(z));
		vec3 r = o + hash33(i + o) * 0.85 - f;
		float d = dot(r, r);
		if (d < d1) { d2 = d1; d1 = d; own = i + o; } else if (d < d2) { d2 = d; }
	}
	return vec2(sqrt(d2) - sqrt(d1), hash3(own));
}
vec3 bump(vec3 pos, vec3 n, float h) {
	vec3 dpdx = dFdx(pos);
	vec3 dpdy = dFdy(pos);
	vec3 r1 = cross(dpdy, n);
	vec3 r2 = cross(n, dpdx);
	float det = dot(dpdx, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	vec3 v = abs(det) * n - g;
	float l2 = dot(v, v);
	// a zero vector (degenerate derivatives) would give NaN, which glow spreads into black squares
	return l2 > 1e-24 ? v * inversesqrt(l2) : normalize(n);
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
	mantle = step(0.2, COLOR.r) * step(COLOR.r, 0.6);
	lpos = VERTEX;
	obj_scale = length(MODEL_MATRIX[0].xyz);
}

void fragment() {
	// on a sliver thinner than a pixel the vertex colour runs on past the edge: never below black or above white
	float sole_k = clamp(sole, 0.0, 1.0);
	float eye_k = clamp(eye, 0.0, 1.0);
	float tent_k = clamp(tent, 0.0, 1.0);
	// tubercles: long, flat-topped, in rows that run back and down from the spine to the sole edge,
	// smaller on the head; narrow grooves between them
	float headk = smoothstep(-0.7, -0.9, lpos.z);
	vec3 q = vec3(lpos.x * 18.0, lpos.y * 18.0, (lpos.z + abs(lpos.x) * 0.9 - lpos.y * 0.5) * 8.5);
	q *= 1.0 + headk * 0.3;
	vec2 cw = cells(q + seed);
	float tub = smoothstep(-0.03, 0.40, cw.x);         // 0 in the grooves, 1 on top of a tubercle; they are round
	float tub2 = smoothstep(0.0, 0.5, cells(lpos * vec3(46.0, 50.0, 25.0) + seed * 1.7).x);
	float fine = vnoise(lpos * 70.0 + seed);
	float smooth_k = max(max(sole_k, tent_k * 0.7), mantle);
	float h = mix(tub * 0.75 + tub2 * 0.2 + fine * 0.1, fine * 0.25 + tub2 * 0.1, smooth_k);
	vec3 skin = mix(vec3(0.262, 0.205, 0.136), vec3(0.315, 0.268, 0.192), fract(seed * 7.7));
	vec3 groove = skin * vec3(0.52, 0.47, 0.42);
	vec3 col = mix(groove, skin * (0.86 + 0.28 * cw.y), mix(tub * (0.82 + 0.18 * tub2), 1.0, mantle));
	col *= 0.88 + 0.24 * vnoise(lpos * 6.0 + seed * 2.0);
	// a faint darker stripe down the back of the neck, a greyer, darker head
	col *= 1.0 - 0.12 * smoothstep(0.08, 0.0, abs(lpos.x)) * smoothstep(-0.4, -0.8, lpos.z);
	col = mix(col, col * vec3(0.82, 0.84, 0.88), smoothstep(-0.55, -0.85, lpos.z));
	// the mantle collar in the shell mouth: smooth, thick, a little paler and yellower
	col = mix(col, vec3(0.38, 0.31, 0.2) * (0.88 + 0.2 * fine + 0.1 * tub2), mantle);
	col = mix(col, vec3(0.4, 0.34, 0.25), sole_k);
	col = mix(col, vec3(0.155, 0.135, 0.115) * (0.9 + 0.2 * fine), tent_k);
	col = min(col * skin_tint, vec3(0.8));
	col = mix(col, vec3(0.03, 0.03, 0.03), eye_k);
	ALBEDO = col;
	NORMAL = bump(VERTEX, NORMAL, h * 0.011 * obj_scale);
	// slime: wet and shiny, glossier in the grooves where it pools
	ROUGHNESS = mix(0.34, 0.6, tub * (1.0 - smooth_k * 0.5)) - eye_k * 0.2;
	SPECULAR = 0.33;
	CLEARCOAT = 0.35;
	CLEARCOAT_ROUGHNESS = 0.16;
	// light shines through the thin parts
	BACKLIGHT = vec3(0.16, 0.13, 0.1) * (0.5 + tent_k * 0.8);
	EMISSION = vec3(1.0, 0.85, 0.5) * highlight * 0.2 + vec3(0.32, 0.95, 0.82) * sense * 0.3;
	EMISSION += vec3(0.16, 1.0, 0.72) * glow * (1.0 - eye_k)
		* (0.035 + 0.30 * (1.0 - tub) * (1.0 - smooth_k) + 0.38 * tent_k + 0.22 * sole_k + 0.16 * mantle) * (0.8 + 0.2 * sin(TIME * 2.6 + lpos.z * 5.0));
}
