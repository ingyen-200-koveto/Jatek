shader_type spatial;
// The water a sprinkler throws: bright threads where it leaves the nozzle, single drops further out, thinner and
// thinner until they come down. Its arm cuts it `knocks` times a second. UV.y goes along the arc, 0 at the nozzle.
render_mode cull_disabled, shadows_disabled, depth_draw_never, diffuse_lambert_wrap;

uniform float knocks = 3.2;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float drops(vec2 p, float size) {
	// one drop somewhere in every cell, drawn out along the way it flies
	vec2 i = floor(p);
	vec2 f = fract(p) - 0.5;
	vec2 o = vec2(hash(i), hash(i + 17.3)) - 0.5;
	float there = step(0.35, hash(i + 5.1));
	vec2 d = (f - o * 0.62) * vec2(1.0, 0.36);
	return there * smoothstep(size, size * 0.35, length(d));
}

void fragment() {
	float s = UV.y;
	float x = UV.x - 0.5;
	float fly = TIME * 1.18;                        // how much of the arc a drop covers in a second
	float side = 1.0 - smoothstep(0.30, 0.5, abs(x));
	// near the nozzle it is all one stream
	float thread = smoothstep(0.42, 0.85, hash(vec2(floor(UV.x * 7.0) + UV2.x * 9.0, floor((s - fly) * 46.0)))) * 0.45 + 0.55;
	float stream = (1.0 - smoothstep(0.04, 0.40, s)) * thread;
	// then it comes apart
	vec2 q = vec2(UV.x * mix(5.0, 11.0, s) + UV2.x * 13.0, (s - fly) * 30.0);
	float loose = (drops(q, 0.20) + 0.75 * drops(q * vec2(1.9, 1.7) + 31.0, 0.17)) * smoothstep(0.03, 0.30, s);
	// the arm knocks, and for a moment nothing leaves the nozzle
	float cut = mix(0.22, 1.0, smoothstep(0.02, 0.24, fract((fly - s) / 1.18 * knocks)));
	float a = (stream * 0.70 + loose * mix(0.62, 0.34, s)) * side * cut * (1.0 - smoothstep(0.86, 1.0, s));
	ALBEDO = vec3(0.80, 0.86, 0.90);
	ALPHA = clamp(a, 0.0, 0.85);
	ROUGHNESS = 0.10;
	SPECULAR = 0.8;
	EMISSION = vec3(0.012, 0.015, 0.020);
}
