shader_type spatial;
// Sparks along the golden snail's track: each hangs on a blade of grass and flashes up now and then, more
// where the headlamp looks. Far away they are kept big enough to be seen at all.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

uniform float power = 1.0;
uniform float awake = 0.35;                       // how bright they are without the lamp
global uniform vec4 lamp_pos;
global uniform vec3 lamp_dir;
varying flat vec4 own;                            // phase, how fast, size, how white
varying flat float lit;

void vertex() {
	own = INSTANCE_CUSTOM;
	vec3 at = MODEL_MATRIX[3].xyz;
	float dist = distance(at, CAMERA_POSITION_WORLD);
	float size = own.z * max(1.0, dist * 0.24);
	mat4 m = VIEW_MATRIX * MODEL_MATRIX;
	m[0] = vec4(size, 0.0, 0.0, 0.0);
	m[1] = vec4(0.0, size, 0.0, 0.0);
	m[2] = vec4(0.0, 0.0, size, 0.0);
	MODELVIEW_MATRIX = m;
	vec3 to = at - lamp_pos.xyz;
	float far = max(length(to), 0.001);
	lit = lamp_pos.w * smoothstep(0.80, 0.94, dot(to / far, lamp_dir)) * (1.0 - smoothstep(6.0, 18.0, far));
	lit = max(awake, lit * 2.6) * (1.0 - smoothstep(34.0, 60.0, dist));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float core = exp(-r * r * 13.0);
	float ray = max(exp(-abs(p.x) * 17.0) * exp(-abs(p.y) * 2.6), exp(-abs(p.y) * 17.0) * exp(-abs(p.x) * 2.6));
	float flash = 0.16 + 1.0 * pow(0.5 + 0.5 * sin(TIME * own.y + own.x * 6.2831), 6.0);
	float k = flash * (core + 0.55 * ray) * (1.0 - smoothstep(0.65, 1.0, r));
	ALBEDO = mix(vec3(1.0, 0.60, 0.16), vec3(1.0, 0.90, 0.62), max(core, own.w)) * k * power * lit;
}
