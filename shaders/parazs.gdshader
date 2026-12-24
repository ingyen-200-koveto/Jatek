shader_type spatial;
render_mode specular_disabled;
// Embers: each breathes in its own time, whitest where the wind gets at them.

uniform float power = 5.0;
varying vec4 vc;
varying vec3 at;

void vertex() {
	vc = COLOR;
	at = floor(VERTEX * 42.0);
}

void fragment() {
	float h = fract(sin(dot(at, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
	float breath = 0.62 + 0.38 * sin(TIME * (0.7 + h) + h * 40.0) * sin(TIME * 0.37 + h * 11.0);
	vec3 v = clamp(vc.rgb, 0.0, 1.0);
	ALBEDO = v * 0.25;
	EMISSION = v * breath * power;
	ROUGHNESS = 1.0;
}
