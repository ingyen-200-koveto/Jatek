shader_type spatial;
// The shine round a snail that gives light of its own: a soft halo in the wet air, always turned to the eye.
// From across a field it is what gives the snail away.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

instance uniform vec3 colour = vec3(0.36, 1.0, 0.8);
instance uniform float power = 1.0;
varying flat float k;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float dist = distance(at, CAMERA_POSITION_WORLD);
	float size = 0.34 + dist * 0.012;
	mat4 m = VIEW_MATRIX * MODEL_MATRIX;
	m[0] = vec4(size, 0.0, 0.0, 0.0);
	m[1] = vec4(0.0, size, 0.0, 0.0);
	m[2] = vec4(0.0, 0.0, size, 0.0);
	m[3].xyz -= normalize(m[3].xyz) * min(0.25, dist * 0.2);
	MODELVIEW_MATRIX = m;
	k = power * mix(0.14, 1.0, smoothstep(1.5, 14.0, dist)) * exp(-dist * 0.022) * (0.86 + 0.14 * sin(TIME * 2.1 + at.x * 3.0));
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float halo = exp(-r * r * 6.0) * (1.0 - smoothstep(0.7, 1.0, r));
	float core = exp(-r * r * 60.0);
	ALBEDO = (colour * halo * 0.20 + mix(colour, vec3(1.0), 0.4) * core * 0.55) * k;
}
