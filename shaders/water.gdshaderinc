// Still or slowly running water at night: dark and glassy, with a soft flowing swell along UV.y,
// rings where raindrops land, and a little murk so the bottom never shows clearly.
// With HULL there is a boat on it: inside the planks there is no water.
render_mode cull_disabled, ambient_light_disabled;

#include "res://shaders/sky.gdshaderinc"

global uniform float rain_amount;
uniform float flow = 0.25;          // metres a second along UV.y (0 for a still pool)
uniform vec3 murk = vec3(0.02, 0.035, 0.03);
uniform vec3 sky = vec3(0.03, 0.035, 0.04);   // what it mirrors: set by the world as the light changes
uniform float duck = 0.0;           // duckweed on still water
uniform float open = 0.0;           // 0 under trees, above 0: out in the open, it mirrors the real sky ...
uniform float banks = 0.13;         // ... over trees that stand this high above the horizon
uniform vec3 bank = vec3(0.03, 0.035, 0.02);  // the colour of those trees in this light

#ifdef HULL
uniform vec4 hull = vec4(0.0);      // where the boat lies: x, z, which way it is turned, how high it rides
uniform vec2 hull_lean = vec2(0.0);     // how much higher it is a metre to its side, and a metre back
uniform vec2 hull_z = vec2(0.0, 0.0);   // its water line runs from here to here (0, 0: no boat) ...
uniform float hull_x[12];           // ... and is this wide there, from the middle to one side
#endif

varying vec3 wpos;

float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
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
			float w = dist - t * 0.18;
			float ring = sin(clamp(w * 160.0, -3.14159, 3.14159)) * smoothstep(0.03, 0.0, abs(w)) * (1.0 - t);
			acc += normalize(d + vec2(1e-4)) * ring;
		}
	}
	return acc;
}

float swell(vec2 p) {
	return vnoise2(p * 1.6) * 0.6 + vnoise2(p * 4.3 + 7.1) * 0.3 + vnoise2(p * 11.0 + 2.3) * 0.1;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
#ifdef HULL
	vec2 hd = wpos.xz - hull.xy;
	vec2 hp = vec2(cos(hull.z) * hd.x - sin(hull.z) * hd.y, sin(hull.z) * hd.x + cos(hull.z) * hd.y);
	if (hp.y > hull_z.x && hp.y < hull_z.y) {
		float hk = (hp.y - hull_z.x) / (hull_z.y - hull_z.x) * 11.0;
		int hi = clamp(int(hk), 0, 10);
		if (abs(hp.x) < mix(hull_x[hi], hull_x[hi + 1], hk - float(hi)) - 1.4 * (hull.w + dot(hp, hull_lean))) {
			discard;
		}
	}
#endif
	// UV.x across, UV.y along the flow, both in metres
	vec2 q = vec2(UV.x, UV.y - TIME * flow);
	float e = 0.03;
	float h0 = swell(q);
	vec2 sl = vec2(swell(q + vec2(e, 0.0)) - h0, swell(q + vec2(0.0, e)) - h0) / e;
	vec2 rip = (ripple(wpos.xz, 0.31, 1.15) + ripple(wpos.xz + 3.7, 0.19, 1.4)) * rain_amount;
	vec3 n = normalize(vec3(-sl.x * 0.05 + rip.x * 0.3, 1.0, -sl.y * 0.05 + rip.y * 0.3));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	// running water drags thin pale streaks of bubbles along with it
	float run = clamp(flow * 4.0, 0.0, 1.0);
	float streak = smoothstep(0.6, 0.9, vnoise2(vec2(UV.x * 5.0, q.y * 0.55))) * smoothstep(0.55, 0.85, vnoise2(vec2(UV.x * 11.0 + 3.0, q.y * 1.3)));
	ALBEDO = murk * (0.85 + 0.3 * vnoise2(wpos.xz * 0.7)) + vec3(0.16, 0.17, 0.16) * streak * run;
	// a dark mirror: it shows the banks and the leaves overhead, and bright bits of sky between
	// them, more of it at a glancing look
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	// looked up with a calmer normal than the one that lights it, so the sky patches swim
	// gently instead of sparkling
	vec3 wv = normalize(wpos - CAMERA_POSITION_WORLD);
	vec3 rv = reflect(wv, normalize(vec3(-sl.x * 0.015, 1.0, -sl.y * 0.015)));
	vec2 sp = rv.xz / max(rv.y, 0.3);
	float gap = smoothstep(0.45, 0.85, vnoise2(sp * 0.45 + wpos.xz * 0.12));
	EMISSION = sky * (0.05 + (0.25 + 0.75 * fres) * gap * 2.4) * (0.8 + 0.4 * h0);
	if (open > 0.0) {
		// how far off the surface is decides how much of the swell is still seen as slopes
		float far = clamp(length(wpos - CAMERA_POSITION_WORLD) / 60.0, 0.0, 1.0);
		vec2 lean = sl * mix(0.030, 0.012, far) + rip * 0.10 * (1.0 - far);
		vec3 up = normalize(vec3(-lean.x, 1.0, -lean.y));
		vec3 r = reflect(wv, up);
		r.y = max(r.y, 0.004);
		r = normalize(r);
		vec4 cl = clouds(r, true);
		vec3 seen = mix(sky_gradient(r), cl.rgb, cl.a);
		vec3 sd = normalize(sun_dir);
		float s = max(dot(r, sd), 0.0);
		seen += sun_col * (pow(s, 6.0) * 0.45 + pow(s, 64.0) * 1.2) * (1.0 - night);
		// the trees on the far side: their crowns stand uneven against the sky
		float az = atan(r.x, r.z);
		float crown = banks * (0.55 + 0.75 * vnoise2(vec2(az * 9.0, 1.7)) + 0.30 * vnoise2(vec2(az * 41.0, 5.1)));
		// here and there they stand apart and the sky comes down to the bank between them
		crown *= mix(1.0, 0.18, smoothstep(0.52, 0.66, vnoise2(vec2(az * 13.0, 8.3))));
		// darkest down by the bank, broken by light between the stems and through the leaves
		float leaves = vnoise2(vec2(az * 60.0, r.y * 70.0)) * 0.6 + vnoise2(vec2(az * 170.0, r.y * 160.0)) * 0.4;
		float up_k = clamp(r.y / max(crown, 0.01), 0.0, 1.0);
		vec3 wood = bank * mix(0.45, 1.5, up_k) * (0.5 + leaves);
		float shut = smoothstep(crown + 0.035, crown - 0.02, r.y) * (1.0 - 0.75 * smoothstep(0.62, 0.78, leaves) * smoothstep(0.25, 0.9, up_k));
		seen = mix(seen, wood, shut);
		float f = 0.02 + 0.98 * pow(1.0 - clamp(dot(up, -wv), 0.0, 1.0), 5.0);
		EMISSION = mix(EMISSION, seen * f, open);
	}
	ROUGHNESS = 0.08;
	// duckweed: a green skin in sheltered patches, broken up by open leads of black water
	float dw = duck * smoothstep(0.5, 0.64, vnoise2(wpos.xz * 0.21) * 0.7 + vnoise2(wpos.xz * 1.6) * 0.3);
	if (dw > 0.0) {
		float speck = vnoise2(wpos.xz * 40.0);
		ALBEDO = mix(ALBEDO, vec3(0.11, 0.19, 0.03) * (0.7 + 0.6 * speck), dw);
		ROUGHNESS = mix(0.08, 0.6, dw);
		EMISSION *= 1.0 - 0.9 * dw;
		NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, dw));
	}
	METALLIC = 0.0;
	SPECULAR = 0.6;
}
