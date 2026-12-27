shader_type spatial;
// The water in the cistern: as still as glass, black, with the columns, the arches and the vault standing on
// their heads in it wherever a lamp reaches them. What is mirrored is worked out from the plan of the room
// (scripts/cellar_plan.gd): four walls with a way in and a way out, the kerb round the basin, nine columns with
// their heads, cross vaults over square bays and the arches between those.
// Vertex colour r = how deep it is (1 = 80 cm).
render_mode blend_mix, depth_draw_opaque, cull_disabled, ambient_light_disabled;

global uniform vec4 lamp_pos;
global uniform vec3 lamp_dir;
uniform vec3 at = vec3(0.0);                       // where the cellar's own origin lies
uniform vec4 room = vec4(11.25, -9.75, 23.25, 2.25);        // x0, z0, x1, z1
uniform vec4 basin = vec4(12.5, -8.5, 22.0, 1.0);
uniform float spring = 1.62;
uniform float rise = 1.12;
uniform vec3 lantern = vec3(15.75, 1.75, -5.25);
uniform vec3 lantern_col = vec3(1.0, 0.62, 0.30);

varying vec3 wpos;

float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}

// rings from drops off the vault: a few places, each with its own beat
vec2 drops(vec2 p) {
	vec2 acc = vec2(0.0);
	for (int i = 0; i < 4; i++) {
		float fi = float(i);
		float beat = 3.7 + 1.9 * fi;
		float t = fract(TIME / beat + fi * 0.37) * beat;
		vec2 c = mix(room.xy, room.zw, 0.2 + 0.6 * vec2(hash2(vec2(fi, 4.0)), hash2(vec2(fi, 7.0))));
		vec2 d = p - c;
		float l = length(d) + 1e-4;
		float w = l - t * 0.42;
		acc += d / l * sin(clamp(w * 70.0, -9.42, 9.42)) * exp(-t * 1.3) * smoothstep(0.14, 0.02, abs(w)) / (1.0 + l * 1.5);
	}
	return acc;
}

// how high the vault is over a place, or the arch where one goes across
float vault(vec2 p) {
	vec2 m = mod(p - room.xy, 3.0) - 1.5;
	vec2 u = m / 1.75;
	vec2 h = sqrt(max(1.0 - u * u, 0.0));
	float v = spring + rise * max(h.x, h.y);
	vec2 a = m / 1.32;
	vec2 rib = spring + 0.96 * sqrt(max(1.0 - a * a, 0.0));
	v = min(v, mix(9.0, rib.y, step(1.35, abs(m.x))));
	return min(v, mix(9.0, rib.x, step(1.35, abs(m.y))));
}

vec3 bricks(vec2 uv, float far) {
	float row = floor(uv.y / 0.075);
	float x = uv.x / 0.30 + 0.5 * mod(row, 2.0);
	vec2 e = min(fract(vec2(x, uv.y / 0.075)), 1.0 - fract(vec2(x, uv.y / 0.075))) * vec2(0.30, 0.075);
	float joint = smoothstep(0.012, 0.004, min(e.x, e.y)) * smoothstep(9.0, 3.0, far);
	float id = hash2(vec2(floor(x), row));
	vec3 c = vec3(0.215, 0.080, 0.040) * (0.75 + 0.5 * mix(id, 0.5, smoothstep(4.0, 10.0, far)));
	c = mix(c, vec3(0.15, 0.115, 0.08), joint) * (0.7 + 0.6 * vnoise2(uv * 1.7));
	// whitened where the damp has come through
	return mix(c, vec3(0.27, 0.205, 0.15), 0.18 + 0.5 * smoothstep(0.40, 0.70, vnoise2(uv * 0.9 + 3.0)));
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float deep = COLOR.r;
	vec3 p = wpos - at;
	vec2 q = p.xz;
	vec2 calm = vec2(vnoise2(q * 2.2 + TIME * 0.08), vnoise2(q * 2.2 + 9.0 - TIME * 0.07)) - 0.5;
	vec2 lean = calm * 0.012 + drops(q) * 0.10;
	vec3 n = normalize(vec3(-lean.x, 1.0, -lean.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 v = normalize(wpos - CAMERA_POSITION_WORLD);
	float fres = 0.04 + 0.96 * pow(1.0 - clamp(-dot(n, v), 0.0, 1.0), 4.6);
	vec3 r = reflect(v, n);
	r.y = max(r.y, 0.02);
	// the walls
	vec2 wall = (mix(room.xy, room.zw, step(0.0, r.xz)) - q) / (r.xz + step(abs(r.xz), vec2(1e-4)) * 1e-4);
	float t = min(wall.x, wall.y);
	vec3 hn = wall.x < wall.y ? vec3(-sign(r.x), 0.0, 0.0) : vec3(0.0, 0.0, -sign(r.z));
	int what = 0;
	// the vault: along the look until it is over it, then back to where it met it
	float a = min(max((spring - p.y) / r.y, 0.0), t);
	float b = min((spring + rise - p.y) / r.y, t);
	if (a < t) {
		float s = a;
		float step_ = (b - a) / 14.0;
		for (int i = 0; i < 14; i++) {
			s += step_;
			vec3 h = p + r * s;
			if (h.y > vault(h.xz)) {
				float lo = s - step_;
				float hi = s;
				for (int k = 0; k < 4; k++) {
					float m = 0.5 * (lo + hi);
					h = p + r * m;
					if (h.y > vault(h.xz)) { hi = m; } else { lo = m; }
				}
				t = hi;
				what = 1;
				break;
			}
		}
		if (what == 0 && b < t) {
			t = b;
			what = 1;
		}
	}
	// the kerb and the step under it
	vec2 rim = (mix(basin.xy, basin.zw, step(0.0, r.xz)) - q) / (r.xz + step(abs(r.xz), vec2(1e-4)) * 1e-4);
	float te = min(rim.x, rim.y);
	if (te < t && p.y + r.y * te < 0.04) {
		t = te;
		what = 3;
		hn = rim.x < rim.y ? vec3(-sign(r.x), 0.0, 0.0) : vec3(0.0, 0.0, -sign(r.z));
	}
	// the columns
	float rr = max(dot(r.xz, r.xz), 1e-5);
	for (int i = 0; i < 9; i++) {
		vec2 c = room.xy + 3.0 * vec2(float(i % 3) + 1.0, float(i / 3) + 1.0);
		vec2 o = q - c;
		float k = dot(o, r.xz) / rr;
		float disc = k * k - (dot(o, o) - 0.043) / rr;
		if (disc > 0.0) {
			float s = -k - sqrt(disc);
			if (s > 0.0 && s < t && p.y + r.y * s < spring) {
				t = s;
				what = 2;
				hn = vec3(o + r.xz * s, 0.0).xzy;
			}
		}
		// and their heads
		vec3 lo = (vec3(c.x, spring - 0.10, c.y) - p) / r;
		vec3 half_ = abs(vec3(0.29, 0.10, 0.29) / r);
		vec3 in_ = lo - half_;
		vec3 out_ = lo + half_;
		float ti = max(in_.x, max(in_.y, in_.z));
		if (ti > 0.0 && ti < min(out_.x, min(out_.y, out_.z)) && ti < t) {
			t = ti;
			what = 2;
			hn = -sign(r) * step(vec3(ti), in_);
		}
	}
	vec3 h = p + r * t;
	if (what == 1) {
		vec2 e = vec2(0.05, 0.0);
		hn = vec3(vault(h.xz + e.xy) - vault(h.xz - e.xy), -0.1, vault(h.xz + e.yx) - vault(h.xz - e.yx));
	}
	hn = normalize(hn);
	float far = length(h - p) + length(wpos - CAMERA_POSITION_WORLD);
	vec3 col;
	float foot = smoothstep(0.55, 0.0, h.y + 0.25 * vnoise2(vec2(h.x + h.z, h.y) * 2.3));
	if (what == 2) {
		col = vec3(0.34, 0.29, 0.21) * (0.7 + 0.6 * vnoise2(vec2(atan(hn.x, hn.z) * 2.0, h.y * 5.0)));
		col = mix(col, vec3(0.085, 0.085, 0.045), foot * 0.85);
	} else if (what == 3) {
		col = vec3(0.24, 0.22, 0.155) * (0.5 + 0.8 * vnoise2(vec2(h.x + h.z, 0.0) * 3.1));
	} else if (what == 1) {
		vec2 u = abs(mod(h.xz - room.xy, 3.0) - 1.5);
		col = bricks(u.x < u.y ? vec2(h.z, h.x) : h.xz, far);
	} else {
		col = mix(bricks(vec2(h.x + h.z, h.y), far), vec3(0.085, 0.10, 0.035), foot * 0.7);
		// the ways in and out are dark
		float hole = wall.x < wall.y ? step(r.x, 0.0) * step(abs(h.z + 2.25), 0.77) * step(h.y, 1.75) : step(r.z, 0.0) * step(abs(h.x - 18.75), 0.78) * step(h.y, 1.70);
		col *= 1.0 - 0.95 * hole;
	}
	// lit by our headlamp and by the lantern
	vec3 to = h + at - lamp_pos.xyz;
	float d = length(to) + 1e-4;
	float beam = lamp_pos.w * smoothstep(0.80, 0.93, dot(to / d, normalize(lamp_dir + vec3(0.0, 1e-5, 0.0)))) * max(dot(hn, -to / d), 0.0);
	beam *= pow(d, -0.85) * pow(max(1.0 - pow(d / 21.0, 4.0), 0.0), 2.0);
	vec3 tl = lantern - h;
	float dl = length(tl) + 1e-4;
	float glow = max(dot(hn, tl / dl), 0.0) * pow(max(1.0 - pow(dl / 7.0, 4.0), 0.0), 2.0) / pow(max(dl, 0.3), 1.6);
	vec3 seen = col * (vec3(4.2, 3.95, 3.5) * beam + lantern_col * glow * 1.4 + 0.004);
	// and the lantern itself
	float hit = length(cross(lantern - p, r));
	float before = dot(lantern - p, r);
	if (before > 0.0 && before < t) {
		seen += lantern_col * (smoothstep(0.09, 0.05, hit) * 6.0 + 0.05 / (1.0 + hit * hit * 60.0));
	}
	ALBEDO = vec3(0.010, 0.013, 0.010);
	EMISSION = seen * fres;
	ROUGHNESS = 0.05;
	SPECULAR = 0.5;
	ALPHA = clamp(1.0 - exp(-deep * 9.0) + fres, 0.0, 0.98) * smoothstep(0.0, 0.03, deep);
}
