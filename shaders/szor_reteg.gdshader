shader_type spatial;
// One layer of an animal's coat (see szor.gdshaderinc): `layer` 0 is the skin, 1 the tips of the hair.
render_mode cull_back, alpha_to_coverage;

#include "szor.gdshaderinc"

instance uniform float layer = 0.5;

void vertex() {
	rest = vec3(UV, UV2.x);
	hair = UV2.y;
	float l = hair_len * abs(hair) * fade;
	float h = layer;
	// up from the skin first, then over the way it lies
	vec3 off = NORMAL * h * (1.0 - 0.52 * lay * h) + TANGENT * lay * h * h * 1.05;
	NORMAL = ball_side(NORMAL, VERTEX);
	VERTEX = into_ball(VERTEX + off * l * (1.0 - curl), l * h * 0.3 * curl);
}

void fragment() {
	float h = layer;
	float px = max(length(dFdx(rest)), length(dFdy(rest))) / cell;
	// (hairs thinner than a pixel would only flicker: further off, fewer and thicker ones)
	float c = cell * exp2(floor(clamp(log2(max(px, 1e-4) * 1.35), 0.0, 5.0)));
	vec2 s = strand(rest / c);
	float r = mix(0.76, 0.16, pow(h, 1.3));
	float a = 1.0 - smoothstep(r - 0.09, r + 0.09, s.x);
	// each hair has its own length
	a *= step(h, mix(0.50, 1.02, s.y));
	a *= smoothstep(0.02, 0.05, abs(hair));
	vec3 col = clamp(COLOR.rgb, 0.0, 1.0) * mix(0.50, 1.22, h) * mix(0.88, 1.13, fract(s.y * 5.3));
	ALBEDO = mix(col, vec3(0.055, 0.034, 0.020), curl * 0.8);
	ALPHA = a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALPHA_ANTIALIASING_EDGE = 0.35;
	NORMAL = normalize(NORMAL + (vec3(s.y, fract(s.y * 7.7), fract(s.y * 13.1)) - 0.5) * 0.40);
	ROUGHNESS = 0.78;
	SPECULAR = 0.28;
	BACKLIGHT = col * 0.40;
}
