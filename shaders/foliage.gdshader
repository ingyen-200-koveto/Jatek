shader_type spatial;
// Leaves, fronds and canopies. Vertex colour = colour, alpha = how much it sways.
// Canopy meshes carry rounded normals so the crowns shade softly as one shape; a world-space
// mottling breaks the shapes up like painted leaf clusters.
render_mode cull_disabled;

global uniform float wind_strength;
global uniform float rain_amount;

uniform float sway = 0.05;
uniform float rough = 0.7;
uniform float mottle = 1.0;
uniform vec3 back : source_color = vec3(0.2, 0.28, 0.06);

varying vec3 vcol;
varying vec3 wp;

float h3(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
float n3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = COLOR.a;
	float t = TIME * (1.0 + wind_strength * 0.8);
	float ph = t * 1.4 + w.x * 0.31 + w.z * 0.27 + w.y * 0.5;
	vec3 off = vec3(sin(ph), sin(ph * 1.7 + 1.3) * 0.4, cos(ph * 0.83)) * sway * (0.4 + wind_strength) * k;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(off, 0.0)).xyz;
	wp = w;
	vcol = COLOR.rgb;
	if (INSTANCE_CUSTOM.a > 0.0) {
		vcol *= INSTANCE_CUSTOM.rgb;
	}
}

void fragment() {
	float m = n3(wp * 2.3) * 0.6 + n3(wp * 7.0) * 0.4;
	vec3 c = vcol * mix(1.0, mix(0.72, 1.22, m), mottle);
	// a touch of warm yellow where clusters catch the light
	c = mix(c, c * vec3(1.25, 1.15, 0.7), smoothstep(0.62, 0.9, m) * 0.5 * mottle);
	ALBEDO = c;
	ROUGHNESS = max(mix(rough, rough * 0.82, rain_amount), 0.08);
	SPECULAR = mix(0.12, 0.24, rain_amount);
	BACKLIGHT = back;
}
