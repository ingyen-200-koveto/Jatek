shader_type spatial;
// Old walls: rubble stone set in lime mortar, or bricks laid in courses. The stones are cells of a
// world-space pattern on the wall's own plane, so a wall of any shape gets them without UVs.
// Vertex colour (or `tint` on meshes without colours) tints the stone; vertex alpha says where moss
// grows. Rain darkens the stone and makes it glisten.

global uniform float rain_amount;

uniform float brick = 0.0;              // 0 rubble stone, 1 bricks
uniform vec3 tint : source_color = vec3(1.0);
uniform float moss_k = 1.0;
uniform float scale = 1.0;
uniform float joints = 1.0;             // 1 mortared stones, near 0 bare rock with fine cracks

varying vec3 wp;
varying vec3 wn;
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

vec2 bricks(vec2 p) {
	vec2 q = p / vec2(0.25, 0.075);
	float row = floor(q.y);
	q.x += 0.5 * mod(row, 2.0);
	vec2 id = floor(q);
	vec2 f = fract(q);
	float e = min(min(f.x, 1.0 - f.x) * 0.25, min(f.y, 1.0 - f.y) * 0.075);
	return vec2(e * 14.0, h21(id));
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vc = COLOR;
}

void fragment() {
	vec3 an = abs(wn);
	vec2 uv = an.y > 0.7 ? wp.xz : (an.x > an.z ? wp.zy : wp.xy);
	uv *= scale;
	vec2 c = brick > 0.5 ? bricks(uv) : rubble(uv * vec2(4.6, 7.4));
	float stone = smoothstep(0.03, 0.13, c.x);
	// bare rock: the joints close to hairline cracks, and the stones run into each other
	stone = mix(smoothstep(0.0, 0.025, c.x), stone, joints);
	// further off a joint is thinner than a pixel: there the wall takes the shade of both together
	vec2 px = fwidth(uv);
	float blur = smoothstep(0.35, 1.3, max(px.x / 0.036, px.y / 0.016) * (brick > 0.5 ? 1.0 : 0.35));
	stone = mix(stone, brick > 0.5 ? 0.72 : 0.80, blur);
	float n = vn(uv * 13.0) * 0.6 + vn(uv * 41.0) * 0.4;
	vec3 base = vc.rgb * tint;
	vec3 col = base * mix(0.86 + 0.25 * c.y, 0.66 + 0.55 * c.y, joints) * (0.85 + 0.3 * n);
	col = mix(col, col * vec3(1.08, 0.98, 0.86), step(0.7, fract(c.y * 7.3)));
	vec3 mortar = base * vec3(0.9, 0.88, 0.8) * 0.55;
	col = mix(mortar, col, stone);
	// moss in the joints first, then over the stones where it is thick
	float moss = clamp(vc.a * moss_k, 0.0, 1.0);
	float mk = smoothstep(0.25, 0.75, moss + (vn(uv * 3.0) - 0.5) * 0.6) * (1.0 - stone * 0.55);
	col = mix(col, vec3(0.1, 0.2, 0.04) * (0.75 + 0.5 * n), mk);
	float wet = rain_amount;
	col *= mix(1.0, 0.72, wet);
	// stones bulge out of the joints: bump from the screen-space slope of that height
	float hgt = stone * 0.012 * (1.0 - blur) + n * 0.002 * (1.0 - blur);
	vec3 dpdx = dFdx(wp);
	vec3 dpdy = dFdy(wp);
	float dhdx = dFdx(hgt);
	float dhdy = dFdy(hgt);
	vec3 r1 = cross(dpdy, wn);
	vec3 r2 = cross(wn, dpdx);
	float det = dot(dpdx, r1);
	vec3 g = sign(det) * (dhdx * r1 + dhdy * r2);
	vec3 nv = abs(det) * wn - g;
	vec3 nrm = dot(nv, nv) > 1e-24 ? normalize(nv) : wn;
	NORMAL = normalize((VIEW_MATRIX * vec4(nrm, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = mix(mix(0.92, 0.85, stone), 0.4, wet * (1.0 - mk * 0.5));
	SPECULAR = 0.4;
}
