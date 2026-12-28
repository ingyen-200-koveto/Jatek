shader_type spatial;
// Feathers (toll), each a small strip of its own made by tools/blender/szalonka.py. UV: across and along it
// (0 the quill .. 1 the tip); UV2.x: what kind it is, UV2.y: a number of its own; COLOR: what it is
// painted. The mask cuts the round tip and its frayed edge out of the strip, the patterns are drawn here
// so that they stay sharp from close by and go quiet far away.
render_mode cull_disabled;

const vec3 BLACK = vec3(0.0105, 0.0075, 0.0060);
const vec3 RUST = vec3(0.225, 0.086, 0.032);
const vec3 BUFF = vec3(0.440, 0.250, 0.118);
const vec3 GREY = vec3(0.330, 0.292, 0.240);

uniform float seen = 1.0;              // below 1 it is still coming (or already gone): thinner and thinner

varying flat vec2 what;

float h11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	return fract(p * (p + p));
}

void vertex() {
	what = UV2;
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	float t = UV.y;
	float ax = abs(x);
	int kind = int(what.x);
	float own = what.y;
	bool quill = kind == 4 || kind == 5;            // a flight feather: long, with nearly level sides
	float px = max(fwidth(UV.x), fwidth(UV.y));
	float fine = 1.0 - smoothstep(0.012, 0.045, px);
	float mid = 1.0 - smoothstep(0.05, 0.16, px);
	// the barbs run out from the shaft and forward to the tip
	float b = t * (quill ? 58.0 : 26.0) - ax * (quill ? 5.0 : 7.0) + own * 7.0;
	float tuft = h11(floor(b * 0.5) + (x > 0.0 ? 40.0 : 0.0) + floor(own * 97.0));
	// --- its outline
	float wide = quill ? min(1.0, 0.72 + 2.2 * t) : mix(0.42, 1.0, smoothstep(0.0, 0.52, t));
	float top = quill ? 0.86 : 0.56;
	float r = clamp((t - top) / (1.0 - top), 0.0, 1.0);
	wide *= sqrt(max(0.0, 1.0 - r * r));
	float frayed = (kind == 7 ? 0.30 : quill ? 0.05 : 0.16) * mix(0.4, 1.0, fine);
	float edge = wide * (1.0 - frayed * tuft) - ax;
	if (edge < (1.0 - seen) * 1.2) {
		discard;
	}
	// --- its colour
	vec3 col = COLOR.rgb;
	float wave = sin((t * 3.1 + own) * TAU + ax * 2.2 + sin(x * 5.0 + own * 40.0) * 0.55);
	if (kind == 1) {                                 // the back: black hearts, rusty bars, a grey fringe
		float bars = smoothstep(0.35, 0.75, wave) * smoothstep(0.15, 0.4, t);
		vec3 c = mix(BLACK, RUST * (0.75 + 0.6 * own), bars * 0.85);
		c = mix(c, mix(GREY, BUFF, own), smoothstep(0.30, 0.10, edge) * smoothstep(0.55, 0.85, t) * step(0.0, x * (own - 0.5) + 0.25));
		col = mix(col, c, mix(0.55, 1.0, mid));
	} else if (kind == 2) {                          // the stripe down the shoulder: silver, a black heart
		float heart = smoothstep(0.42, 0.16, ax + 0.45 * t);
		float worm = smoothstep(0.55, 0.85, sin((t * 9.0 + own) * TAU + x * 4.0)) * 0.35;
		col = mix(col * (1.0 - worm * mid), BLACK * 1.6, heart * mix(0.35, 1.0, mid));
	} else if (kind == 3) {                          // the wing's coverts: brown, wavy dark bars, buff at the tip
		float bars = smoothstep(0.1, 0.65, wave);
		vec3 c = mix(col * 1.25, BLACK * 2.2, bars * 0.80);
		c = mix(c, BUFF * 0.95, smoothstep(0.26, 0.08, edge) * smoothstep(0.66, 0.90, t) * 0.8);
		c = mix(c, RUST * 1.1, smoothstep(0.7, 0.95, sin((t * 6.2 + own * 3.0) * TAU)) * step(0.4, ax) * 0.6);
		col = mix(col * 0.72, c, mix(0.30, 1.0, mid));
	} else if (kind == 4) {                          // flight feathers: dusky, rusty notches along the outer edge
		float notch = smoothstep(0.35, 0.75, sin((t * 7.5 + own * 0.6) * TAU)) * smoothstep(0.30, 0.65, x);
		col = mix(col, RUST * 0.95, notch * 0.75 * mid);
		col = mix(col, GREY, smoothstep(0.10, 0.02, edge) * 0.7 * mid);
		col *= mix(1.12, 0.50, smoothstep(-0.55, 0.45, x));     // (there the next one lies over it)
	} else if (kind == 5) {                          // the tail: black, tipped with silver
		float tip = smoothstep(0.855, 0.885, t + 0.02 * ax);
		float saw = smoothstep(0.55, 0.8, sin((t * 8.0 + own) * TAU)) * smoothstep(0.55, 0.85, ax);
		col = mix(col, RUST * 0.8, saw * 0.7 * mid * (1.0 - tip));
		col = mix(col, FRONT_FACING ? vec3(0.34, 0.30, 0.25) : vec3(0.72, 0.70, 0.66), tip);
	} else if (kind == 0 || kind == 7) {             // plain, a little paler along the edge
		col = mix(col, col * 1.30 + 0.02, smoothstep(0.24, 0.05, edge) * smoothstep(0.5, 0.85, t) * 0.55 * mid);
	}
	// the barbs themselves, and the shaft
	float hair = h11(floor(b) + (x > 0.0 ? 11.0 : 0.0) + floor(own * 53.0)) - 0.5;
	col *= 1.0 + hair * (quill || kind == 0 ? 0.16 : 0.28) * fine;
	float shaft = smoothstep(quill ? 0.075 : 0.060, 0.02, abs(ax)) * (quill ? 1.0 : smoothstep(0.95, 0.5, t));
	col = mix(col, quill ? col * 0.45 : col * (kind == 0 ? 0.86 : 0.72), shaft * 0.7 * fine);
	// where the feather in front lies on it, it is dark
	col *= mix(quill ? 0.62 : (kind == 0 ? 0.55 : 0.42), 1.0, smoothstep(quill ? 0.0 : 0.16, quill ? 0.45 : 0.62, t));
	ALBEDO = clamp(col, 0.0, 1.0);
	NORMAL = normalize(NORMAL * (FRONT_FACING ? 1.0 : 1.0));
	ROUGHNESS = 0.72;
	SPECULAR = 0.28;
	BACKLIGHT = col * (quill ? 0.30 : 0.12);
}
