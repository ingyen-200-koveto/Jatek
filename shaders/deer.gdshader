shader_type spatial;
// A roe deer's short summer coat: the painted vertex colour (red-brown back, buff belly, the pale
// rump patch, the dark muzzle) broken by fine streaks of hair that lie back along the body and
// down the legs, a soft sheen where the coat turns away from you, and light through the ears.
render_mode cull_back;

uniform float ear = 0.0;          // 1 on the ears: thin, the lamp shines pink through them
uniform float down = 0.0;         // 1 on the legs: the hair runs down them, not back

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
	// a zero vector would give NaN, which glow spreads into black squares
	return l2 > 1e-24 ? v * inversesqrt(l2) : normalize(n);
}

void vertex() {
	lpos = VERTEX;
}

void fragment() {
	// hair runs back along the body (z) and down the legs and neck (y): stretch the noise that way
	vec3 q = mix(lpos * vec3(260.0, 260.0, 55.0), lpos * vec3(260.0, 55.0, 260.0), down);
	float s1 = vnoise(q);
	float s2 = vnoise(q * 0.43 + 11.0);
	float streak = s1 * 0.55 + s2 * 0.45;
	// grizzled tips: a few paler and darker hairs through the coat
	float grizzle = vnoise(lpos * 620.0) - 0.5;
	// the painted colours are picked by eye (sRGB): into linear light for the albedo
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	vec3 col = base * (0.78 + 0.44 * streak) * (1.0 + grizzle * 0.25);
	// soft sheen at the edges, as short fur catches light from behind
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	col += base * rim * 0.35;
	ALBEDO = col;
	NORMAL = bump(VERTEX, NORMAL, streak * 0.0007);
	ROUGHNESS = 0.86;
	SPECULAR = 0.28;
	if (ear > 0.5) {
		BACKLIGHT = vec3(0.55, 0.22, 0.16);
	} else {
		BACKLIGHT = col * 0.18;
	}
}
