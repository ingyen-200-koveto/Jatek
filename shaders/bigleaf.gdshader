shader_type spatial;
// Leaves with veins: burdock, nettles, ferns. UV runs along the leaf (0 at the stalk, 1 at the tip)
// and across it (-1..1); UV2.x is a number per leaf. Veins, the puckered skin between them, the
// teeth or lobes of the edge, holes eaten by snails and beads of rain are all drawn here.
render_mode cull_disabled;

global uniform float wind_strength;
global uniform float rain_amount;

uniform float sway = 0.035;
uniform vec3 back : source_color = vec3(0.22, 0.3, 0.07);
uniform float veins = 6.5;       // side veins along a leaf
uniform float teeth = 0.0;       // how deep the edge is cut (share of the half width)
uniform float teeth_n = 11.0;    // ...into how many
uniform float round_k = 0.0;     // 0 pointed teeth, 1 round lobes
uniform float eaten = 1.0;       // how much the snails have been at it
uniform float drops = 1.0;

varying vec3 vcol;
varying float cam_d;
varying float leafy;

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
	float k = COLOR.a;
	float t = TIME * (1.0 + wind_strength * 0.8);
	float ph = t * 1.4 + w.x * 0.31 + w.z * 0.27 + UV2.x * 9.0;
	vec3 off = vec3(sin(ph), sin(ph * 1.7 + 1.3) * 0.5, cos(ph * 0.83)) * sway * (0.4 + wind_strength) * k;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(off, 0.0)).xyz;
	cam_d = distance(w, CAMERA_POSITION_WORLD);
	vcol = COLOR.rgb * mix(vec3(0.85, 0.95, 0.9), vec3(1.15, 1.05, 0.85), hash2(vec2(UV2.x, floor(w.x * 0.7) + floor(w.z * 0.7) * 7.0)));
	leafy = step(-1.5, UV.y);
}

// x: how much of a vein is here, y: how high the skin stands
vec2 skin(vec2 q) {
	float a = abs(q.y);
	float rib = smoothstep(0.075, 0.02, a + q.x * 0.03);
	float s = (q.x * 1.12 - a * 0.46 + a * a * 0.12) * veins;
	float d = abs(fract(s) - 0.5);
	float side = smoothstep(0.1, 0.02, d) * smoothstep(1.02, 0.8, a);
	// fine net of cells between the side veins
	vec2 c = vec2(s * 4.0, a * 13.0 + floor(s) * 0.37);
	float net = vnoise(c);
	float v = max(rib, side * 0.75);
	float h = smoothstep(0.02, 0.36, d) * 0.55 + net * 0.3 - rib * 0.6;
	return vec2(v, h);
}

void fragment() {
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 n = unit(NORMAL, up);
	vec3 t = unit(TANGENT, vec3(1.0, 0.0, 0.0));
	vec3 b = unit(cross(n, t), vec3(0.0, 1.0, 0.0));
	float wet = rain_amount;
	vec3 col = vcol;
	float rough = mix(0.62, 0.4, wet);
	float hole = 1.0;
	if (leafy > 0.5) {
		vec2 q = UV;
		float a = abs(q.y);
		// the cut edge; once the teeth are finer than the pixels only their average width is left
		if (teeth > 0.0) {
			float c = q.x * teeth_n;
			float sharp = clamp(1.3 - fwidth(c) * 1.6, 0.0, 1.0);
			float saw = 1.0 - fract(c);
			float lobe = 1.0 - sqrt(abs(sin(3.14159 * c)));
			hole = step(a, 1.0 - teeth * mix(0.42, mix(saw, lobe, round_k), sharp));
		}
		float fine = smoothstep(9.0, 2.0, cam_d);
		if (fine > 0.0) {
			vec2 s = skin(q);
			float hx = skin(q + vec2(0.006, 0.0)).y - s.y;
			float hy = skin(q + vec2(0.0, 0.012)).y - s.y;
			n = unit(n - (t * hx / 0.006 * 0.028 + b * hy / 0.012 * 0.04) * fine, n);
			col = mix(col, vec3(0.24, 0.34, 0.12), s.x * (0.16 + 0.18 * eaten) * fine);
			if (eaten > 0.0) {
				float e = vnoise(q * vec2(6.0, 5.5) + UV2.x * 91.0) * 0.7 + vnoise(q * vec2(15.0, 13.0) + UV2.x * 13.0) * 0.3;
				float bite = 1.0 - (0.18 + 0.05 * fract(UV2.x * 7.31)) * eaten;
				hole *= 1.0 - step(bite, e) * step(s.x, 0.3);
				col = mix(col, vec3(0.2, 0.14, 0.05), smoothstep(bite - 0.05, bite, e) * 0.8);
			}
		}
		col *= 0.86 + 0.24 * vnoise(q * vec2(5.0, 3.0) + UV2.x * 31.0);
		// yellowed and brown at the rim
		float rim = smoothstep(0.82, 1.0, a) * vnoise(q * vec2(9.0, 4.0) + UV2.x * 57.0);
		col = mix(col, vec3(0.24, 0.17, 0.05), rim * 0.7 * eaten);
		if (!FRONT_FACING) {
			// woolly and pale underneath
			col = mix(col, vec3(0.24, 0.29, 0.17), 0.12 + 0.4 * eaten);
			rough = 0.85;
		} else {
			float near = wet * drops * smoothstep(3.0, 1.2, cam_d);
			if (near > 0.0) {
				vec2 g = q * vec2(26.0, 13.0);
				vec2 id = floor(g);
				float r1 = hash2(id + UV2.x * 17.0);
				if (r1 < 0.42) {
					vec2 o = fract(g) - 0.5 - (vec2(fract(r1 * 57.0), fract(r1 * 131.0)) - 0.5) * 0.5;
					float r = mix(0.1, 0.24, fract(r1 * 311.0));
					float m = smoothstep(1.0, 0.8, length(o) / r) * near;
					n = unit(mix(n, unit(n + (t * o.x + b * o.y) / r * 0.9, n), m), n);
					rough = mix(rough, 0.14, m);
					col *= 1.0 + 0.15 * m;
				}
			}
		}
	}
	ALPHA = hole;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = col;
	NORMAL = n;
	ROUGHNESS = rough;
	SPECULAR = mix(0.3, 0.45, wet);
	BACKLIGHT = back * vcol * 3.0;
}
