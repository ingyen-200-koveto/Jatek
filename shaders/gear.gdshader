shader_type spatial;
// The pickers' gear from tools/blender/gear.py: wood, wicker, plastic, steel, sackcloth. Vertex colour
// is the paint or dye with its dirt and shadows; its alpha says how whole the paint is, and where
// that drops the bare wood or metal comes through in crisp flakes. Texture coordinates are metres,
// u along the grain.

global uniform float rain_amount;

uniform sampler2D col_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wear_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float tiles = 5.0;
uniform float wear_tiles = 5.0;          // how many times a metre the pattern of the flaking repeats
uniform float rough_mul = 1.0;
uniform float metal = 0.0;
uniform float bump = 1.0;
uniform float shine = 0.5;
uniform vec3 bare : source_color = vec3(0.5, 0.42, 0.32);
uniform float bare_metal = 0.0;
uniform float bare_rough = 0.85;
uniform float outdoor = 1.0;

varying vec4 vc;

void vertex() {
	vc = COLOR;
}

void fragment() {
	// on a sliver thinner than a pixel the vertex colour runs on past the edge: never below black or above white
	vec4 v = clamp(vc, 0.0, 1.0);
	vec2 uv = UV * tiles;
	vec4 c = texture(col_tex, uv);
	float w = texture(wear_tex, UV * wear_tiles).r;
	float k = (1.0 - v.a) + (w - 0.5) * 0.96;
	float e = clamp(fwidth(k), 0.015, 0.25);
	float gone = smoothstep(0.5 - e, 0.5 + e, k) * step(0.004, 1.0 - v.a);
	// the paint curls up dark along its broken edge
	float lip = smoothstep(0.38, 0.5, k) * (1.0 - gone) * step(0.004, 1.0 - v.a);
	vec3 col = c.rgb * tint * v.rgb * (1.0 - 0.3 * lip);
	vec3 under = bare * (0.55 + 0.9 * dot(c.rgb, vec3(0.33)));
	float rough = c.a * rough_mul;
	float wet = rain_amount * outdoor;
	float m = mix(metal, bare_metal, gone);
	col = mix(col, under, gone);
	col *= mix(1.0, 0.8, wet * (1.0 - m));
	rough = mix(rough, bare_rough, gone);
	ALBEDO = col;
	METALLIC = m;
	ROUGHNESS = clamp(mix(rough, rough * 0.6, wet), 0.08, 1.0);
	SPECULAR = shine;
	NORMAL_MAP = texture(nrm_tex, uv).rgb;
	NORMAL_MAP_DEPTH = bump;
}
