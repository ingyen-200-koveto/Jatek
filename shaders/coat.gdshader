shader_type spatial;
// The pickers' raincoats, rubber boots and hats. A vertex colour holds two paints: alpha says how much of
// the wearer's own colour there is, rgb what comes on top of it (mud, linings, soles, dark cloth).
// Texture coordinates are metres.

uniform sampler2D col_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float mean = 0.612;           // the texture's own brightness (linear)
uniform float tiles = 7.0;
uniform float rough_mul = 0.72;
uniform float grain = 0.6;            // how much of its unevenness shows
uniform float relief = 0.75;
uniform float soak = 0.0;             // wool and felt darken in the rain, rubber only shines

instance uniform vec3 tint = vec3(1.0);
instance uniform float wet = 0.0;

varying vec4 vc;

void vertex() {
	vc = COLOR;
}

void fragment() {
	vec4 c = texture(col_tex, UV * tiles);
	// the texture is a plain grey: only its unevenness is wanted
	float g = dot(c.rgb, vec3(0.3333)) / mean;
	ALBEDO = (vc.rgb + vc.a * tint) * mix(1.0, g, grain) * (1.0 - soak * wet);
	ROUGHNESS = clamp(mix(c.a * rough_mul, c.a * rough_mul * 0.5, wet), 0.1, 1.0);
	SPECULAR = 0.5;
	NORMAL_MAP = texture(nrm_tex, UV * tiles).rgb;
	NORMAL_MAP_DEPTH = relief;
	RIM = 0.22;
	RIM_TINT = 0.6;
}
