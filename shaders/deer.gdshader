shader_type spatial;
// A roe deer's short coat over the painted vertex colour (linear, with the occlusion baked in):
// fine streaks of hair lying back along the body and down the legs, grizzled tips, a soft sheen
// where the coat turns away from you, light through the thin ears, and a wet shine on the nose
// and the hooves (vertex alpha 0 = wet, 1 = fur).
// The rest position comes in through the UVs (UV = x, y; UV2 = z, hair flow), so the hair stays
// put on the skin while the skeleton moves it: flow 0 lies back along the body, 1 runs down the
// legs, 2 is an ear.
render_mode cull_back;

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
	// a zero vector would give NaN, which glow spreads into black squares
	return l2 > 1e-24 ? v * inversesqrt(l2) : normalize(n);
}

void fragment() {
	vec3 rp = vec3(UV.x, UV.y, UV2.x);
	float flow = UV2.y;
	float down = clamp(flow, 0.0, 1.0);
	float ear = step(1.5, flow);
	float wet = 1.0 - COLOR.a;
	float fur = 1.0 - wet;
	// hair runs back along the body (z) and down the legs (y): stretch the noise that way
	vec3 q = mix(rp * vec3(260.0, 260.0, 55.0), rp * vec3(260.0, 55.0, 260.0), down);
	float s1 = vnoise(q);
	float s2 = vnoise(q * 0.43 + 11.0);
	float streak = s1 * 0.55 + s2 * 0.45;
	// grizzled tips: a few paler and darker hairs through the coat
	float grizzle = vnoise(rp * 620.0) - 0.5;
	vec3 base = COLOR.rgb;
	vec3 col = base * mix(1.0, (0.8 + 0.4 * streak) * (1.0 + grizzle * 0.22), fur);
	// soft sheen at the edges, as short fur catches light from behind
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	col += base * rim * 0.3 * fur;
	ALBEDO = col;
	NORMAL = bump(VERTEX, NORMAL, streak * 0.0007 * fur);
	ROUGHNESS = mix(0.86, 0.34, wet);
	SPECULAR = mix(0.28, 0.5, wet);
	BACKLIGHT = ear > 0.5 ? vec3(0.26, 0.1, 0.07) : col * 0.18;
}
