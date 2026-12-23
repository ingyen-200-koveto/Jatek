shader_type spatial;
// The lights of the village from far away: every burning lamp and lit window is a small warm spark that
// takes over where the real thing is no longer drawn, and sinks into the mist.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

uniform float haze = 0.005;                      // as thick as the night's air is
uniform float power = 1.0;
varying flat vec3 col;
varying flat float k;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float dist = distance(at, CAMERA_POSITION_WORLD);
	float size = max(0.30, dist * 0.0085) * INSTANCE_CUSTOM.x;
	mat4 m = VIEW_MATRIX * MODEL_MATRIX;
	m[0] = vec4(size, 0.0, 0.0, 0.0);
	m[1] = vec4(0.0, size, 0.0, 0.0);
	m[2] = vec4(0.0, 0.0, size, 0.0);
	// a little towards the eye, out of the wall it belongs to
	m[3].xyz -= normalize(m[3].xyz) * 0.9;
	MODELVIEW_MATRIX = m;
	col = COLOR.rgb;
	k = smoothstep(38.0, 75.0, dist) * exp(-dist * haze) * power;
	k *= 0.93 + 0.07 * sin(TIME * 3.0 + INSTANCE_CUSTOM.y * 6.28);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float core = exp(-r * r * 34.0);
	float halo = exp(-r * r * 5.0) * (1.0 - smoothstep(0.7, 1.0, r));
	ALBEDO = (mix(col, vec3(1.0, 0.93, 0.80), 0.55) * core * 2.4 + col * halo * 0.30) * k;
}
