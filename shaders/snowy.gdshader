shader_type spatial;
// Shared material for props: base colour with snow settling on upward faces.
uniform vec4 base_color : source_color = vec4(0.6, 0.6, 0.6, 1.0);
uniform float roughness = 0.85;
uniform float metallic = 0.0;
uniform float snow = 0.8;
uniform bool use_vertex_color = false;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy = 0.0;
uniform float sway = 0.0;
varying vec3 wpos;
varying vec3 wnorm;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 col = base_color.rgb;
	if (use_vertex_color) { col *= COLOR.rgb; }
	float n = noise(wpos.xz * 3.1 + wpos.y) * 0.6 + noise(wpos.xz * 12.0) * 0.4;
	float s = smoothstep(0.5, 0.85, wnorm.y + (n - 0.5) * 0.5) * snow;
	ALBEDO = mix(col, vec3(0.90, 0.93, 0.99), s);
	ROUGHNESS = mix(roughness, 0.7, s);
	METALLIC = metallic * (1.0 - s);
	EMISSION = emission_color.rgb * emission_energy;
}
