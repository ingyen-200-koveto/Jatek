shader_type spatial;
// Old walls: rubble stone set in lime mortar, or bricks laid in courses. The stones are cells of a
// world-space pattern on the wall's own plane, so a wall of any shape gets them without UVs; in a vault
// (laid) the courses follow the texture coordinates instead, u along a brick, in metres.
// Vertex colour (or `tint` on meshes without colours) tints the stone; vertex alpha says where moss
// grows. Rain darkens the stone and makes it glisten.

global uniform float rain_amount;

uniform float brick = 0.0;              // 0 rubble stone, 1 bricks
uniform float bond = 1.0;               // 1: a course of long bricks, a course of short ones; 0: long ones only
uniform float laid = 0.0;               // 1: the courses follow UV
uniform vec3 tint : source_color = vec3(1.0);
uniform float moss_k = 1.0;
uniform float scale = 1.0;
uniform float joints = 1.0;             // 1 mortared stones, near 0 bare rock with fine cracks

varying vec3 wp;
varying vec3 wn;
varying vec3 wu;
varying vec3 wv;
varying vec4 vc;

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 h22(vec2 p) { return vec2(h21(p), h21(p + 19.19)); }
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

// x: how far inside its stone (0 at the joint), y: a number for the stone
vec2 rubble(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	vec2 id = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 r = o + 0.15 + 0.7 * h22(i + o) - f;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = i + o;
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec2(sqrt(d2) - sqrt(d1), h21(id));
}

// x: how far inside its brick, in metres (0 at its edge, less than that in the joint), y: a number for the brick
vec2 bricks(vec2 p) {
	// laid by hand: no course is quite level, no two bricks quite the same
	p += (vec2(vn(p * 1.9 + 3.0), vn(p.yx * 1.5 + 7.0)) - 0.5) * vec2(0.010, 0.024);
	float row = floor(p.y / 0.075);
	float even = mod(row, 2.0);
	bool head = bond > 0.5 && even > 0.5;
	float w = head ? 0.15 : 0.30;
	float x = p.x + (bond > 0.5 ? (head ? 0.075 : 0.0) : 0.15 * even) + (h21(vec2(row, 3.7)) - 0.5) * 0.024;
	float n = floor(x / w);
	vec2 size = vec2(w, 0.075) * 0.5;
	float id = h21(vec2(n, row));
	vec2 half_ = size - 0.0056 - 0.0026 * vec2(fract(id * 13.7), fract(id * 29.3));
	const float r = 0.008;
	vec2 c = abs(vec2(x - n * w, p.y - row * 0.075) - size) - half_ + r;
	return vec2(r - length(max(c, vec2(0.0))) - min(max(c.x, c.y), 0.0), id);
}

// The wall at a place. x: how far it stands out (metres), y: 1 on a stone, 0 in a joint, z: a number for the
// stone, w: how worn it is just there. far: from there on joints are thinner than a pixel.
vec4 at(vec2 uv, float far) {
	float n = vn(uv * 13.0) * 0.6 + vn(uv * 41.0) * 0.4;
	if (brick > 0.5) {
		vec2 c = bricks(uv);
		float s = smoothstep(-0.001, 0.0062, c.x - 0.0052 * (n - 0.42));
		return vec4((s * (0.0050 + 0.0022 * c.y) + n * 0.0016) * (1.0 - far), s, c.y, n);
	}
	vec2 c = rubble(uv * vec2(4.6, 7.4));
	// bare rock: the joints close to hairline cracks, and the stones run into each other
	float s = mix(smoothstep(0.0, 0.025, c.x), smoothstep(0.03, 0.13, c.x), joints);
	return vec4((s * 0.012 + n * 0.002) * (1.0 - far), s, c.y, n);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (laid > 0.5) {
		wu = (MODEL_MATRIX * vec4(TANGENT, 0.0)).xyz;
		wv = (MODEL_MATRIX * vec4(BINORMAL, 0.0)).xyz;
	}
	vc = COLOR;
}

void fragment() {
	vec3 n0 = normalize(wn);
	vec3 an = abs(n0);
	// where on the wall this is, and which way u and v go
	vec2 uv = UV;
	vec3 du = wu;
	vec3 dv = wv;
	if (laid < 0.5) {
		if (an.y > 0.7) {
			uv = wp.xz;
			du = vec3(1.0, 0.0, 0.0);
			dv = vec3(0.0, 0.0, 1.0);
		} else if (an.x > an.z) {
			uv = wp.zy;
			du = vec3(0.0, 0.0, 1.0);
			dv = vec3(0.0, 1.0, 0.0);
		} else {
			uv = wp.xy;
			du = vec3(1.0, 0.0, 0.0);
			dv = vec3(0.0, 1.0, 0.0);
		}
	}
	uv *= scale;
	// further off a joint is thinner than a pixel: there the wall takes the shade of both together
	vec2 px = fwidth(uv);
	float far = brick > 0.5 ? smoothstep(0.45, 1.7, max(px.x / 0.060, px.y / 0.018)) : smoothstep(0.35, 1.3, max(px.x / 0.036, px.y / 0.016) * 0.35);
	vec4 w = at(uv, far);
	float stone = mix(w.y, brick > 0.5 ? 0.78 : 0.80, far);
	float id = w.z;
	float n = w.w;
	vec3 base = clamp(vc.rgb, 0.0, 1.0) * tint;
	vec3 col;
	vec3 mortar;
	float wet = rain_amount;
	float salt = 0.0;
	if (brick > 0.5) {
		// each from its own corner of the kiln: most red, some pale, some burnt nearly black
		float k = mix(id, 0.5, far);
		col = base * (0.74 + 0.52 * k) * (0.80 + 0.40 * n);
		col = mix(col, col * vec3(0.52, 0.46, 0.50), step(0.90, fract(id * 7.31)) * (1.0 - far));
		col = mix(col, col * vec3(1.28, 1.36, 1.30), step(0.80, fract(id * 3.77)) * (1.0 - far));
		mortar = vec3(0.41, 0.36, 0.29) * (0.62 + 0.42 * n);
		// the salt the damp leaves behind, and what is left of an old coat of lime
		float big = vn(uv * 0.55 + 4.0) * 0.55 + vn(uv * 1.9 + 9.0) * 0.30 + vn(uv * 7.0) * 0.15;
		salt = smoothstep(0.56, 0.74, big + 0.10 * (n - 0.5)) * 0.62;
		col = mix(col, vec3(0.62, 0.58, 0.50) * (0.80 + 0.35 * n), salt);
		mortar = mix(mortar, vec3(0.50, 0.46, 0.39), salt);
	} else {
		col = base * mix(0.86 + 0.25 * id, 0.66 + 0.55 * id, joints) * (0.85 + 0.3 * n);
		col = mix(col, col * vec3(1.08, 0.98, 0.86), step(0.7, fract(id * 7.3)));
		mortar = base * vec3(0.9, 0.88, 0.8) * 0.55;
	}
	col = mix(mortar, col, stone);
	// moss in the joints first, then over the stones where it is thick
	float moss = clamp(vc.a * moss_k, 0.0, 1.0);
	float mk = smoothstep(0.25, 0.75, moss + (vn(uv * 3.0) - 0.5) * 0.6) * (1.0 - stone * 0.55);
	col = mix(col, vec3(0.1, 0.2, 0.04) * (0.75 + 0.5 * n), mk);
	col *= mix(1.0, 0.72, wet * (1.0 - 0.5 * salt));
	// stones stand out of the joints: the slope of that, measured over a pixel and never less than a millimetre
	float e = max(0.0012, 0.7 * max(px.x, px.y));
	vec2 g = vec2(at(uv + vec2(e, 0.0), far).x, at(uv + vec2(0.0, e), far).x) - w.x;
	vec3 nrm = normalize(n0 - (du * g.x + dv * g.y) * (scale / e));
	NORMAL = normalize((VIEW_MATRIX * vec4(nrm, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.92, 0.85, stone), 0.4, wet * (1.0 - mk * 0.5) * (1.0 - 0.7 * salt));
	SPECULAR = 0.4;
}
