shader_type spatial;
// Paper confetti over the square: every scrap falls, sways and tumbles in a time of its own, and begins again.
render_mode cull_disabled, shadows_disabled;

uniform float height = 6.0;                       // from how high they come
uniform float age = 0.0;                          // seconds since somebody let them go
varying vec3 dye;

void vertex() {
	vec4 own = INSTANCE_CUSTOM;                     // phase, how fast, how it tumbles, which colour
	float t = age;
	float fall = 0.55 + 0.5 * own.y;
	float gone = t * fall - own.x * height * 1.6;   // not all of them at once
	float y = height - mod(max(gone, 0.0), height);
	float a = (TIME * (2.0 + 5.0 * own.z) + own.x * 40.0);
	float b = (TIME * (1.4 + 3.0 * own.y) + own.z * 40.0);
	vec3 p = VERTEX;
	p = vec3(p.x, p.y * cos(a) - p.z * sin(a), p.y * sin(a) + p.z * cos(a));
	p = vec3(p.x * cos(b) + p.z * sin(b), p.y, -p.x * sin(b) + p.z * cos(b));
	NORMAL = normalize(vec3(sin(b) * cos(a), sin(a), cos(b) * cos(a)) + vec3(0.0, 0.001, 0.0));
	p.x += 0.22 * sin(TIME * (0.9 + own.z) + own.x * 20.0);
	p.z += 0.16 * cos(TIME * (0.7 + own.y) + own.z * 30.0);
	p.y += y;
	VERTEX = gone > 0.0 ? p : vec3(0.0, -50.0, 0.0);
	int c = int(own.w * 5.99);
	dye = c == 0 ? vec3(0.80, 0.05, 0.03) : c == 1 ? vec3(0.95, 0.62, 0.05) : c == 2 ? vec3(0.02, 0.32, 0.10) : c == 3 ? vec3(0.05, 0.22, 0.62) : c == 4 ? vec3(0.90, 0.86, 0.76) : vec3(0.72, 0.10, 0.34);
}

void fragment() {
	ALBEDO = dye;
	ROUGHNESS = 0.6;
	EMISSION = dye * 0.22;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
