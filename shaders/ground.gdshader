shader_type spatial;
// Terrain: mud, grass, leaf litter and asphalt blended by vertex colour (r, g, b, a),
// puddles from UV2.x with rain ripples, deep sucking mud from UV2.y.

global uniform float rain_amount;

varying vec3 wpos;
varying vec3 wnorm;
varying vec4 mask;
varying float puddle;
varying float deep;

float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}

// small lumps in the mud, in metres; the grid is turned so its squares never line up with the view
float lumps(vec2 p) {
	vec2 q = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)) * p;
	return vnoise2(q * 9.0) * 0.008 + vnoise2(q * 31.0 + 5.3) * 0.0028;
}

vec2 ripple(vec2 p, float cell, float speed) {
	vec2 id = floor(p / cell);
	vec2 f = p / cell - id;
	vec2 acc = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 c = o + vec2(hash2(id + o), hash2(id + o + 17.1));
			float t = fract(TIME * speed + hash2(id + o + 3.3));
			vec2 d = f - c;
			float dist = length(d) * cell;
			float w = dist - t * 0.15;
			float ring = sin(clamp(w * 180.0, -3.14159, 3.14159)) * smoothstep(0.025, 0.0, abs(w)) * (1.0 - t);
			acc += normalize(d + vec2(1e-4)) * ring;
		}
	}
	return acc;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	mask = COLOR;
	puddle = UV2.x;
	deep = UV2.y;
}

// slow, soft swells in deep mud, in metres
float sludge(vec2 p) {
	return vnoise2(p * 2.6) * 0.035 + vnoise2(p * 7.3 + 3.1) * 0.012;
}

void fragment() {
	vec2 p = wpos.xz;
	float n1 = vnoise2(p * 0.35);
	float n2 = vnoise2(p * 2.2);
	float n3 = vnoise2(p * 9.0);
	float n4 = vnoise2(p * 31.0);
	vec3 grass = mix(vec3(0.11, 0.2, 0.035), vec3(0.2, 0.32, 0.06), n1) * (0.8 + 0.4 * n3);
	vec3 mud = mix(vec3(0.16, 0.085, 0.04), vec3(0.24, 0.13, 0.06), n2) * (0.85 + 0.3 * n4);
	vec3 leaves = mix(vec3(0.2, 0.1, 0.035), vec3(0.34, 0.19, 0.07), step(0.55, n3)) * (0.7 + 0.5 * n4);
	leaves = mix(leaves, vec3(0.08, 0.12, 0.03), smoothstep(0.6, 0.8, n2) * 0.6);
	vec3 road = vec3(0.09, 0.09, 0.095) * (0.8 + 0.35 * n4) + vec3(0.02) * step(0.82, n3);
	vec4 m = mask / max(0.001, mask.r + mask.g + mask.b + mask.a);
	vec3 col = mud * m.r + grass * m.g + leaves * m.b + road * m.a;
	float wet = rain_amount;
	float rough = 0.55 * m.r + 0.8 * m.g + 0.7 * m.b + 0.5 * m.a;
	rough = mix(rough, rough * 0.45, wet);
	col *= mix(1.0, 0.75, wet * (m.r + m.a));
	// deep mud: dark, glossy sludge
	float dk = smoothstep(0.05, 0.6, deep);
	vec3 slime = mix(vec3(0.07, 0.042, 0.022), vec3(0.13, 0.075, 0.036), n3) * (0.85 + 0.3 * n4);
	col = mix(col, slime, dk * 0.85);
	rough = mix(rough, mix(0.3, 0.1, wet), dk);
	float pd = smoothstep(0.5, 0.62, puddle + (n2 - 0.5) * 0.3);
	col = mix(col, col * 0.35 + vec3(0.01, 0.012, 0.014), pd);
	rough = mix(rough, 0.03, pd);
	vec2 rip = (ripple(p, 0.33, 1.1) + ripple(p + 7.7, 0.21, 1.37)) * wet * pd;
	// the normal follows the slope of the lumps (not the noise value itself, which shows its grid)
	float e = 0.004;
	float h0 = lumps(p);
	vec2 slope = vec2(lumps(p + vec2(e, 0.0)) - h0, lumps(p + vec2(0.0, e)) - h0) / e;
	vec3 bump = vec3(-slope.x, 0.0, -slope.y) * (1.0 - pd) * (1.0 - m.a * 0.7);
	if (dk > 0.001) {
		float s0 = sludge(p);
		vec2 ss = vec2(sludge(p + vec2(0.02, 0.0)) - s0, sludge(p + vec2(0.0, 0.02)) - s0) / 0.02;
		bump += vec3(-ss.x, 0.0, -ss.y) * dk * (1.0 - pd);
	}
	vec3 nrm = normalize(wnorm + bump + vec3(rip.x, 0.0, rip.y) * 0.5);
	NORMAL = normalize((VIEW_MATRIX * vec4(nrm, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.03, 1.0);
	SPECULAR = 0.5;
}
