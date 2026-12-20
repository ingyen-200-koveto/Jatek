shader_type spatial;
// Short coarse fur: the vertex colour streaked along the hair, which lies back towards the tail.
// face = 1 adds the hedgehog's darker brown mask round the eyes and down the snout.
render_mode cull_back;

uniform float face = 0.0;

varying vec3 lpos;

float hash3(vec3 p) { return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453); }
float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1, 0, 0)), f.x), mix(hash3(i + vec3(0, 1, 0)), hash3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash3(i + vec3(0, 0, 1)), hash3(i + vec3(1, 0, 1)), f.x), mix(hash3(i + vec3(0, 1, 1)), hash3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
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
	lpos = VERTEX;
}

void fragment() {
	// streaks: fine across the hair, long along it
	float s1 = vnoise(lpos * vec3(900.0, 900.0, 120.0));
	float s2 = vnoise(lpos * vec3(380.0, 380.0, 60.0) + 7.0);
	float streak = s1 * 0.6 + s2 * 0.4;
	vec3 col = COLOR.rgb * (0.7 + 0.6 * streak);
	if (face > 0.5) {
		// paler cheeks and throat, a darker mask and a dark snout
		float cheek = smoothstep(-0.005, -0.03, lpos.y) * smoothstep(-0.07, -0.02, lpos.z);
		col = mix(col, vec3(0.55, 0.45, 0.33) * (0.8 + 0.4 * streak), cheek * 0.7);
		col *= 1.0 - 0.35 * smoothstep(-0.06, -0.095, lpos.z);
	}
	ALBEDO = col;
	NORMAL = bump(VERTEX, NORMAL, streak * 0.0006);
	ROUGHNESS = 0.82;
	SPECULAR = 0.3;
	BACKLIGHT = col * 0.2;
}
