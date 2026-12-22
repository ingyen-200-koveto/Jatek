shader_type spatial;
// Grass blades and small herbs. A blade is only a centre line in the mesh: its width comes from
// UV.x (half width in metres, 0 for solid parts such as clover leaves) along TANGENT, and never gets
// thinner than a pixel, so far grass stays soft instead of breaking up into dots.
render_mode world_vertex_coords, cull_disabled;

#include "cover.gdshaderinc"

uniform int layer = 0;        // 0 sward, 1 tussocks, 2 flowering stems, 3 meadow herbs, 4 woodland herbs
uniform vec3 tint : source_color = vec3(1.0);

varying vec3 vcol;
varying float hk;
varying float across;
varying float half_w;
varying float up_h;
varying flat float num;
varying float cam_d;

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(UV2.x, 0.0, UV2.y, 1.0)).xyz;
	vec3 rel = VERTEX - root;
	float id = COLOR.a;
	float k = fract(UV.y) / 0.98;
	float late = floor(UV.y) / 64.0;
	vec4 f = field_at(root.xz);
	vec4 t = tread_at(root.xz);
	vec3 g = ground_at(root.xz);
	root.y = g.x;
	float lush = vnoise(root.xz * 1.1);
	float share = 0.0;
	float s = 1.0;
	if (layer == 0) {
		share = f.r * 1.1 * step(0.2, t.r);
		s = (0.62 + 0.6 * lush) * mix(0.9, 1.25, f.g) * mix(0.65, 1.0, t.r);
	} else if (layer == 1) {
		share = f.r * smoothstep(0.55, 0.85, t.r) * (0.35 + 0.75 * max(smoothstep(0.25, 0.7, vnoise(root.xz * 0.6 + 3.1)), f.g));
		s = (0.8 + 0.35 * lush) * mix(0.62, 1.05, min(1.0, f.g * 1.6));
	} else if (layer == 2) {
		share = f.r * f.g * smoothstep(0.55, 0.85, t.r);
		s = 0.8 + 0.4 * lush;
	} else if (layer == 3) {
		share = f.r * f.a * smoothstep(0.55, 0.85, t.r) * smoothstep(0.3, 0.65, vnoise(root.xz * 0.33 + 11.0)) * 1.1;
		s = 0.85 + 0.3 * lush;
	} else {
		share = f.b * smoothstep(0.3, 0.6, t.r) * smoothstep(0.35, 0.7, vnoise(root.xz * 0.45 + 5.0)) * 1.1;
		s = 0.85 + 0.3 * lush;
	}
	cam_d = distance(root, CAMERA_POSITION_WORLD);
	s *= smoothstep(0.0, 0.09, share - id) * seen(late, cam_d);
	rel *= s;
	// trodden paths stay down, and boots push the grass aside
	vec2 td = t.ba * 2.0 - 1.0;
	rel = lay(rel, td / max(length(td), 0.2), t.g * (0.75 + 0.25 * id));
	vec3 bt = boots(root);
	rel = lay(rel, bt.xy, bt.z * 0.85);
	rel.xz += breeze(root.xz) * rel.y * k * 0.22;
	vec3 side = TANGENT;
	float hw = UV.x * min(1.0, s * 1.4);
	across = 0.0;
	if (UV.x != 0.0) {
		across = sign(UV.x);
		// seen on edge a blade is turned a little towards you
		vec3 toc = CAMERA_POSITION_WORLD - root;
		vec3 right = unit(vec3(toc.z, 0.0, -toc.x), vec3(1.0, 0.0, 0.0));
		side = unit(side + right * (dot(right, side) < 0.0 ? -0.55 : 0.55), side);
		float px = 2.0 * max(cam_d, 0.05) / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
		hw = across * max(abs(hw), px * mix(0.62, 0.85, smoothstep(5.0, 18.0, cam_d))) * step(0.001, s);
	}
	VERTEX = root + rel + side * hw;
	TANGENT = side;
	half_w = abs(hw);
	hk = k;
	up_h = rel.y;
	num = id;
	// last year's straw shows through in dry places
	float dry = smoothstep(0.55, 0.9, vnoise(root.xz * 0.23 + 7.0)) * (layer < 3 ? 0.4 : 0.0);
	vec3 c = COLOR.rgb;
	c = mix(c, dot(c, vec3(0.45, 0.45, 0.1)) * vec3(1.45, 1.12, 0.5), dry);
	c *= mix(vec3(0.86, 0.94, 0.9), vec3(1.14, 1.06, 0.86), vnoise(root.xz * 0.35 + 21.0));
	vcol = c * tint * (0.88 + 0.24 * hash2(root.xz * 37.0));
}

void fragment() {
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 n = unit(NORMAL, up);
	vec3 side = unit(TANGENT, vec3(1.0, 0.0, 0.0));
	bool blade = half_w > 0.00001;
	n = !blade && dot(n, VIEW) < 0.0 ? -n : n;
	float wet = rain_amount;
	// light is lost between the stems: dark at the soil, open at the tips
	float open = blade ? smoothstep(-0.01, 0.06, up_h) * mix(0.55, 1.0, hk) : mix(0.55, 1.0, smoothstep(0.0, 0.035, up_h));
	// far off the single stems melt into one soft green
	float haze = smoothstep(6.0, 20.0, cam_d);
	open = mix(open, 0.82, haze);
	vec3 col = mix(vcol, vec3(0.26, 0.4, 0.09) * tint, blade ? haze * 0.6 : 0.0) * mix(0.26, 1.12, open);
	float rough = mix(0.72, 0.5, wet);
	if (blade) {
		// a blade is a shallow gutter with a pale rib down the middle
		float fine = clamp(1.2 - fwidth(across) * 1.6, 0.0, 1.0);
		n = unit(n + side * across * 0.55 * fine, n);
		col *= 1.0 + fine * (0.22 * smoothstep(0.22, 0.02, abs(across)) - 0.1 * smoothstep(0.55, 1.0, abs(across)));
	}
	n = unit(mix(n, up, blade ? mix(0.5, 0.88, haze) : 0.3), up);
	// beads of rain, close to the eye only
	float near = wet * smoothstep(3.2, 1.2, cam_d);
	if (blade && near > 0.0) {
		float len = 0.15;
		float cell = hk * len / 0.0105;
		float r1 = hash2(vec2(floor(cell), num * 91.7));
		if (r1 < 0.34) {
			float r = mix(0.0009, 0.0019, fract(r1 * 57.3));
			vec2 q = vec2((across - fract(r1 * 131.0) + 0.5) * half_w, (fract(cell) - 0.5) * 0.0105) / r;
			float m = smoothstep(1.0, 0.75, length(q)) * near;
			vec3 along = unit(cross(n, side), up);
			n = unit(mix(n, unit(n + (side * q.x + along * q.y) * 1.1, n), m), n);
			rough = mix(rough, 0.16, m);
			col *= 1.0 + 0.25 * m;
		}
	}
	ALBEDO = col;
	NORMAL = n;
	ROUGHNESS = rough;
	SPECULAR = mix(0.25, 0.42, wet) * (0.35 + 0.65 * open);
	// low sun shines through the blades
	BACKLIGHT = vcol * vec3(1.05, 1.0, 0.6) * open;
	AO = mix(0.45, 1.0, open);
	AO_LIGHT_AFFECT = 0.25;
}
