shader_type spatial;
// Prefab panel block facade: panel seams, coloured stripes and lit windows.
uniform vec4 panel_col : source_color = vec4(0.78, 0.74, 0.66, 1.0);
uniform vec4 stripe_col : source_color = vec4(0.76, 0.46, 0.30, 1.0);
uniform float floor_h = 2.9;
uniform float bay_w = 3.6;
uniform float seed = 0.0;
uniform float lit_ratio = 0.5;
varying vec3 wpos;
varying vec3 wnorm;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	if (wnorm.y > 0.5) {
		ALBEDO = vec3(0.88, 0.91, 0.97);
		ROUGHNESS = 0.8;
	} else {
		float u = abs(wnorm.x) > 0.5 ? wpos.z : wpos.x;
		float v = wpos.y;
		vec2 cell = vec2(floor(u / bay_w), floor(v / floor_h));
		vec2 f = vec2(fract(u / bay_w), fract(v / floor_h));
		float seam = step(f.x, 0.012) + step(0.988, f.x) + step(f.y, 0.018);
		vec3 col = panel_col.rgb * (0.9 + 0.1 * hash(cell + seed));
		if (mod(cell.x + seed, 9.0) < 1.0) { col = mix(col, stripe_col.rgb, 0.85); }
		if (v < floor_h * 0.95) { col *= 0.78; }
		col *= 1.0 - seam * 0.4;
		// grime streaks under windows
		col *= 1.0 - 0.08 * smoothstep(0.3, 0.0, f.y) * step(0.25, f.x) * step(f.x, 0.75);
		float rough = 0.92;
		vec3 emi = vec3(0.0);
		bool win = f.x > 0.2 && f.x < 0.8 && f.y > 0.3 && f.y < 0.82 && v > floor_h;
		bool frame = f.x > 0.18 && f.x < 0.82 && f.y > 0.27 && f.y < 0.85 && v > floor_h;
		if (frame && !win) { col = vec3(0.82, 0.80, 0.76); }
		if (win) {
			float h = hash(cell * 1.37 + seed * 3.1);
			float lit = step(1.0 - lit_ratio, h);
			vec3 wc = mix(vec3(1.0, 0.62, 0.32), vec3(1.0, 0.82, 0.55), hash(cell + 7.0));
			if (h > 0.95) { wc = vec3(0.45, 0.62, 1.0) * (0.75 + 0.25 * sin(TIME * 5.0 + h * 40.0)); }
			float curtain = smoothstep(0.35, 0.3, abs(f.x - 0.5)) * step(0.7, hash(cell + 3.3));
			float glass = 0.08 + 0.05 * f.y;
			col = mix(vec3(glass * 0.6, glass * 0.7, glass), wc * 0.5, lit);
			emi = wc * lit * (1.1 + 0.5 * f.y) * (1.0 - curtain * 0.5);
			rough = 0.12;
		}
		if (f.y > 0.26 && f.y < 0.29 && f.x > 0.17 && f.x < 0.83 && v > floor_h) { col = vec3(0.92, 0.95, 1.0); }
		ALBEDO = col;
		ROUGHNESS = rough;
		EMISSION = emi;
	}
}
