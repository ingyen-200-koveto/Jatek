shader_type spatial;
// Player characters. Vertex colour carries painted detail; where its alpha is 1 the surface takes
// the chosen colour (skin, hair, clothes). Cloth patterns are drawn from the UVs.

instance uniform vec3 tint = vec3(1.0);
instance uniform vec3 tint2 = vec3(0.2);
instance uniform float pattern = 0.0;   // 0 plain, 1 check, 2 denim, 3 knit, 4 rubber, 5 skin, 6 hair
instance uniform float wet = 0.0;       // rain darkens and polishes cloth
instance uniform float ahead = 0.0;     // metres: a beard lies over whatever collar there is under it, so it is drawn that much nearer

varying vec4 vcol;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vcol = COLOR;
	vec4 seen = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (ahead > 0.0 && !IN_SHADOW_PASS) {
		seen.xyz *= 1.0 - min(ahead * smoothstep(0.92, 0.98, COLOR.a) / max(length(seen.xyz), 0.01), 0.5);
	}
	POSITION = PROJECTION_MATRIX * seen;
}

void fragment() {
	vec3 base = clamp(vcol.rgb, 0.0, 1.0);
	float seat = step(0.2, vcol.a) * step(vcol.a, 0.4);       // the body's own seat: as if it had the trousers on (CharRig._mark_seat)
	float tinted = max(step(0.5, vcol.a), seat);
	vec3 c = tint;
	float rough = 0.62;
	float spec = 0.4;
	vec2 uv = UV;
	if (pattern > 0.5 && pattern < 1.5) {
		// flannel check: two crossing bands plus thin lines
		vec2 g = uv * vec2(6.0, 9.0);
		float bx = step(0.5, fract(g.x));
		float by = step(0.5, fract(g.y));
		float lines = max(step(0.93, fract(g.x * 2.0 + 0.25)), step(0.93, fract(g.y * 2.0 + 0.25)));
		float m = (bx + by) * 0.5;
		c = mix(tint, tint2, m * 0.85);
		c = mix(c, vec3(0.85, 0.82, 0.7) * tint, lines * 0.35);
		rough = 0.85;
	} else if (pattern > 1.5 && pattern < 2.5) {
		// denim twill
		float tw = vnoise(vec2(uv.x * 90.0 + uv.y * 60.0, uv.y * 300.0));
		c = tint * (0.82 + 0.3 * tw);
		rough = 0.88;
	} else if (pattern > 2.5 && pattern < 3.5) {
		// knit ribs
		float rib = 0.5 + 0.5 * sin(uv.x * 220.0);
		c = tint * (0.78 + 0.3 * rib);
		rough = 0.95;
	} else if (pattern > 3.5 && pattern < 4.5) {
		// rubber / plastic: glossy
		rough = 0.28;
		spec = 0.55;
	} else if (pattern > 4.5 && pattern < 5.5) {
		// skin: soft, a little uneven
		float n = vnoise(uv * vec2(40.0, 30.0));
		c = mix(tint * (0.95 + 0.08 * n), tint2 * 0.8, seat);
		rough = mix(0.55, 0.9, seat);
		spec = 0.35;
	} else if (pattern > 5.5) {
		// hair: fine strands
		float n = vnoise(vec2(uv.x * 160.0, uv.y * 12.0));
		c = tint * (0.75 + 0.45 * n);
		rough = 0.5;
		spec = 0.5;
	}
	vec3 col = mix(base, base * c, tinted);
	col *= mix(1.0, 0.78, wet * tinted * step(pattern, 3.5) * step(0.5, pattern));
	ALBEDO = col;
	ROUGHNESS = max(mix(rough, rough * 0.6, wet), 0.08);
	SPECULAR = spec;
	RIM = 0.35;
	RIM_TINT = 0.6;
	if (pattern > 4.5 && pattern < 5.5) {
		BACKLIGHT = c * 0.18;
	}
}
