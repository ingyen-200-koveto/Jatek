shader_type spatial;
// The snail buyer's big fibreglass snail (tools/blender/oriascsiga.py): painted gloss over thin
// shell, with an old bulb inside. The picture's alpha says how much of it comes through the paint,
// vertex alpha how much of that a part lets out (none for his cap and moustache); lit: it is on.

global uniform float rain_amount;

instance uniform float lit = 0.0;
uniform sampler2D col_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D nrm_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 lamp : source_color = vec3(1.0, 0.82, 0.56);
uniform float power = 4.2;

varying vec4 vc;

float hash(float n) { return fract(sin(n) * 43758.5453); }

void vertex() {
	vc = COLOR;
}

void fragment() {
	vec4 c = texture(col_tex, UV);
	// on a sliver thinner than a pixel the vertex colour runs on past the edge: never below black or above white
	vec4 v = clamp(vc, 0.0, 1.0);
	vec3 paint = c.rgb * v.rgb;
	float open = c.a * v.a;
	// a loose contact: now and then the bulb stutters
	float beat = floor(TIME * 11.0);
	float bout = step(0.965, hash(floor(TIME * 0.35)));
	float bad = 1.0 - 0.75 * bout * step(0.62, hash(beat));
	float glim = (1.0 + 0.03 * sin(TIME * 1.7) + 0.02 * sin(TIME * 7.3)) * bad;
	// you see furthest in where you look straight at the wall
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// light that has come through a wall of paint keeps some of its own white
	vec3 through = mix(paint, vec3(dot(paint, vec3(0.30, 0.59, 0.11))), 0.28) * lamp * open;
	ALBEDO = paint;
	EMISSION = through * mix(0.40, 1.0, facing) * lit * power * glim;
	// gloss paint where light comes through, cloth and hair where it never does
	float cloth = 1.0 - smoothstep(0.02, 0.12, max(open, c.a));
	float lum = dot(c.rgb, vec3(0.33));
	ROUGHNESS = mix(mix(0.44, 0.30, lum), 0.92, cloth) * mix(1.0, mix(0.55, 0.80, cloth), rain_amount);
	SPECULAR = mix(0.5, 0.25, cloth);
	NORMAL_MAP = texture(nrm_tex, UV).rgb;
	NORMAL_MAP_DEPTH = 1.0;
}
