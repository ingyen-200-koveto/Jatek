shader_type spatial;
// A tongue of an open fire: a card that stands upright and turns to whoever looks at it. Its shape is
// cut out of rising noise, wide and yellow at the logs, torn and red at the tip.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float power = 1.0;
instance uniform float phase = 0.0;

void vertex() {
	// upright billboard: only turns about the vertical
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to = CAMERA_POSITION_WORLD - at;
	to.y = 0.0;
	to = length(to) > 0.001 ? normalize(to) : vec3(0.0, 0.0, 1.0);
	vec3 side = vec3(to.z, 0.0, -to.x);
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec3 w = at + side * VERTEX.x * size.x + vec3(0.0, VERTEX.y * size.y, 0.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
}

void fragment() {
	float y = 1.0 - UV.y;
	float x = UV.x - 0.5;
	float t = TIME;
	// it sways more the higher it gets
	x += (texture(noise_tex, vec2(phase + t * 0.13, y * 0.35 - t * 0.55)).r - 0.5) * 0.55 * y;
	float n = texture(noise_tex, vec2(x * 0.75 + phase * 3.1, y * 0.42 - t * 0.85)).r;
	float fine = texture(noise_tex, vec2(x * 1.7 - phase, y * 0.95 - t * 1.5)).r;
	n = mix(n, fine, 0.35);
	float wide = 0.44 * pow(max(1.0 - y, 0.0), 0.75) * smoothstep(-0.12, 0.10, y) + 0.015;
	float body = 1.0 - smoothstep(0.0, wide, abs(x));
	float f = clamp(body * 1.55 - (1.0 - n) * (0.28 + 1.25 * y), 0.0, 1.0) * smoothstep(0.0, 0.07, y);
	vec3 col = mix(vec3(0.50, 0.035, 0.002), vec3(0.95, 0.20, 0.012), smoothstep(0.04, 0.42, f));
	col = mix(col, vec3(1.0, 0.46, 0.075), smoothstep(0.50, 1.0, f));
	ALBEDO = col * power;
	ALPHA = smoothstep(0.0, 0.30, f) * 0.80;
}
