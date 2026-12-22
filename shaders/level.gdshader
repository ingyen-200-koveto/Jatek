shader_type spatial;
// Leaves of the garden and the snails' tanks (tools/blender/plants.py). UV.x runs along the leaf
// (0 at the stalk, 1 at the tip) plus four for every leaf before it, UV.y across it (-1..1); stalks and
// stems have UV.y below -1.5. Vertex colour is the leaf's, 1 - its alpha how much the wind moves it.
render_mode cull_disabled;

global uniform float wind_strength;
global uniform float rain_amount;

uniform float veins = 6.0;
uniform float outdoor = 1.0;
uniform float puckered = 1.0;    // how blistered the skin is between the veins

varying vec3 vcol;
varying float cam_d;

float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}
vec3 unit(vec3 a, vec3 other) {
	float l = dot(a, a);
	return l > 1e-10 ? a * inversesqrt(l) : other;
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = (1.0 - COLOR.a) * outdoor;
	if (k > 0.001) {
		float ph = TIME * (1.4 + wind_strength) + w.x * 2.1 + w.z * 1.7 + floor(UV.x * 0.25) * 1.3;
		vec3 off = vec3(sin(ph), sin(ph * 1.7 + 1.3) * 0.4, cos(ph * 0.83)) * 0.022 * (0.4 + wind_strength) * k;
		VERTEX += (inverse(MODEL_MATRIX) * vec4(off, 0.0)).xyz;
	}
	cam_d = distance(w, CAMERA_POSITION_WORLD);
	vcol = COLOR.rgb;
}

// x: how much of a vein is here, y: how high the skin stands
vec2 skin(vec2 q, float n) {
	float a = abs(q.y);
	float rib = smoothstep(0.10, 0.02, a + q.x * 0.05);
	float s = (q.x * 1.12 - a * 0.56 + a * a * 0.12) * veins + 0.17 * n + 0.45 * (vnoise(vec2(q.x * 5.0 + n, a * 2.0 + sign(q.y) * 3.0)) - 0.5);
	float d = abs(fract(s) - 0.5);
	float side = smoothstep(0.12, 0.02, d) * smoothstep(1.02, 0.75, a);
	float net = vnoise(vec2(s * 3.0, a * 7.0 + floor(s) * 0.37) + n * 7.0);
	return vec2(max(rib, side * 0.7), smoothstep(0.02, 0.36, d) * 0.55 + net * 0.45 * puckered - rib * 0.5);
}

void fragment() {
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 n = unit(NORMAL, up);
	float wet = rain_amount * outdoor;
	vec3 col = vcol;
	float rough = mix(0.60, 0.38, wet);
	if (UV.y > -1.5) {
		float id = floor(UV.x * 0.25);
		vec2 q = vec2(UV.x - id * 4.0, UV.y);
		float fine = smoothstep(5.0, 1.0, cam_d);
		if (fine > 0.0) {
			vec3 t = unit(TANGENT, vec3(1.0, 0.0, 0.0));
			vec3 b = unit(cross(n, t), vec3(0.0, 1.0, 0.0));
			vec2 s = skin(q, id);
			float hx = skin(q + vec2(0.012, 0.0), id).y - s.y;
			float hy = skin(q + vec2(0.0, 0.024), id).y - s.y;
			n = unit(n - (t * hx / 0.012 * 0.022 + b * hy / 0.024 * 0.040) * fine, n);
			col = mix(col, col * 1.25 + vec3(0.035, 0.045, 0.012), s.x * 0.38 * fine);
		}
		col *= 0.84 + 0.30 * vnoise(q * vec2(4.0, 2.4) + id * 3.7);
		float rim = smoothstep(0.80, 1.0, abs(q.y)) * smoothstep(0.55, 0.9, vnoise(q * vec2(8.0, 3.0) + id * 5.7));
		col = mix(col, vec3(0.25, 0.17, 0.05), rim * 0.5);
		float near = wet * smoothstep(2.6, 1.0, cam_d);
		if (FRONT_FACING && near > 0.0) {
			vec3 t = unit(TANGENT, vec3(1.0, 0.0, 0.0));
			vec3 b = unit(cross(n, t), vec3(0.0, 1.0, 0.0));
			vec2 g = q * vec2(12.0, 6.0);
			vec2 at = floor(g);
			float r1 = hash2(at + id * 17.0);
			if (r1 < 0.45) {
				vec2 o = fract(g) - 0.5 - (vec2(fract(r1 * 57.0), fract(r1 * 131.0)) - 0.5) * 0.5;
				float r = mix(0.10, 0.25, fract(r1 * 311.0));
				float m = smoothstep(1.0, 0.8, length(o) / r) * near;
				n = unit(mix(n, unit(n + (t * o.x + b * o.y) / r * 0.9, n), m), n);
				rough = mix(rough, 0.14, m);
				col *= 1.0 + 0.15 * m;
			}
		}
	}
	ALBEDO = col;
	NORMAL = n;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	BACKLIGHT = vcol * vec3(0.75, 0.85, 0.35);
}
