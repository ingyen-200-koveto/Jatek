shader_type spatial;
// The copy of grandad's map we carry: folded many times, and we have scribbled on it where everybody
// is: ourselves, the others, the buyer's van, a bucket the deer dropped.
#include "terkep.gdshaderinc"
uniform vec2 opened = vec2(1.0);
uniform float cols = 4.0;                      // how many panels it folds into
uniform vec2 sheet = vec2(0.50, 0.28);         // metres
uniform vec4 mark[10];                         // where on the drawing (its millimetres), turn, what
uniform vec4 mark_col[10];
uniform int marks = 0;
const vec2 MM = vec2(1700.0, 950.0);
const float ME = 1.0;
const float FRIEND = 2.0;
const float VAN = 3.0;
const float BUCKET = 4.0;
const float GOAL = 5.0;
const float ASK = 6.0;

float h21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 q = p - a;
	vec2 d = b - a;
	return length(q - d * clamp(dot(q, d) / dot(d, d), 0.0, 1.0));
}

float box(vec2 p, vec2 b) {
	vec2 d = abs(p) - b;
	return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

// the pointer: a dart with a notched tail
float dart(vec2 p) {
	p.x = abs(p.x);
	vec2 a = vec2(0.0, -23.0);
	vec2 b = vec2(14.5, 16.0);
	vec2 c = vec2(0.0, 8.5);
	float d = min(seg(p, a, b), seg(p, b, c));
	float s1 = (b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x);
	float s2 = (c.x - b.x) * (p.y - b.y) - (c.y - b.y) * (p.x - b.x);
	return s1 > 0.0 && s2 > 0.0 ? -d : d;
}

void fragment() {
	vec3 c = map_colour(UV, opened);
	vec2 mm = vec2(UV.x, UV.y / map_rows) * MM;
	float px = max(fwidth(mm.x), fwidth(mm.y));
	// the hand that drew the marks shook a little, and the crayon skips over the paper's grain
	vec2 shake = (vec2(vn(mm * 0.10), vn(mm * 0.10 + 40.0)) - 0.5) * 3.4;
	float grain = 0.72 + 0.5 * vn(mm * 0.85);
	for (int i = 0; i < marks; i++) {
		vec2 p = mm - mark[i].xy;
		if (dot(p, p) > 8100.0) {
			continue;
		}
		p = p / 1.35 + shake;
		float what = mark[i].w;
		float turn = mark[i].z;
		vec3 col = mark_col[i].rgb;
		float line = 99.0;                      // distance to a drawn line
		float fill = 99.0;                      // distance to a filled shape
		float wide = 2.3;
		if (what == ME) {
			float cs = cos(turn);
			float sn = sin(turn);
			vec2 q = vec2(cs * p.x + sn * p.y, -sn * p.x + cs * p.y) / 1.2;
			fill = dart(q);
			line = abs(fill);
			float pulse = fract(TIME * 0.55);
			float ring = abs(length(p) - mix(18.0, 54.0, pulse)) - 1.8;
			float r = (1.0 - smoothstep(-px, px, ring)) * (1.0 - pulse) * 0.85;
			c = mix(c, col, r);
		} else if (what == FRIEND) {
			fill = length(p) - 11.5;
			line = abs(fill);
		} else if (what == VAN) {
			// a little van, and the place ringed twice in a hurry
			vec2 q = p + vec2(0.0, 2.0);
			line = min(abs(box(q - vec2(-5.0, 0.0), vec2(16.0, 10.0)) - 1.0), abs(box(q - vec2(17.0, 2.5), vec2(6.0, 7.5)) - 1.0));
			line = min(line, min(abs(length(q - vec2(-12.0, 12.5)) - 4.2), abs(length(q - vec2(12.0, 12.5)) - 4.2)));
			float a = atan(p.y, p.x);
			line = min(line, abs(length(p * vec2(0.86, 1.05)) - 34.0 - 2.4 * sin(a + 0.6)) - 0.3);
			line = min(line, abs(length(p * vec2(0.9, 1.0) + vec2(1.5, -1.0)) - 37.5 - 2.6 * sin(a * 1.0 + 2.9)) - 0.1);
		} else if (what == BUCKET) {
			line = min(seg(p, vec2(-13.0, -13.0), vec2(13.0, 12.0)), seg(p, vec2(12.0, -14.0), vec2(-13.0, 13.0)));
			line = min(line, abs(length(p) - 24.0));
			wide = 2.9;
		} else if (what == GOAL) {
			float a = atan(p.x, -p.y);
			float s = cos(floor(0.5 + a / 1.2566) * 1.2566 - a) * length(p);
			fill = s - 9.5;
			line = abs(fill);
			line = length(p) > 26.0 ? 99.0 : line;
			fill = length(p) > 26.0 ? 99.0 : fill;
		} else if (what == ASK) {
			// something of grandad's must be about here
			vec2 q = p - vec2(0.0, -7.0);
			float a = atan(q.y, q.x);
			line = a > 1.35 && a < 3.3 ? 99.0 : abs(length(q) - 8.5);
			line = min(line, seg(p, vec2(1.8, 1.3), vec2(0.0, 9.5)));
			line = min(line, length(p - vec2(0.0, 17.5)) - 0.9);
			line = min(line, abs(length(p * vec2(0.94, 1.0) - vec2(0.0, 2.0)) - 25.0 - 1.6 * sin(atan(p.y, p.x) + 1.0)) + 0.6);
			wide = 2.9;
		}
		// the paper round a filled mark is rubbed clean first, so it stands out from the drawing
		c = mix(c, vec3(0.86, 0.79, 0.64), (1.0 - smoothstep(4.0, 7.5, fill)) * 0.9);
		float f = (1.0 - smoothstep(-px, px, fill)) * min(grain, 1.0) * 0.92;
		c = mix(c, col, f);
		vec3 ink = fill < 90.0 ? vec3(0.09, 0.055, 0.035) : col;
		float l = (1.0 - smoothstep(wide - px, wide + px, line)) * min(grain + 0.12, 1.0);
		c = mix(c, ink, l * 0.94);
	}
	// where it has been folded a hundred times the paper is rubbed white, and dirty beside it
	vec2 at = vec2(UV.x, UV.y / map_rows);
	float fx = abs(fract(at.x * cols + 0.5) - 0.5) / cols * sheet.x;
	float fy = abs(at.y - 0.5) * sheet.y;
	float edge = min(min(at.x, 1.0 - at.x) * sheet.x, min(at.y, 1.0 - at.y) * sheet.y);
	float inner_x = step(0.02, at.x) * step(at.x, 0.98);
	float worn = max(exp(-fx * fx / 4.0e-7) * inner_x, exp(-fy * fy / 4.0e-7)) * (0.45 + 0.55 * vn(mm * 0.12));
	float dirt = max(exp(-fx / 0.006) * inner_x, exp(-fy / 0.006)) * 0.16 * vn(mm * 0.03);
	c *= 1.0 - dirt;
	c = mix(c, vec3(0.80, 0.75, 0.64), worn * 0.55);
	c = mix(c, vec3(0.62, 0.55, 0.42), exp(-edge / 0.0016) * 0.5);
	ALBEDO = c;
	ROUGHNESS = 0.93;
	SPECULAR = 0.2;
}
