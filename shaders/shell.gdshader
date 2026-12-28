shader_type spatial;
// Helix pomatia shell: buff to chestnut, up to five broad brown spiral bands (some snails are nearly
// plain, some dark and boldly striped), coarse irregular growth ridges with paler crests, dark lines
// where growth stopped for a winter, a worn chalky top, and a thickened whitish lip. A thin film of
// rain gives one small sharp highlight; the shell under it stays matt, so the lamp does not wash out
// the colours.
render_mode cull_disabled;

global uniform vec4 lamp_pos;   // the local headlamp: xyz = where, w = 1 when on
global uniform vec3 lamp_dir;
global uniform float rain_amount;

instance uniform vec3 tint = vec3(1.0);
instance uniform float highlight = 0.0;
instance uniform float sense = 0.0;
instance uniform float seed = 0.0;
instance uniform float bands = 0.0;      // colouring: 0 Roman, 1 grove snail (yellow, bold dark bands),
                                         // 2 albino, 3 pond snail, 4 ramshorn, 5 glass snail, 6 golden,
                                         // 7 the glowing snail of the storms, 8 candy stripes, 9 stars and stripes

varying vec3 world_pos;
varying vec3 obj_pos;
varying vec3 obj_n;
varying float obj_scale;
varying flat float sd;                   // this shell's seed (a heap of shells carries it per instance)

float hash(float n) { return fract(sin(n) * 43758.5453); }
float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash(i.x + i.y * 57.0);
	float b = hash(i.x + 1.0 + i.y * 57.0);
	float c = hash(i.x + (i.y + 1.0) * 57.0);
	float d = hash(i.x + 1.0 + (i.y + 1.0) * 57.0);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

const float TURNS = 4.6;                 // of the shell these two are painted on (see MeshLib.SHAPES)

// How far p is outside a five-pointed star of radius 1 (below 0: inside), one point up.
float star(vec2 p) {
	float a = atan(p.x, p.y);
	a = abs(mod(a + 0.6283185, 1.2566371) - 0.6283185);
	vec2 q = length(p) * vec2(cos(a), sin(a));
	// the edge from a point (1, 0) to the notch beside it
	const vec2 notch = 0.45 * vec2(0.8090170, 0.5877853);
	vec2 e = notch - vec2(1.0, 0.0);
	return dot(q - vec2(1.0, 0.0), normalize(vec2(e.y, -e.x)));
}

// bump mapping from a height field without tangents (Mikkelsen 2010), all in view space
vec3 bump(vec3 pos, vec3 n, float h) {
	vec3 dpdx = dFdx(pos);
	vec3 dpdy = dFdy(pos);
	vec3 r1 = cross(dpdy, n);
	vec3 r2 = cross(n, dpdx);
	float det = dot(dpdx, r1);
	vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	vec3 v = abs(det) * n - g;
	float l2 = dot(v, v);
	// a zero vector (degenerate derivatives) would give NaN, which glow spreads into black squares
	return l2 > 1e-24 ? v * inversesqrt(l2) : normalize(n);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	obj_pos = VERTEX;
	obj_n = NORMAL;
	obj_scale = length(MODEL_MATRIX[0].xyz);
	sd = seed + INSTANCE_CUSTOM.x;
}

void fragment() {
	float u = UV.x;            // 0 at the apex, 1 at the aperture (a little over 1 on the rolled lip)
	float v = UV.y;            // round the whorl: 0 the periphery, 0.25 up to the suture, 0.75 the base
	float vv = fract(v + 0.25); // 0 at the base, 0.25 at the periphery, 0.5 at the suture
	float lipk = smoothstep(0.992, 1.003, u);
	// growth ridges: irregular, crowded on the early whorls, coarse on the body whorl
	float g = u * 520.0 + noise1(u * 47.0 + sd * 3.0) * 14.0 + noise1(vv * 5.0 + u * 13.0) * 1.2;
	float fw = fwidth(g);
	float ridge = pow(max(0.5 + 0.5 * sin(g * 6.2831), 0.0), 3.0) * (1.0 - smoothstep(0.15, 0.4, fw));
	ridge *= pow(hash(floor(g) + sd * 13.0), 2.0);   // every growth line its own strength
	float g2 = u * 140.0 + noise1(u * 23.0 + sd) * 6.0;
	// coarse ridges come and go: some growth stops are strong, most are faint
	float coarse = pow(max(0.5 + 0.5 * sin(g2 * 6.2831), 0.0), 2.0) * (1.0 - smoothstep(0.2, 0.5, fwidth(g2))) * smoothstep(0.4, 0.9, u);
	coarse *= smoothstep(0.25, 0.8, noise1(g2 * 0.37 + sd * 7.0));
	ridge *= 0.45 + 0.55 * noise1(g * 0.11 + sd);
	float h = ridge * 0.5 + coarse * 0.65;
	int kind = int(bands + 0.5);
	vec3 col;
	float rough_k = 1.0;
	float metal = 0.0;
	vec3 lip_col = vec3(0.6, 0.49, 0.4);
	vec3 own_light = vec3(0.0);
	if (kind >= 2) {
		if (kind == 2) {
			// albino: creamy white, the bands only a ghost of themselves
			col = vec3(0.74, 0.69, 0.58) * (0.92 + 0.12 * noise1(u * 95.0 + sd * 5.0));
			col *= 0.9 + 0.1 * smoothstep(0.3, 0.0, abs(vv - 0.25));
			lip_col = vec3(0.95, 0.9, 0.84);
		} else if (kind == 3) {
			// pond snail: thin horn-brown, fine growth lines, darker at the tip
			col = mix(vec3(0.3, 0.2, 0.095), vec3(0.19, 0.12, 0.058), noise1(u * 60.0 + sd * 3.0));
			col = mix(col, vec3(0.1, 0.06, 0.034), smoothstep(0.5, 0.0, u));
			h *= 0.45;
			lip_col = vec3(0.3, 0.2, 0.11);
		} else if (kind == 4) {
			// ramshorn: dark chestnut, glossy, with faint spiral lines
			col = vec3(0.3, 0.16, 0.08) * (0.85 + 0.25 * noise1(u * 80.0 + sd));
			col *= 0.94 + 0.08 * sin(vv * 60.0);
			h *= 0.3;
			rough_k = 0.6;
			lip_col = vec3(0.24, 0.12, 0.06);
		} else if (kind == 5) {
			// glass snail: smooth, amber-green and see-through
			col = mix(vec3(0.42, 0.46, 0.2), vec3(0.58, 0.44, 0.18), noise1(u * 20.0 + vv * 3.0 + sd));
			h *= 0.12;
			rough_k = 0.35;
			lip_col = col * 1.1;
		} else if (kind == 7) {
			// the glowing snail: a dark, bottle green shell, and light that runs round and round in its bands
			col = mix(vec3(0.030, 0.075, 0.070), vec3(0.055, 0.105, 0.085), noise1(u * 70.0 + sd * 3.0));
			h *= 0.5;
			rough_k = 0.6;
			lip_col = vec3(0.10, 0.24, 0.20);
			float band = 0.0;
			for (int i = 0; i < 4; i++) {
				float c = 0.085 + float(i) * 0.105 + (hash(sd + float(i)) - 0.5) * 0.02;
				band = max(band, smoothstep(0.036, 0.010, abs(vv - c)) * (0.55 + 0.45 * hash(sd * 1.9 + float(i))));
			}
			// it breaks up into drops along the growth lines
			band *= 0.45 + 0.75 * smoothstep(0.25, 0.8, noise1(u * 150.0 + floor(vv * 9.5) * 13.0 + sd * 5.0));
			float run = 0.62 + 0.38 * sin(u * 24.0 - TIME * 2.6 + sd);
			own_light = vec3(0.16, 1.0, 0.72) * (band * run * 1.9 + 0.030);
			own_light = mix(own_light, vec3(0.40, 1.0, 0.86) * 0.9, lipk * 0.8);
		} else if (kind == 8) {
			// the candy snail: a broad red stripe and a thin one, wound round the whorl like round a candy cane
			float th = u * TURNS * 6.2831853;
			float a = v * 6.2831853;
			float wob = (noise2(vec2(u * 60.0, vv * 6.0) + sd) - 0.5) * 0.10;
			float p = 7.0 * (1.95 * th - a) / 6.2831853 + wob + sd;   // (seven of them: they meet where v starts again)
			float w = clamp(fwidth(p), 0.001, 1.0);
			p = fract(p);
			float broad = smoothstep(0.215 + w, 0.215 - w, abs(p - 0.30));
			float thin = smoothstep(0.035 + w, 0.035 - w, abs(p - 0.77)) * 0.85;
			float red = mix(max(broad, thin), 0.48, smoothstep(0.35, 0.8, w));
			vec3 cream = vec3(0.80, 0.71, 0.58) * (0.92 + 0.14 * noise1(u * 95.0 + sd * 5.0));
			// painted by hand, one would say: it lies thinner here and there along the growth lines
			red *= 0.86 + 0.16 * noise1(g * 0.21 + vv * 4.0);
			col = mix(cream, vec3(0.50, 0.030, 0.034), red);
			col = mix(col, vec3(0.62, 0.36, 0.28), smoothstep(0.15, 0.0, u) * 0.7);
			h *= 0.55;
			rough_k = 0.62;
			lip_col = vec3(0.92, 0.84, 0.74);
		} else if (kind == 9) {
			// the star-spangled snail: stripes that run along the whorl below, and above them the night with its stars
			float th = u * TURNS * 6.2831853;
			float a = (vv - 0.25) * 6.2831853;                         // 0 at the periphery, up towards the suture
			vec3 cream = vec3(0.80, 0.72, 0.59) * (0.90 + 0.16 * noise1(u * 95.0 + sd * 5.0));
			vec3 red = vec3(0.44, 0.032, 0.034);
			vec3 blue = mix(vec3(0.022, 0.046, 0.165), vec3(0.036, 0.075, 0.225), noise1(u * 70.0 + sd * 3.0));
			float s = (a + 1.60) / 0.36 + (noise1(u * 80.0 + sd) - 0.5) * 0.10;     // five stripes up to where the blue begins
			float w = clamp(fwidth(s), 0.001, 1.0);
			float f = abs(fract(s * 0.5) - 0.5) * 2.0;                 // 1 in the middle of a red one, 0 in the middle of a white one
			vec3 low = mix(cream, red, mix(smoothstep(0.5 - w, 0.5 + w, f), 0.5, smoothstep(0.5, 1.0, w)));
			float best = 1.0;
			float px = 0.0;
			for (int i = 0; i < 2; i++) {
				float ar = 0.56 + 0.52 * float(i);                     // two rows of them
				float k = 1.0 + 0.95 * cos(ar);
				float n = i == 0 ? 17.0 : 14.0;                        // so many in a turn
				float x = th * n / 6.2831853 + 0.5 * float(i) + sd;
				float r = i == 0 ? 0.215 : 0.185;
				vec2 q = vec2((fract(x) - 0.5) * 6.2831853 / n * k, a - ar) / r;
				float turn_by = (hash(floor(x) + float(i) * 31.0) - 0.5) * 0.7;
				q = mat2(vec2(cos(turn_by), sin(turn_by)), vec2(-sin(turn_by), cos(turn_by))) * q;
				best = min(best, star(q));
				px = max(px, fwidth(a) / r);
			}
			px = clamp(px, 0.004, 1.0);
			float st = mix(smoothstep(px, -px, best), 0.26, smoothstep(0.35, 0.9, px));
			vec3 up = mix(blue, cream, st);
			float edge = clamp(fwidth(a), 0.002, 0.5);
			col = mix(low, up, smoothstep(0.20 - edge, 0.20 + edge, a));
			col = mix(col, vec3(0.30, 0.28, 0.32), smoothstep(0.13, 0.0, u) * 0.6);
			h *= 0.6;
			rough_k = 0.7;
			lip_col = vec3(0.93, 0.86, 0.76);
		} else {
			// golden: a legend among the pickers
			col = mix(vec3(1.0, 0.74, 0.3), vec3(0.85, 0.52, 0.16), smoothstep(0.1, 0.4, abs(vv - 0.25)) * 0.6);
			col *= 0.9 + 0.15 * noise1(u * 95.0 + sd * 5.0);
			metal = 0.85;
			rough_k = 0.55;
			lip_col = vec3(1.0, 0.86, 0.5);
		}
		col *= 0.95 + 0.08 * ridge;
	} else if (bands < 0.5) {
		float own = hash(sd * 5.3 + 1.0);
		float own2 = hash(sd * 9.1 + 4.0);
		vec3 buff = mix(vec3(0.235, 0.14, 0.062), vec3(0.45, 0.325, 0.175), own);
		vec3 band = mix(vec3(0.075, 0.033, 0.014), vec3(0.15, 0.074, 0.03), own2);
		float sb = 0.0;
		for (int i = 0; i < 5; i++) {
			float c = 0.105 + float(i) * 0.083 + (hash(sd + float(i)) - 0.5) * 0.026;
			float w = 0.024 + 0.022 * hash(sd * 1.7 + float(i));
			sb = max(sb, smoothstep(w, w * 0.4, abs(vv - c)) * (0.45 + 0.55 * hash(sd * 3.1 + float(i))));
		}
		// on some the two bands above the middle have run together
		sb = max(sb, step(0.62, hash(sd * 2.3 + 8.0)) * smoothstep(0.078, 0.05, abs(vv - 0.312)) * 0.8);
		sb *= mix(1.0, 0.4, smoothstep(0.55, 1.0, own));
		// bands break up along the growth lines, as they do on real shells
		sb *= 0.62 + 0.5 * noise1(g * 0.15 + vv * 3.0);
		col = mix(buff, band, clamp(sb, 0.0, 0.92));
		// paler towards the base
		col = mix(col, buff * 1.25, 0.45 * smoothstep(0.09, 0.0, vv) + 0.45 * smoothstep(0.75, 1.0, vv));
		// darker and lighter streaks across the whorl, and a dark line where growth stopped for a winter
		col *= 0.76 + 0.44 * noise1(u * 95.0 + sd * 5.0);
		float stop = smoothstep(0.72, 0.92, noise1(u * 41.0 + sd * 11.0)) * smoothstep(0.3, 0.6, u);
		col = mix(col, band * 0.8, stop * 0.55);
		// the old whorls: the skin has worn off in patches and the chalk shows
		float worn = smoothstep(0.5, 0.8, noise2(vec2(u * 26.0, vv * 11.0) + sd * 3.0)) * smoothstep(0.85, 0.45, u);
		col = mix(col, vec3(0.5, 0.42, 0.32), worn * 0.55);
		col = mix(col, vec3(0.34, 0.18, 0.095), smoothstep(0.16, 0.0, u) * 0.7);
		// ridge crests paler, troughs darker
		col *= 0.9 + 0.14 * ridge + 0.26 * coarse;
		col *= mix(0.88, 1.1, noise2(vec2(u * 40.0, vv * 12.0) + sd));
	} else {
		vec3 yellow = mix(vec3(0.6, 0.42, 0.095), vec3(0.58, 0.3, 0.2), step(0.6, hash(sd * 7.3)));
		float b = 0.0;
		for (int i = 0; i < 5; i++) {
			float c = 0.1 + float(i) * 0.075;
			b = max(b, smoothstep(0.022, 0.008, abs(vv - c)) * step(0.3, hash(sd + float(i) * 3.7)));
		}
		col = mix(yellow * (0.9 + 0.2 * noise1(u * 70.0 + sd)), vec3(0.085, 0.038, 0.02), b);
		col = mix(col, vec3(0.1, 0.05, 0.03), smoothstep(0.975, 0.995, u));
		h *= 0.35;   // grove snails are smooth and shiny
	}
	col *= tint;
	vec3 n = NORMAL;
	if (!FRONT_FACING) {
		// inside the mouth: dark, brownish pink nacre
		col = vec3(0.36, 0.24, 0.2);
		n = -n;
	}
	// the thickened lip: whitish with a faint pink flush (dark brown on a grove snail)
	col = mix(col, kind == 1 ? vec3(0.1, 0.05, 0.03) : lip_col, lipk);
	h *= 1.0 - lipk;
	// ridges seen edge-on would turn into dark stripes: flatten the bump at grazing angles
	h *= mix(0.25, 1.0, smoothstep(0.15, 0.6, abs(dot(n, VIEW))));
	NORMAL = bump(VERTEX, n, h * 0.0062 * obj_scale);
	ALBEDO = col;
	ROUGHNESS = (mix(0.66, 0.5, ridge) - lipk * 0.1) * rough_k;
	METALLIC = metal;
	if (kind == 5) {
		BACKLIGHT = col * 0.6;
	}
	SPECULAR = 0.3;
	CLEARCOAT = 0.25 + 0.3 * rain_amount;
	CLEARCOAT_ROUGHNESS = 0.15;
	EMISSION = vec3(1.0, 0.85, 0.5) * highlight * 0.35 + vec3(0.32, 0.95, 0.82) * sense * (0.5 + 0.15 * sin(TIME * 3.0));
	EMISSION += own_light * (FRONT_FACING ? 1.0 : 0.35);
	// a wet shell flashes back at the headlamp: this is how pickers spot them at night
	vec3 tl = world_pos - lamp_pos.xyz;
	float dl = max(length(tl), 0.001);
	float cone = smoothstep(0.8, 0.9, dot(tl / dl, lamp_dir));
	float lit = cone * lamp_pos.w * (FRONT_FACING ? 1.0 : 0.0);
	// the whole shell brightens from a few metres off; closer in the lamp itself lights it enough,
	// and the glow on top would bleach the bands out of a shell you are about to pick
	float reach = smoothstep(1.3, 3.6, dl) * (1.0 - smoothstep(8.0, 14.0, dl));
	float facing = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION += vec3(1.0, 0.9, 0.72) * (col * 3.4 + 0.012) * lit * reach * facing;

	// Rain beads on the shell. Each bead is a little dome of water, and the lamp sits right next to
	// the eye, so every bead throws back one hot point of light: the spot on the dome whose normal
	// points half way between the lamp and the eye. Step sideways and the points slide over the
	// beads and some of them wink out, which is the glitter that gives a snail away in the grass.
	vec3 q = obj_pos * 10.0 + vec3(sd * 1.31, sd * 0.77, sd * 2.03);
	vec3 ci = floor(q);
	vec3 f = q - ci - 0.5;
	float hh = hash(dot(ci, vec3(1.0, 57.0, 113.0)) + sd * 7.0);
	vec3 jit = (vec3(hash(hh * 17.1 + 1.0), hash(hh * 31.7 + 2.0), hash(hh * 47.3 + 3.0)) - 0.5) * 0.4;
	// only some cells hold a bead: a handful of glints on a shell, not glitter
	float rad = mix(0.15, 0.3, hash(hh * 71.9 + 4.0)) * step(0.84, hash(hh * 5.3 + 9.0));
	// every normalize is guarded: one NaN here would come out of the glow pass as a black square
	vec3 lv = (VIEW_MATRIX * vec4(lamp_pos.xyz, 1.0)).xyz - VERTEX;
	lv *= inversesqrt(max(dot(lv, lv), 1e-12));
	vec3 hv = lv + VIEW;
	hv = dot(hv, hv) > 1e-8 ? hv * inversesqrt(dot(hv, hv)) : VIEW;
	vec3 hw = (INV_VIEW_MATRIX * vec4(hv, 0.0)).xyz;
	vec3 ho = transpose(mat3(MODEL_MATRIX)) * hw;
	ho *= inversesqrt(max(dot(ho, ho), 1e-20));
	vec3 on = obj_n * inversesqrt(max(dot(obj_n, obj_n), 1e-12));
	vec3 hot = jit + (ho - on * dot(ho, on)) * rad * 0.75;
	float px = max(length(fwidth(q)) * 0.5, 1e-4);   // bead-grid cells per pixel
	// the hot point is tiny, but it is the lamp's own image and far brighter than anything around
	// it, so it always shows as at least a pixel, the way a real glint does
	float core = max(rad * 0.28, px * 0.9);
	float spot = smoothstep(core + px * 0.5, max(core - px * 0.5, 0.0), length(f - hot));
	spot *= step(0.001, rad) * smoothstep(rad + px, rad - px, length(f - jit));
	float wink = smoothstep(0.35, 0.8, noise1(dot(hw, vec3(23.0, 17.0, 29.0)) + hh * 40.0));
	float beads = smoothstep(0.55, 1.0, dl) * (1.0 - smoothstep(12.0, 18.0, dl));
	float wet = 0.45 + 0.55 * clamp(rain_amount, 0.0, 1.0);
	float bright = mix(6.0, 9.0, smoothstep(2.0, 8.0, dl));
	vec3 glint = vec3(1.0, 0.95, 0.86) * spot * (0.15 + 0.85 * wink) * bright * beads * wet * lit
		* smoothstep(0.05, 0.35, dot(NORMAL, VIEW));
	// picked, not multiplied: with the lamp off, 0 times anything odd must still be 0
	EMISSION += lit > 0.0 ? glint : vec3(0.0);
}
