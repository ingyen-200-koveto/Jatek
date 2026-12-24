shader_type spatial;
// A window pane seen from the street. The model gives 0..1 over the whole window (v down); vertex
// red says what hangs behind it (lace across the lower half, drapes tied to the sides, nothing),
// green is a number for the window; blue marks the church's leaded glass. lit: whether anyone is at home.

global uniform float rain_amount;

instance uniform float lit = 0.0;
uniform vec3 lamp : source_color = vec3(1.0, 0.72, 0.38);
uniform float power = 1.5;

varying vec3 vc;

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vc = COLOR.rgb;
}

void fragment() {
	vec2 p = UV;
	float rn = clamp(vc.g, 0.0, 1.0);
	float side = abs(p.x - 0.5) * 2.0;
	float px = fwidth(p.y) * 1.5 + 0.004;
	// the curtain: how much of it is here, and its folds
	float cloth = 0.0;
	float lace = 1.0;
	float wave = 0.012 * sin(p.x * 63.0 + rn * 9.0);
	if (vc.r < 0.33) {
		cloth = smoothstep(0.44 + wave - px, 0.44 + wave + px, p.y);
		// little crocheted holes, denser towards the hem
		vec2 q = p * vec2(26.0, 34.0);
		q.x += 0.5 * mod(floor(q.y), 2.0);
		float hole = smoothstep(0.34, 0.22, length(fract(q) - 0.5));
		lace = 1.0 - 0.55 * hole * step(0.52, p.y) * smoothstep(0.35, 0.05, fwidth(q.y));
	} else if (vc.r < 0.66) {
		float edge = mix(0.30, 0.78, smoothstep(0.0, 0.60, p.y)) - 0.20 * smoothstep(0.62, 1.0, p.y);
		cloth = smoothstep(edge - 0.02, edge + 0.02, side + wave);
		cloth = max(cloth, smoothstep(0.11 + px, 0.11 - px, p.y + 0.02 * sin(p.x * 40.0)));
	}
	float fold = 0.5 + 0.5 * sin((p.x + 0.012 * sin(p.y * 7.0 + rn * 20.0)) * 70.0 + rn * 6.0);
	float grime = vn(p * vec2(9.0, 12.0) + rn * 31.0);
	// the room behind: brightest under the lamp, a dresser standing dark on one side
	vec2 l = vec2(0.42 + 0.2 * rn, 0.12);
	float room = 0.30 + 0.9 * exp(-dot((p - l) * vec2(1.3, 1.0), (p - l) * vec2(1.3, 1.0)) * 3.2);
	float dx = abs(p.x - (rn > 0.5 ? 0.86 : 0.13));
	room *= 1.0 - 0.55 * smoothstep(0.15, 0.13, dx) * smoothstep(0.38, 0.40, p.y);
	// now and then somebody walks past the lamp
	float t = fract(TIME / 47.0 + rn * 7.31);
	float who = (t * 9.0 - 1.0) * (rn > 0.5 ? 1.0 : -1.0) + (rn > 0.5 ? 0.0 : 1.0);
	vec2 b = p - vec2(who, 0.40 + 0.012 * sin(TIME * 7.0));
	float man = max(smoothstep(0.115, 0.10, length(b * vec2(1.0, 1.25))), smoothstep(0.20, 0.185, abs(b.x)) * smoothstep(0.13, 0.19, b.y - 0.35 * b.x * b.x));
	room *= 1.0 - 0.8 * man;
	vec3 glow = lamp * room * mix(1.0, (0.45 + 0.35 * fold) * lace, cloth);
	glow *= 0.72 + 0.28 * grime;
	vec3 dark = mix(vec3(0.012, 0.014, 0.016), vec3(0.20, 0.20, 0.185) * (0.55 + 0.45 * fold) * lace, cloth * 0.8);
	dark += vec3(0.05, 0.045, 0.035) * smoothstep(0.55, 0.9, grime) * step(0.66, vc.r);
	float shine = 0.0;
	if (vc.b > 0.5) {
		// little lozenges of old glass in lead, a coloured border, no two panes alike
		vec2 q = p * vec2(7.0, 15.0);
		vec2 d = vec2(q.x + q.y, q.x - q.y) * 0.5;
		vec2 c = floor(d);
		vec2 f = abs(fract(d) - 0.5);
		float w = fwidth(d.x) + 0.02;
		float lead = smoothstep(0.455 - w, 0.455 + w * 0.5, max(f.x, f.y)) * smoothstep(0.9, 0.25, w);
		float n = h21(c + rn * 57.0);
		vec3 tone = mix(vec3(1.0, 0.80, 0.46), vec3(0.93, 0.90, 0.62), n);
		tone = mix(tone, vec3(0.62, 0.83, 0.62), step(0.86, n));
		float edge = smoothstep(0.66, 0.70, max(side, abs(p.y - 0.5) * 2.0 * 0.76));
		vec3 rim = n < 0.5 ? vec3(0.90, 0.20, 0.10) : vec3(0.16, 0.36, 0.80);
		tone = mix(tone, rim, edge);
		tone *= 0.62 + 0.55 * h21(c * 1.7 + 3.0);
		glow = tone * (0.35 + 0.75 * exp(-dot(p - vec2(0.5, 0.75), p - vec2(0.5, 0.75)) * 2.2)) * (0.75 + 0.25 * grime) * (1.0 - lead);
		dark = tone * 0.035 * (1.0 - lead) + vec3(0.02) * lead;
		shine = (h21(c + 11.0) - 0.5) * 0.10;
	}
	ALBEDO = dark * (1.0 - 0.6 * lit);
	EMISSION = glow * lit * power;
	ROUGHNESS = mix(0.07, 0.30, smoothstep(0.35, 0.85, grime)) + shine + 0.06 * step(0.5, vc.b);
	SPECULAR = 0.55;
}
