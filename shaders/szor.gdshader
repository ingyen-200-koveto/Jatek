shader_type spatial;
// The skin under an animal's coat (see szor.gdshaderinc): dark at the roots where hair stands over it,
// streaked like short fur where the hair is too short or too far away to be drawn, wet where it is bare.
render_mode cull_back;

#include "szor.gdshaderinc"

void vertex() {
	rest = vec3(UV, UV2.x);
	hair = UV2.y;
	NORMAL = ball_side(NORMAL, VERTEX);
	VERTEX = into_ball(VERTEX, 0.0);
}

void fragment() {
	float wet = 1.0 - clamp(COLOR.a, 0.0, 1.0);
	float ear = step(hair, -0.001);
	float over = fade * smoothstep(0.03, 0.22, abs(hair)) * (1.0 - ear * 0.7);
	float px = max(length(dFdx(rest)), length(dFdy(rest))) / cell;
	vec2 s = strand(rest / (cell * 0.8 * exp2(floor(clamp(log2(max(px, 1e-4) * 1.6), 0.0, 5.0)))));
	float streak = 0.80 + 0.42 * s.y - 0.22 * s.x;
	vec3 col = clamp(COLOR.rgb, 0.0, 1.0) * mix(1.0, streak, (1.0 - wet) * smoothstep(3.0, 0.8, px));
	col *= mix(1.0, 0.52, over);
	// (rolled up, what shows between the spines lies in their shade)
	col = mix(col, vec3(0.040, 0.024, 0.014), curl * 0.85);
	ALBEDO = col;
	ROUGHNESS = mix(0.88, 0.36, wet);
	SPECULAR = mix(0.22, 0.45, wet);
	BACKLIGHT = ear > 0.5 ? vec3(0.13, 0.065, 0.045) : col * 0.2;
}
