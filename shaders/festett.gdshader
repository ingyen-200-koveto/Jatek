shader_type spatial;
render_mode skip_vertex_transform;
// Painted on a wall, a hair before it: seen from afar the wall is a simpler shape and would swallow parts of the
// picture, so it is drawn half a centimetre nearer to the eye for every metre it is away. (The engine's own
// z_clip_scale is no good for that: with a near plane of two centimetres it brings everything nearer than four metres,
// and the picture shows through houses.)

uniform sampler2D paint : source_color, filter_linear_mipmap, repeat_disable;
uniform float dim = 1.0;                      // how much light its colour gives back
uniform float rough = 0.6;
uniform vec3 glow : source_color = vec3(0.0);  // lit from behind
uniform float glow_k = 1.0;

void vertex() {
	vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX = PROJECTION_MATRIX[3][3] == 0.0 ? v * 0.995 : v;      // only where there is an eye, not for the sun's shadow
	NORMAL = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec4 c = texture(paint, UV);
	ALBEDO = c.rgb * dim;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
	ROUGHNESS = rough;
	EMISSION = c.rgb * glow * glow_k;
}
