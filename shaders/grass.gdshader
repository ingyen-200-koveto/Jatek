shader_type spatial;
// Grass and low weeds: vertex colour runs dark at the root to bright at the tip, alpha = height
// along the blade. Sways in the wind and bends away from players' feet.
render_mode cull_disabled;

global uniform float wind_strength;
global uniform float rain_amount;
global uniform vec4 pp0;
global uniform vec4 pp1;
global uniform vec4 pp2;
global uniform vec4 pp3;

uniform float stiffness = 1.0;
uniform vec3 back : source_color = vec3(0.25, 0.32, 0.08);

varying vec3 vcol;
varying float hk;

vec3 push(vec3 w, vec4 p) {
	vec2 d = w.xz - p.xz;
	float l = length(d);
	float f = smoothstep(0.65, 0.05, l) * step(abs(w.y - p.y), 1.5);
	return vec3(d.x, -0.6, d.y) / max(l, 0.05) * f;
}

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = COLOR.a;
	hk = k;
	float t = TIME * (1.3 + wind_strength);
	float gust = sin(w.x * 0.21 + t * 0.7) * 0.5 + 0.5;
	float sway = (sin(t * 1.9 + w.x * 0.8 + w.z * 0.6) * 0.6 + sin(t * 3.1 + w.z * 1.7) * 0.25) * (0.35 + gust * wind_strength);
	vec3 bend = vec3(sway, 0.0, sway * 0.45) * 0.06 / stiffness;
	bend += (push(w, pp0) + push(w, pp1) + push(w, pp2) + push(w, pp3)) * 0.11;
	w += bend * k * k;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	vcol = COLOR.rgb * INSTANCE_CUSTOM.rgb;
}

void fragment() {
	ALBEDO = vcol;
	float wet = rain_amount;
	ROUGHNESS = mix(0.7, 0.48, wet);
	SPECULAR = mix(0.3, 0.4, wet);
	BACKLIGHT = back * (0.4 + hk);
	AO = mix(0.55, 1.0, hk);
	AO_LIGHT_AFFECT = 0.6;
}
