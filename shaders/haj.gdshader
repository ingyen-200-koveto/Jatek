shader_type spatial;
// Combed hair (tools/blender/hajak.py). UV.x runs along the strands, UV.y across them, in metres. A vertex
// colour's alpha is how much of the hair's own colour there is (its shade), its rgb what is added to that.

uniform sampler2D nrm_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

instance uniform vec3 tint = vec3(1.0);
instance uniform float wet = 0.0;

varying vec4 vc;

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(41.7, 289.3))) * 43758.5453);
}

float strands(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	vc = COLOR;
}

void fragment() {
	float w = fwidth(UV.y);
	float fine = strands(vec2(UV.x * 14.0, UV.y * 1300.0));
	float mid = strands(vec2(UV.x * 7.0 + 3.0, UV.y * 380.0));
	float m = mix(1.0, 0.66 + 0.62 * fine, smoothstep(0.0011, 0.0003, w)) * mix(1.0, 0.76 + 0.44 * mid, smoothstep(0.0036, 0.0010, w));
	// thin tips and thick locks catch the light a little warmer than the rest
	// on a sliver thinner than a pixel the vertex colour runs on past the edge: never below black or above white
	vec4 v = clamp(vc, 0.0, 1.0);
	ALBEDO = (v.rgb + v.a * tint * m) * mix(1.0, 0.72, wet);
	ROUGHNESS = mix(0.50, 0.30, wet) + 0.10 * (fine - 0.5);
	SPECULAR = 0.55;
	ANISOTROPY = 0.70;
	ANISOTROPY_FLOW = vec2(1.0, 0.0);
	NORMAL_MAP = texture(nrm_tex, UV * vec2(5.0, 9.0)).rgb;
	NORMAL_MAP_DEPTH = 0.8;
	RIM = 0.25;
	RIM_TINT = 0.7;
}
