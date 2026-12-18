shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
// Pine branch cards: alpha-cut needle texture, snow on top, warm glow when targeted.
uniform sampler2D needles : source_color, filter_linear_mipmap, repeat_disable;
uniform float snow = 0.55;
instance uniform float highlight = 0.0;
instance uniform float dry = 0.0;
varying vec3 wnorm;

void vertex() {
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec4 t = texture(needles, UV);
	vec3 col = t.rgb * COLOR.rgb;
	col = mix(col, col * vec3(1.25, 1.0, 0.55), dry);
	float s = smoothstep(0.3, 0.85, wnorm.y + (t.g - 0.45) * 0.9) * snow * COLOR.a;
	ALBEDO = mix(col, vec3(0.88, 0.92, 0.98), s);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ROUGHNESS = 0.78;
	BACKLIGHT = col * 0.6;
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.0);
	EMISSION = vec3(1.0, 0.85, 0.55) * highlight * (0.03 + rim * 0.12) * (0.75 + 0.25 * sin(TIME * 6.0));
}
