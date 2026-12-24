shader_type spatial;
// The pickers' raincoats, rubber boots and hats. A vertex colour holds two paints: alpha says how much of
// the wearer's own colour there is, rgb what comes on top of it (mud, linings, soles, dark cloth).
// Texture coordinates are metres.

uniform sampler2D col_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float mean = 0.612;           // the texture's own brightness (linear)
uniform float tiles = 7.0;
uniform float rough_mul = 0.72;
uniform float grain = 0.6;            // how much of its unevenness shows
uniform float relief = 0.75;
uniform float soak = 0.0;             // wool and felt darken in the rain, rubber only shines
uniform float printed = 0.0;          // 1 flowers printed on the cloth, 2 woven checks, 3 denim

instance uniform vec3 tint = vec3(1.0);
instance uniform float wet = 0.0;

varying vec4 vc;

void vertex() {
	vc = COLOR;
}

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(41.7, 289.3))) * 43758.5453);
}

// A house dress's print, in metres of cloth: sprigs of two leaves, and daisies and red posies over them.
vec3 flowers(vec2 uv, vec3 ground) {
	vec3 c = ground;
	float px = fwidth(uv.x) + fwidth(uv.y);
	vec2 q = uv / 0.031 + vec2(3.7, 1.3);
	vec2 id = floor(q);
	float a = h21(id), b = h21(id + 17.1);
	vec2 d = fract(q) - 0.5 - (vec2(a, b) - 0.5) * 0.3;
	float t = a * 6.283;
	d = mat2(vec2(cos(t), sin(t)), vec2(-sin(t), cos(t))) * d;
	float w = px / 0.031;
	d.x = abs(d.x);
	float leaf = length(vec2(d.x - 0.15, d.y) * vec2(1.0, 2.3)) - 0.15;
	c = mix(c, vec3(0.05, 0.16, 0.07), smoothstep(w, -w, leaf) * step(0.25, b) * smoothstep(0.9, 0.3, w));
	q = uv / 0.054;
	id = floor(q);
	a = h21(id + 5.3);
	b = h21(id + 29.9);
	d = fract(q) - 0.5 - (vec2(a, b) - 0.5) * 0.30;
	w = px / 0.054;
	float l = length(d);
	float ang = atan(d.y, d.x) + a * 6.283;
	float edge = (0.22 + 0.10 * b) * (0.68 + 0.32 * abs(cos(ang * 2.5)));
	vec3 petal = a < 0.52 ? vec3(0.80, 0.76, 0.68) : (a < 0.82 ? vec3(0.62, 0.07, 0.09) : vec3(0.78, 0.34, 0.42));
	petal *= 0.72 + 0.28 * smoothstep(0.05, 0.22, l) + 0.06 * cos(ang * 5.0);
	float near = smoothstep(0.8, 0.25, w);
	c = mix(c, petal, smoothstep(edge + w, edge - w, l) * mix(0.55, 1.0, near));
	c = mix(c, vec3(0.78, 0.45, 0.05), smoothstep(0.075 + w, 0.075 - w, l) * near);
	return c;
}

// A flannel's check, 4.4 cm from one repeat to the next (forty of them go round a shirt): broad dark bands
// both ways, darker still where they cross, a thin pale line in the middle of the light ones.
vec3 checks(vec2 uv, vec3 dye) {
	const float P = 0.043982;
	vec2 q = uv / P;
	vec2 w = clamp(fwidth(q) * 1.2, 0.004, 1.0);
	vec2 f = abs(fract(q) - 0.5);
	vec2 band = smoothstep(vec2(0.25) + w, vec2(0.25) - w, f);
	vec2 line = smoothstep(vec2(0.030) + w, vec2(0.030) - w, abs(f - 0.5)) + 0.8 * smoothstep(vec2(0.018) + w, vec2(0.018) - w, abs(f - 0.33));
	vec3 deep = dye * 0.16 + vec3(0.006, 0.005, 0.006);
	vec3 c = mix(dye, deep, (band.x + band.y) * 0.44);
	float far = smoothstep(0.30, 0.08, max(w.x, w.y));
	c = mix(c, vec3(0.74, 0.70, 0.58), clamp(line.x + line.y, 0.0, 1.0) * 0.50 * far);
	return c;
}

// Denim: a dyed thread over a pale one, slubs along the cloth.
vec3 denim(vec2 uv, vec3 dye) {
	float s = h21(vec2(floor(uv.x * 900.0), floor(uv.y * 34.0 + h21(vec2(floor(uv.x * 900.0), 3.0)) * 9.0)));
	float w = clamp(1.0 - fwidth(uv.x) * 500.0, 0.0, 1.0);
	return mix(dye, dye * 0.70 + vec3(0.14, 0.145, 0.15), 0.12 + 0.34 * (s - 0.35) * w);
}

void fragment() {
	vec4 c = texture(col_tex, UV * tiles);
	// the texture is a plain grey: only its unevenness is wanted
	float g = dot(c.rgb, vec3(0.3333)) / mean;
	vec3 dye = tint;
	if (printed > 2.5) {
		dye = denim(UV, tint);
	} else if (printed > 1.5) {
		dye = checks(UV, tint);
	} else if (printed > 0.5) {
		dye = flowers(UV, tint);
	}
	// on a sliver thinner than a pixel the vertex colour runs on past the edge: never below black or above white
	vec4 v = clamp(vc, 0.0, 1.0);
	ALBEDO = (v.rgb + v.a * dye) * mix(1.0, g, grain) * (1.0 - soak * wet);
	ROUGHNESS = clamp(mix(c.a * rough_mul, c.a * rough_mul * 0.5, wet), 0.1, 1.0);
	SPECULAR = 0.5;
	NORMAL_MAP = texture(nrm_tex, UV * tiles).rgb;
	NORMAL_MAP_DEPTH = relief;
	RIM = 0.22;
	RIM_TINT = 0.6;
}
