shader_type spatial;
// An animal's eye. COLOR says where on the eyeball a point is (0..1 for -1..1): r = towards where it
// looks, g = up, b = across. A big dark pupil, an iris the light brightens from inside at the bottom, a
// black edge, and every lamp mirrored as a round window, so that the eye looks alive.
uniform vec3 iris : source_color = vec3(0.30, 0.16, 0.07);
uniform float pupil = 0.60;
uniform float level = 0.0;             // 1: the pupil lies level, like a deer's
uniform float blink = 0.0;             // 1: the lid is down
uniform float shine = 0.0;             // a lamp shining into it comes back out of the pupil
uniform vec3 lid : source_color = vec3(0.25, 0.18, 0.13);

varying vec3 d;

void vertex() {
	d = COLOR.rgb * 2.0 - 1.0;
}

void fragment() {
	vec3 n = d / max(length(d), 1e-4);
	float r = n.x > 0.0 ? length(vec2(n.y * mix(1.0, 1.35, level), n.z * mix(1.0, 0.80, level))) : 1.0;
	float p = 1.0 - smoothstep(pupil - 0.07, pupil + 0.05, r);
	vec3 col = iris * (0.35 + 1.1 * smoothstep(0.35, -0.75, n.y));
	col = mix(col, vec3(0.003), p);
	col *= 1.0 - 0.9 * smoothstep(0.80, 0.97, r);
	float shut = smoothstep(0.0, 0.05, n.y - mix(1.1, -1.1, blink));
	ALBEDO = mix(col, lid, shut);
	ROUGHNESS = mix(0.08, 0.8, shut);
	SPECULAR = mix(0.55, 0.2, shut);
	EMISSION = vec3(0.72, 1.0, 0.55) * shine * 7.0 * (0.15 + 0.85 * p) * (1.0 - shut);
}

void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += nl * ATTENUATION * LIGHT_COLOR / PI;
	float m = dot(reflect(-LIGHT, NORMAL), VIEW);
	SPECULAR_LIGHT += smoothstep(0.945, 0.968, m) * step(ROUGHNESS, 0.3) * ATTENUATION * LIGHT_COLOR * 0.22;
}
