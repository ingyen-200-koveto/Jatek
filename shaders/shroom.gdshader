shader_type spatial;
// Mushrooms. Vertex colour is the skin; its alpha marks the parts that glow faintly in the dark
// (only the snail-eye has any). Rain makes the caps slick and glossy.

global uniform float rain_amount;
uniform vec3 glow_col = vec3(0.3, 0.85, 0.9);
uniform float glow = 0.0;
uniform float slick = 0.0;     // how slimy the cap is even when dry

varying vec3 obj_pos;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	obj_pos = VERTEX;
}

void fragment() {
	// fine mottling so the caps do not look like plastic
	float n = noise(obj_pos * 140.0) * 0.6 + noise(obj_pos * 420.0) * 0.4;
	vec3 col = clamp(COLOR.rgb, 0.0, 1.0) * (0.86 + 0.28 * n);
	ALBEDO = col;
	float wet = clamp(rain_amount * 1.2 + slick, 0.0, 1.0);
	ROUGHNESS = max(mix(0.72, 0.22, wet) + n * 0.08, 0.08);
	SPECULAR = 0.5;
	BACKLIGHT = col * 0.25;
	EMISSION = glow_col * clamp(COLOR.a, 0.0, 1.0) * glow * (0.75 + 0.25 * n);
}
