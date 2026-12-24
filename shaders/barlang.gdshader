shader_type spatial;
// Bare rock and dripstone in the cave: the painted colour with the grain of stone laid over it from three
// sides. Colour alpha says how wet and smooth it is: there it shines, and the lamp picks out crystals.

uniform sampler2D ko_col : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D ko_nrm : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);

varying vec3 wp;
varying vec3 wn;

float h31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

vec3 bump(vec2 uv) {
	vec3 a = texture(ko_nrm, uv).xyz * 2.0 - 1.0;
	vec3 b = texture(ko_nrm, uv * 3.7 + 0.31).xyz * 2.0 - 1.0;
	return vec3(a.xy + b.xy * 0.7, 1.0);
}

void fragment() {
	vec3 n = dot(wn, wn) > 1e-8 ? normalize(wn) : vec3(0.0, 1.0, 0.0);
	vec3 w = pow(abs(n), vec3(5.0));
	w /= w.x + w.y + w.z + 1e-5;
	vec2 ux = wp.zy * 0.55;
	vec2 uy = wp.xz * 0.55;
	vec2 uz = wp.xy * 0.55;
	vec3 tex = texture(ko_col, ux).rgb * w.x + texture(ko_col, uy).rgb * w.y + texture(ko_col, uz).rgb * w.z;
	vec3 fine = texture(ko_col, ux * 4.3).rgb * w.x + texture(ko_col, uy * 4.3).rgb * w.y + texture(ko_col, uz * 4.3).rgb * w.z;
	float g = dot(tex, vec3(0.33)) * 1.75 * mix(1.0, dot(fine, vec3(0.33)) * 1.75, 0.6);
	float wet = clamp(COLOR.a, 0.0, 1.0);
	float strength = mix(1.15, 0.45, wet);
	vec3 bx = bump(ux) * vec3(strength, strength, 1.0);
	vec3 by = bump(uy) * vec3(strength, strength, 1.0);
	vec3 bz = bump(uz) * vec3(strength, strength, 1.0);
	// each side's bumps, tilted off the surface's own direction
	vec3 d = vec3(0.0, bx.y, bx.x) * w.x + vec3(by.x, 0.0, by.y) * w.y + vec3(bz.x, bz.y, 0.0) * w.z;
	n = normalize(n + d * 0.75);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 col = clamp(COLOR.rgb, 0.0, 1.0) * tint * mix(g, 1.0, wet * 0.35) * mix(1.0, 0.82, wet);
	ALBEDO = col;
	ROUGHNESS = mix(0.92, 0.30, wet * smoothstep(0.35, 0.75, g + wet * 0.35));
	SPECULAR = mix(0.25, 0.60, wet);
	// calcite: here and there a crystal turned just so
	vec3 cell = floor(wp * 210.0);
	float r = h31(cell);
	float near = smoothstep(7.0, 2.0, length(VERTEX));
	if (r > 0.9965 && near > 0.0) {
		vec3 tilt = vec3(h31(cell + 7.1), h31(cell + 3.7), h31(cell + 9.3)) - 0.5;
		NORMAL = normalize(NORMAL + tilt * 1.5 * near);
		ROUGHNESS = mix(ROUGHNESS, 0.12, near * wet);
		SPECULAR = mix(SPECULAR, 1.0, near * wet);
	}
}
