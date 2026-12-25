shader_type spatial;
// The ghost snail that walks in the fog: you see the grass through it. Its rim is the brightest, wisps of
// mist drift up through it, and it does not quite touch the ground. Soft parts and shell alike; the vertex
// colours and what they mean are those of snail_body.gdshader (the shell has none: white).
render_mode blend_mix, depth_draw_always, cull_back, unshaded, shadows_disabled;

instance uniform float seed = 0.0;
instance uniform float retract = 0.0;
instance uniform float crawl = 1.0;
instance uniform float highlight = 0.0;
instance uniform float sense = 0.0;
instance uniform vec3 skin_tint = vec3(1.0);
instance uniform float glow = 0.0;
instance uniform vec3 tint = vec3(1.0);
instance uniform float bands = 0.0;             // 2 on its shell, 0 on the soft parts

varying vec3 lpos;
varying float eye;

float hash3(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	if (bands < 1.0) {
		float t = TIME * 1.1 + seed * 11.0;
		float w = COLOR.a;
		VERTEX.x += sin(t + VERTEX.y * 6.0) * 0.06 * w * w;
		VERTEX.y += sin(t * 0.7 + seed) * 0.04 * w * w;
		VERTEX.z *= 1.0 + 0.05 * crawl * sin(TIME * 2.0 + seed * 5.0 - VERTEX.z * 9.0) * COLOR.r;
		float r = clamp(retract * (1.0 + w), 0.0, 1.0);
		vec3 shell_c = vec3(0.08, 0.42, 0.22);
		VERTEX = mix(VERTEX, shell_c + (VERTEX - shell_c) * 0.25, r);
		eye = COLOR.g;
	} else {
		eye = 0.0;
	}
	lpos = VERTEX;
	VERTEX.y += 0.16 + 0.05 * sin(TIME * 0.9 + seed * 3.0);
}

void fragment() {
	float f = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float rim = pow(f, 1.7);
	float mist = vnoise(lpos * vec3(5.0, 3.0, 5.0) + vec3(seed * 3.0, -TIME * 0.35, TIME * 0.12));
	mist = smoothstep(0.35, 0.85, mist * 0.7 + 0.3 * vnoise(lpos * 13.0 - vec3(0.0, TIME * 0.6, 0.0)));
	float k = 0.10 + 0.95 * rim + 0.30 * mist;
	vec3 col = mix(vec3(0.40, 0.58, 0.86), vec3(0.86, 0.95, 1.0), clamp(rim * 1.2 + mist * 0.35, 0.0, 1.0));
	// two dark holes to look at you with
	col = mix(col, vec3(0.02, 0.03, 0.05), clamp(eye, 0.0, 1.0));
	ALBEDO = col * (0.75 + 0.45 * rim) + vec3(1.0, 0.9, 0.6) * highlight * 0.25 + vec3(0.32, 0.95, 0.82) * sense * 0.2;
	ALPHA = clamp(mix(k, 0.9, clamp(eye, 0.0, 1.0)), 0.0, 0.94);
}
