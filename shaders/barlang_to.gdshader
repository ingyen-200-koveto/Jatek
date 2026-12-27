shader_type spatial;
// The pool in the cave: clear at its edge and black where it is deep, now and then a ring from a drip,
// and the roof and the walls standing upside down in it wherever the headlamp lights them.
// Vertex colour r = how deep it is (1 = 80 cm).
render_mode blend_mix, depth_draw_opaque, cull_disabled, ambient_light_disabled;

global uniform vec4 lamp_pos;
global uniform vec3 lamp_dir;
uniform sampler2D ko_col : source_color, repeat_enable, filter_linear_mipmap;
uniform vec3 hall_c = vec3(-1.0, 0.0, -28.6);
uniform vec2 hall_r = vec2(8.4, 5.4);
uniform float roof = 3.1;
uniform vec2 drops_at = vec2(3.2, -30.2);
uniform vec4 lantern = vec4(0.0);                  // one that hangs over it, and how bright it is
uniform vec3 lantern_col = vec3(1.0, 0.62, 0.30);

varying vec3 wpos;

float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}

// rings from drops off the roof: a few places, each with its own beat
vec2 drops(vec2 p) {
	vec2 acc = vec2(0.0);
	for (int i = 0; i < 4; i++) {
		float fi = float(i);
		float beat = 3.1 + 1.7 * fi;
		float t = fract(TIME / beat + fi * 0.37) * beat;
		vec2 c = drops_at + (vec2(hash2(vec2(fi, 1.0)), hash2(vec2(fi, 2.0))) - 0.5) * 3.0;
		vec2 d = p - c;
		float l = length(d) + 1e-4;
		float w = l - t * 0.42;
		acc += d / l * sin(clamp(w * 70.0, -9.42, 9.42)) * exp(-t * 1.3) * smoothstep(0.14, 0.02, abs(w)) / (1.0 + l * 1.5);
	}
	return acc;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float deep = COLOR.r;
	vec2 q = wpos.xz;
	vec2 calm = vec2(vnoise2(q * 3.0 + TIME * 0.10), vnoise2(q * 3.0 + 9.0 - TIME * 0.09)) - 0.5;
	vec2 lean = calm * 0.012 + drops(q) * 0.10;
	vec3 n = normalize(vec3(-lean.x, 1.0, -lean.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	float fres = 0.02 + 0.98 * pow(1.0 - clamp(-dot(n, v), 0.0, 1.0), 5.0);
	// where the reflected look ends: on the roof, or on the wall
	vec3 r = reflect(v, n);
	r.y = max(r.y, 0.02);
	vec2 o = (wpos.xz - hall_c.xz) / hall_r;
	vec2 d = r.xz / hall_r;
	float a = max(dot(d, d), 1e-5);
	float b = dot(o, d);
	float c = dot(o, o) - 1.0;
	float wall = (-b + sqrt(max(b * b - a * c, 0.0))) / a;
	float t = min(wall, (roof - wpos.y) / r.y);
	vec3 h = wpos + r * t;
	vec3 to = h - lamp_pos.xyz;
	float far = length(to) + 1e-4;
	float beam = lamp_pos.w * smoothstep(0.80, 0.96, dot(to / far, normalize(lamp_dir + vec3(0.0, 1e-5, 0.0))));
	bool side = wall < (roof - wpos.y) / r.y;
	vec3 grain = texture(ko_col, (side ? vec2(h.x + h.z, h.y) : h.xz) * 0.4).rgb;
	// ledges and hollows of the rock, big enough to be told apart upside down
	float lump = side ? vnoise2(vec2((h.x + h.z) * 0.7, h.y * 2.6)) : vnoise2(h.xz * 0.9);
	vec3 rock = grain * vec3(0.62, 0.52, 0.40) * smoothstep(0.15, 0.85, lump);
	vec3 seen = rock * (beam * 1.5 / (1.0 + far * far * 0.045) + 0.002);
	if (lantern.w > 0.0) {
		vec3 tl = lantern.xyz - h;
		float dl = length(tl) + 1e-4;
		seen += rock * lantern_col * lantern.w * pow(max(1.0 - pow(dl / 7.0, 4.0), 0.0), 2.0) / pow(max(dl, 0.4), 1.6);
		// and the lamp itself, standing on its head
		vec3 on = lantern.xyz - wpos;
		float hit = length(cross(on, r));
		if (dot(on, r) > 0.0) {
			seen += lantern_col * lantern.w * (smoothstep(0.10, 0.05, hit) * 14.0 + 0.10 / (1.0 + hit * hit * 60.0));
		}
	}
	ALBEDO = vec3(0.012, 0.016, 0.013);
	EMISSION = seen * fres;
	ROUGHNESS = 0.04;
	SPECULAR = 0.5;
	ALPHA = clamp(1.0 - exp(-deep * 7.0) + fres, 0.0, 0.97) * smoothstep(0.0, 0.03, deep);
}
