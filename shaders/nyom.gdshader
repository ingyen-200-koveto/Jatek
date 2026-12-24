shader_type spatial;
// The golden snail's track itself: a thin film on the ground, shining where the light catches it. An old
// one has dried into flakes, a fresh one is whole and still glows a little. UV: metres along, 0..1 across.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_burley, specular_schlick_ggx;

uniform float fresh = 0.0;
global uniform vec4 lamp_pos;
global uniform vec3 lamp_dir;
varying float ends;
varying vec3 at;

float h21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1, 0)), f.x), mix(h21(i + vec2(0, 1)), h21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	ends = COLOR.r;
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float across = 1.0 - abs(UV.y * 2.0 - 1.0);
	float ragged = 0.5 * vn(vec2(UV.x * 22.0, UV.y * 2.0)) + 0.5 * vn(vec2(UV.x * 7.0, 4.0));
	float film = smoothstep(0.0, 0.45, across - 0.35 * ragged);
	float flakes = smoothstep(0.42, 0.62, 0.6 * vn(vec2(UV.x * 34.0, UV.y * 3.5)) + 0.4 * vn(vec2(UV.x * 5.0, 9.0)));
	film *= mix(flakes, 1.0, fresh) * clamp(ends, 0.0, 1.0);
	float wave = vn(vec2(UV.x * 60.0, UV.y * 7.0));
	ALBEDO = mix(vec3(0.62, 0.50, 0.26), vec3(0.95, 0.72, 0.28), fresh);
	METALLIC = 0.35;
	ROUGHNESS = 0.16 + 0.20 * wave;
	SPECULAR = 0.9;
	// it throws the headlamp's light back, wrinkle by wrinkle
	vec3 to = at - lamp_pos.xyz;
	float far = max(length(to), 0.001);
	float lit = lamp_pos.w * smoothstep(0.80, 0.94, dot(to / far, lamp_dir)) * (1.0 - smoothstep(5.0, 16.0, far));
	EMISSION = vec3(1.0, 0.60, 0.16) * film * (fresh * (0.10 + 0.22 * wave) + lit * mix(0.35, 0.9, fresh) * smoothstep(0.35, 0.8, wave));
	ALPHA = film * mix(0.34, 0.62, fresh);
}
