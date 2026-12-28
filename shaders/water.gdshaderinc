// Open water: the lake, the marsh, the brooks. Clear enough to see the bottom where it is shallow, and what a lamp
// lights up down there; a mirror for whatever stands round it; ruffled by the wind, by the rain and by whoever wades
// or rows in it. The waves are baked (tools/hullam.py), each running as fast as a wave of its length does.
//   HULL   there is a boat on it: inside the planks there is no water
//   PLAIN  for slow machines: it never looks at the picture behind it, so the bottom is not bent by the waves, and
//          of what stands round it only the sky and a row of trees are mirrored
//   INDOORS  no sky over it and no wind
render_mode cull_disabled, ambient_light_disabled, depth_draw_never;

#include "res://shaders/sky.gdshaderinc"
#include "res://shaders/wind.gdshaderinc"

global uniform float rain_amount;
global uniform float water_now;                 // the clock the rings go by (s)

uniform sampler2DArray hullam : filter_linear_mipmap, repeat_enable;
uniform sampler2D under : filter_linear, repeat_disable, hint_default_white;   // how deep the bottom lies (tools/volgy.py) ...
uniform vec2 org;                               // ... and where that map begins
uniform float flow = 0.0;                       // metres a second along UV.y (0: standing water)
uniform vec3 murk = vec3(0.03, 0.045, 0.035);   // what deep water sends back of the light
uniform vec3 drinks = vec3(1.7, 1.0, 1.15);     // how much of each colour a metre of it swallows
uniform float chop = 1.0;                       // how much the wind gets at it
uniform vec3 skylight = vec3(0.03, 0.035, 0.05);     // the light from all over the sky: set by the world as it changes
uniform float duck = 0.0;                       // duckweed on still water
uniform float banks = 0.13;                     // it mirrors trees that stand this high above the horizon
uniform vec3 bank = vec3(0.03, 0.035, 0.02);    // the colour of those trees in this light

const int RINGS = 24;
uniform vec4 rings[RINGS];                      // x, z, when, how strong: somebody's foot, an oar, a bow

#ifdef HULL
uniform vec4 hull = vec4(0.0);      // where the boat lies: x, z, which way it is turned, how high it rides
uniform vec2 hull_lean = vec2(0.0);     // how much higher it is a metre to its side, and a metre back
uniform vec2 hull_z = vec2(0.0, 0.0);   // its water line runs from here to here (0, 0: no boat) ...
uniform float hull_x[12];           // ... and is this wide there, from the middle to one side
#endif

#ifndef PLAIN
uniform sampler2D seen_col : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D seen_far : hint_depth_texture, filter_nearest, repeat_disable;
#endif

varying vec3 wpos;
varying vec2 along;                 // running water: which way it goes
varying float steep;                // and how steeply it falls

float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}

// the baked waves, p in pictures, t in seconds: their slopes along x and y, and the light they gather below them
vec3 waves(vec2 p, float t) {
	float f = fract(t * 0.25) * 64.0;
	float a = floor(f);
	return (mix(texture(hullam, vec3(p, a)).rgb, texture(hullam, vec3(p, mod(a + 1.0, 64.0))).rgb, f - a) - vec3(0.5, 0.5, 0.0)) * vec3(1.1, 1.1, 4.0);
}

const mat2 TO_L = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
const mat2 TO_R = mat2(vec2(0.88, 0.475), vec2(-0.475, 0.88));

// what the wind makes of it: long lazy ones, a chop, and the fine ripples that dart about in every gust
vec2 blown(vec2 p, float force) {
	vec2 q = vec2(dot(p, WIND_DIR), dot(p, WIND_SIDE));
	vec2 s = waves(TO_R * q / 12.7 + 0.71, TIME * 0.56).xy * TO_R * 0.55 * (0.25 + 0.75 * force);
	s += waves(q / 4.3, TIME * 0.96).xy * 0.85 * force;
	s += waves(TO_L * q / 1.45 + 0.37, TIME * 1.65).xy * TO_L * 0.75 * force * force;
	return WIND_DIR * s.x + WIND_SIDE * s.y;
}

// rings where raindrops land: every place has its own beat, and each time the drop falls beside the last one
vec2 drops(vec2 p, float cell, float beat, float wet) {
	vec2 id = floor(p / cell);
	vec2 f = p / cell - id;
	vec2 acc = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			float t = TIME * beat + hash2(id + o + 3.3) * 13.0;
			float n = floor(t);
			t -= n;
			vec2 k = id + o + fract(n * 0.137) * 91.0;
			if (hash2(k + 9.1) > wet) {
				continue;
			}
			vec2 d = (f - o - vec2(hash2(k), hash2(k + 17.1))) * cell;
			float l = length(d) + 1e-4;
			float w = l - t * cell * 0.85;
			acc += d / l * sin(clamp(w * 120.0, -9.42, 6.28)) * smoothstep(-0.075, -0.01, w) * smoothstep(0.052, 0.0, w) * (1.0 - t) * (1.0 - t);
		}
	}
	return acc;
}

// rings where somebody steps into it: a train of waves that runs out and dies away
vec2 waded(vec2 p) {
	vec2 acc = vec2(0.0);
	for (int i = 0; i < RINGS; i++) {
		float age = water_now - rings[i].z;
		if (rings[i].w <= 0.0 || age < 0.0 || age > 5.0) {
			continue;
		}
		vec2 d = p - rings[i].xy;
		float front = 0.10 + age * 0.46;
		float l2 = dot(d, d);
		if (l2 > (front + 0.12) * (front + 0.12)) {
			continue;
		}
		float l = sqrt(l2) + 1e-4;
		float w = l - front;
		float k = 44.0 - 5.0 * age;
		acc += d / l * sin(w * k) * smoothstep(0.12, -0.03, w) * exp(w * (4.2 - 0.5 * age)) * exp(-age * 0.75) / (1.0 + l * 0.9) * rings[i].w;
	}
	return acc;
}

#ifndef PLAIN
// what is drawn at a place on the screen, in the space of the eye
vec3 behind(vec2 uv, mat4 inv_proj) {
	vec4 q = inv_proj * vec4(uv * 2.0 - 1.0, max(texture(seen_far, uv).r, 1e-7), 1.0);
	return q.xyz / q.w;
}

// what the water mirrors of what is on the screen: along the way the look goes on, until it is behind something
vec4 mirrored(vec3 from, vec3 way, mat4 proj, mat4 inv_proj, int most) {
	float t = 0.08 + 0.012 * -from.z;
	float last = 0.0;
	vec2 uv = vec2(0.0);
	for (int i = 0; i < most; i++) {
		vec3 q = from + way * t;
		if (q.z > -0.05) {
			break;
		}
		vec4 c = proj * vec4(q, 1.0);
		uv = c.xy / c.w * 0.5 + 0.5;
		if (any(lessThan(uv, vec2(0.0))) || any(greaterThan(uv, vec2(1.0)))) {
			break;
		}
		float ahead = behind(uv, inv_proj).z - q.z;
		if (ahead > 0.0 && ahead < 0.22 + t * 0.42) {
			float lo = last;
			float hi = t;
			for (int k = 0; k < 5; k++) {
				float m = 0.5 * (lo + hi);
				q = from + way * m;
				c = proj * vec4(q, 1.0);
				vec2 u = c.xy / c.w * 0.5 + 0.5;
				if (behind(u, inv_proj).z > q.z) {
					hi = m;
					uv = u;
				} else {
					lo = m;
				}
			}
			vec2 e = min(uv, 1.0 - uv);
			return vec4(min(textureLod(seen_col, uv, clamp(t * 0.05, 0.0, 1.2)).rgb, vec3(8.0)), smoothstep(0.0, 0.06, e.x) * smoothstep(0.0, 0.10, e.y));
		}
		last = t;
		t = t * 1.34 + 0.03;
	}
	return vec4(0.0);
}
#endif

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	along = UV2;
	steep = COLOR.r;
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
	vec2 p = wpos.xz;
	vec3 v = wpos - CAMERA_POSITION_WORLD;
	float dist = length(v);
	v /= max(dist, 1e-3);
#ifdef INDOORS
	float wet = 0.0;
#else
	float wet = clamp((rain_amount - 0.35) * 1.54, 0.0, 1.0);
#endif
	float still = 1.0;
	float foam = 0.0;
	// --- how it lies
	vec2 s;
	if (flow > 0.0) {
		// carried along by the stream, and over the stones of its bed waves that stay where they are
		float quick = clamp(0.35 + steep, 0.35, 1.3);
		vec2 q = vec2(UV.y - TIME * flow, UV.x);
		vec3 a = waves(q / 2.3, TIME * 1.35);
		vec3 b = waves(vec2(q.x * 0.55 + UV.y * 0.25, UV.x) / 0.9 + 0.4, TIME * 1.1);
		vec3 c = waves(vec2(UV.y, UV.x) / 1.7 + 0.2, TIME * 0.22);
		vec2 r = (a.xy * 0.62 + b.xy * 0.55 + c.xy * 0.75) * quick;
		s = along * r.x + vec2(-along.y, along.x) * r.y;
		// where it hurries over the stones it is torn into white water
		float torn = vnoise2(vec2(UV.x * 7.0, q.x * 2.2)) * 0.55 + vnoise2(vec2(UV.x * 19.0 + 3.0, q.x * 6.0)) * 0.45;
		foam = smoothstep(0.80 - 0.34 * steep, 0.98 - 0.22 * steep, torn) * smoothstep(0.22, 0.75, steep);
	} else {
#ifdef INDOORS
		float force = 0.10;
#else
		float force = clamp(0.16 + wind_strength * (0.28 + 0.95 * wind_gust(p)), 0.0, 1.35) * chop;
#endif
		s = blown(p, force);
		still = 1.0 - clamp(force, 0.0, 1.0);
	}
	if (wet > 0.0 && dist < 17.0) {
		s += (drops(p, 0.30, 1.15, wet) + drops(p + 3.7, 0.19, 1.6, wet)) * 0.30 * smoothstep(17.0, 6.0, dist);
	}
	if (dist < 45.0) {
		s += waded(p) * 0.62;
	}
	// what of it is finer than a pixel only blurs the mirror
	float rough = 0.07 + 0.06 * (1.0 - still) * smoothstep(4.0, 40.0, dist) + 0.10 * wet * smoothstep(5.0, 20.0, dist);
	vec3 n = normalize(vec3(-s.x, 1.0, -s.y));
	// (no slope is seen that would face away from the eye)
	n = normalize(n - v * max(0.0, 0.04 + dot(n, v)) * 1.2);
	float f = 0.03 + 0.97 * pow(1.0 - clamp(-dot(n, v), 0.0, 1.0), 4.4);
	// --- what one sees through it
	vec3 below;
	vec3 through;
	float deep;
#ifndef PLAIN
	vec3 bent = (VIEW_MATRIX * vec4(n - vec3(0.0, 1.0, 0.0), 0.0)).xyz;
	vec3 at = behind(SCREEN_UV, INV_PROJECTION_MATRIX);
	deep = wpos.y - (INV_VIEW_MATRIX * vec4(at, 1.0)).y;
	float shore = max(deep, 0.0);
	vec4 c2 = PROJECTION_MATRIX * vec4(VERTEX + bent * 0.55 * clamp(deep, 0.0, 0.9), 1.0);
	vec2 uv = c2.xy / c2.w * 0.5 + 0.5;
	vec3 at2 = behind(uv, INV_PROJECTION_MATRIX);
	float deep2 = wpos.y - (INV_VIEW_MATRIX * vec4(at2, 1.0)).y;
	if (deep2 > 0.0 && at2.z < VERTEX.z) {
		deep = deep2;
	} else {
		uv = SCREEN_UV;
	}
	deep = clamp(deep, 0.0, 20.0);
	below = min(textureLod(seen_col, uv, clamp(deep * 1.6, 0.0, 1.6)).rgb, vec3(8.0));
#else
	float shore = texture(under, ((p - org) * 2.0 + 0.5) / vec2(textureSize(under, 0))).r * 0.85 - 0.25;
	deep = max(shore, 0.0) * (1.0 + 2.0 * smoothstep(0.45, 0.6, shore));
	below = vec3(0.0);
#endif
	// (going in, the look is bent towards straight down: never more than half as long again as it is deep)
	float way = deep / sqrt(1.0 - (1.0 - v.y * v.y) * 0.565);
	through = exp(-drinks * (way + 0.7 * deep));
	// --- what it mirrors
	vec3 r = reflect(v, n);
	r.y = max(abs(r.y), 0.006);
	r = normalize(r);
	float shut = 0.0;
	float up_k = 0.0;
	float leaves = 0.0;
#ifdef INDOORS
	vec3 seen = vec3(0.0025, 0.0025, 0.003);
#else
	vec4 cl = clouds(r, true);
	vec3 seen = sky_gradient(r);
	vec3 sd = normalize(sun_dir);
	float sun = max(dot(r, sd), 0.0);
	seen += sun_col * (pow(sun, 6.0) * 0.45 + pow(sun, 64.0) * 1.2) * (1.0 - night);
	float moon = max(dot(r, normalize(moon_dir)), 0.0);
	seen += (vec3(0.92, 0.94, 1.0) * smoothstep(0.9988, 0.9996, moon) * 2.2 + vec3(0.55, 0.62, 0.85) * pow(moon, 90.0) * 0.22) * night;
	seen = mix(seen, cl.rgb, cl.a);
	// the trees on the far side: their crowns stand uneven against the sky
	float az = atan(r.x, r.z);
	float crown = banks * (0.55 + 0.75 * vnoise2(vec2(az * 9.0, 1.7)) + 0.30 * vnoise2(vec2(az * 41.0, 5.1)));
	crown *= mix(1.0, 0.18, smoothstep(0.52, 0.66, vnoise2(vec2(az * 13.0, 8.3))));
	leaves = vnoise2(vec2(az * 60.0, r.y * 70.0)) * 0.6 + vnoise2(vec2(az * 170.0, r.y * 160.0)) * 0.4;
	up_k = clamp(r.y / max(crown, 0.01), 0.0, 1.0);
	shut = smoothstep(crown + 0.035, crown - 0.02, r.y) * (1.0 - 0.75 * smoothstep(0.62, 0.78, leaves) * smoothstep(0.25, 0.9, up_k));
#endif
#ifndef PLAIN
	// where the look goes on to a place on the screen, that is what stands there, or the open sky
	vec3 rv = (VIEW_MATRIX * vec4(r, 0.0)).xyz;
	vec4 m = mirrored(VERTEX, rv, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, f < 0.05 ? 12 : 21);
	vec4 e = PROJECTION_MATRIX * vec4(rv, 0.0);
	if (rv.z < 0.0) {
		vec2 eu = e.xy / e.w * 0.5 + 0.5;
		vec2 rim = min(eu, 1.0 - eu);
		float in_ = smoothstep(0.0, 0.05, min(rim.x, rim.y));
		if (in_ > 0.0 && texture(seen_far, eu).r < 1e-6) {
			shut *= 1.0 - in_;
		}
	}
	seen = mix(seen, bank * mix(0.45, 1.5, up_k) * (0.5 + leaves), shut);
	seen = mix(seen, m.rgb, m.a);
#else
	seen = mix(seen, bank * mix(0.45, 1.5, up_k) * (0.5 + leaves), shut);
#endif
	// --- all of it together
	vec3 body = murk * (0.85 + 0.3 * vnoise2(p * 0.7));
	float edge = smoothstep(0.0, 0.028, shore);
	// along the shore the ripples run up and leave a lace of froth, here more and there none
	if (shore < 0.03 && dist < 12.0) {
		float lap = shore - 0.009 - 0.006 * sin(TIME * 0.9 + vnoise2(p * 0.7) * 9.0);
		float lace = smoothstep(1.05, 2.1, waves(p / 1.1, TIME * 0.35).z * 0.75 + waves(p / 0.47 + 0.3, TIME * 0.3).z * 0.35);
		foam = max(foam, 0.75 * lace * smoothstep(0.009, 0.0, abs(lap)) * smoothstep(0.42, 0.70, vnoise2(p * 1.3 + TIME * 0.02)) * smoothstep(12.0, 5.0, dist));
	}
	foam *= 0.55;
	// duckweed: a green skin in sheltered patches, broken up by open leads of black water
	float weed = 0.0;
	vec3 leaf = vec3(0.0);
	if (duck > 0.0) {
		vec2 dp = p + s * 0.05;
		float c1 = vnoise2(dp * 0.21) * 0.70 + vnoise2(dp * 1.6) * 0.30;
		float grain = vnoise2(dp * 95.0) * 0.6 + vnoise2(dp * 41.0 + 3.0) * 0.4;
		weed = duck * smoothstep(0.50, 0.56, c1 + (grain - 0.5) * 0.16 * smoothstep(9.0, 2.0, dist));
		leaf = mix(vec3(0.075, 0.135, 0.020), vec3(0.19, 0.27, 0.05), grain) * (0.8 + 0.4 * vnoise2(dp * 3.1));
	}
	vec3 own = body * (1.0 - through);
	vec3 front = own * skylight * 2.0 + seen * f;
	front = mix(front, vec3(0.62, 0.64, 0.60) * skylight * 1.6, foam);
	front = mix(front, leaf * skylight * 1.6 + seen * f * 0.12, weed);
#ifndef PLAIN
	EMISSION = front + below * through * (1.0 - f) * (1.0 - foam) * (1.0 - weed);
	ALPHA = edge;
#else
	float cover = 1.0 - (1.0 - f) * dot(through, vec3(0.3, 0.5, 0.2)) * (1.0 - foam) * (1.0 - weed);
	EMISSION = front / max(cover, 0.02);
	ALPHA = edge * cover;
#endif
	ALBEDO = mix(mix(own, vec3(0.55), foam), leaf, weed);
	NORMAL = normalize((VIEW_MATRIX * vec4(mix(n, vec3(0.0, 1.0, 0.0), weed * 0.7), 0.0)).xyz);
	ROUGHNESS = mix(rough, 0.55, weed);
	SPECULAR = (1.0 - weed) * (1.0 - foam);
	METALLIC = 0.0;
}

void light() {
	float nl = dot(NORMAL, LIGHT);
	// what floats in it catches the light of a lamp from wherever it shines, though only a little of it
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (LIGHT_IS_DIRECTIONAL ? max(nl, 0.0) : 0.05 + 0.13 * max(nl, 0.0)) / PI;
	// and the lamp stands in its waves, broken into glints
	vec3 h = normalize(LIGHT + VIEW);
	float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
	float a = ROUGHNESS * ROUGHNESS;
	float d = nh * nh * (a * a - 1.0) + 1.0;
	float back = 0.02 + 0.98 * pow(1.0 - clamp(dot(LIGHT, h), 0.0, 1.0), 5.0);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * min(a * a / (PI * d * d) * back * 0.25, 5.0) * clamp(nl * 6.0, 0.0, 1.0) * (0.15 + 0.85 * SPECULAR_AMOUNT);
}
