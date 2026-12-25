shader_type spatial;
// The picture of an old television (tools/blender/butor.py: teve): black and white, a little out of tune.
// Three programmes follow each other: hills with a train going by, somebody reading the news, a dance.
render_mode unshaded, shadows_disabled;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float person(vec2 p, float open) {
	// head and shoulders round the origin
	float head = smoothstep(0.118, 0.108, length(p * vec2(1.0, 0.82) - vec2(0.0, 0.12)));
	float body = smoothstep(0.02, 0.0, -p.y - 0.0 - 0.02) * smoothstep(0.30, 0.28, length(vec2(p.x, (p.y + 0.30) * 0.9)));
	float hair = smoothstep(0.122, 0.112, length(p * vec2(1.0, 0.82) - vec2(0.0, 0.135))) * step(0.20, p.y);
	float mouth = smoothstep(0.030, 0.024, length((p - vec2(0.0, 0.085)) * vec2(1.0, 1.0 / max(0.25, open))));
	float v = mix(0.36, 0.13, body * step(p.y, 0.05));
	v = mix(v, 0.86, head);
	v = mix(v, 0.10, hair);
	return mix(v, 0.12, mouth * head);
}

void fragment() {
	vec2 uv = UV;
	float t = TIME;
	// the picture slips now and then
	float slip = step(0.985, hash(vec2(floor(t * 1.3), 3.0)));
	uv.y = fract(uv.y + slip * fract(t * 2.0));
	uv.x += 0.004 * sin(uv.y * 60.0 + t * 5.0) + 0.02 * slip * (hash(vec2(floor(uv.y * 40.0), floor(t * 20.0))) - 0.5);
	vec2 p = (uv - 0.5) * vec2(1.27, 1.0);
	float show = mod(floor(t / 9.0), 3.0);
	float v;
	if (show < 0.5) {
		float far = 0.10 + 0.10 * noise(vec2(uv.x * 4.0 + t * 0.05, 1.0));
		float near = -0.12 + 0.12 * noise(vec2(uv.x * 3.0 + t * 0.35, 7.0));
		v = 0.75 - 0.2 * uv.y + 0.12 * noise(uv * vec2(5.0, 9.0) + vec2(t * 0.1, 0.0));
		v = mix(v, 0.45, smoothstep(0.01, -0.01, p.y - far));
		v = mix(v, 0.24, smoothstep(0.01, -0.01, p.y - near));
		float car = fract(uv.x * 5.0 - t * 0.35);
		float on = step(0.10, car) * step(mod(floor(uv.x * 5.0 - t * 0.35), 7.0), 3.5);
		v = mix(v, 0.88, on * step(abs(p.y + 0.18), 0.045) * (1.0 - 0.8 * step(abs(p.y + 0.165), 0.018) * step(0.25, fract(car * 3.0))));
	} else if (show < 1.5) {
		v = person(p * 0.9 + vec2(0.01 * sin(t), 0.10), abs(sin(t * 9.0)) * noise(vec2(t * 3.0, 2.0)) * 1.4);
		v = mix(v, 0.8, step(p.y, -0.38));
	} else {
		v = 0.22 + 0.2 * smoothstep(0.5, 0.0, length(p - vec2(0.0, 0.1)));
		for (int i = 0; i < 3; i++) {
			float k = float(i) - 1.0;
			vec2 c = vec2(k * 0.34 + 0.05 * sin(t * 4.0 + k), -0.08 + 0.05 * abs(sin(t * 4.0 + k * 1.3)));
			vec2 q = p - c;
			float d = max(smoothstep(0.055, 0.045, length(q - vec2(0.0, 0.20))), smoothstep(0.02, 0.0, abs(q.x) - (0.05 + 0.10 * clamp(0.10 - q.y, 0.0, 0.25) * 3.0)) * step(abs(q.y), 0.15));
			v = mix(v, 0.82 - 0.2 * abs(k), d);
		}
	}
	float snow = hash(floor(uv * vec2(160.0, 120.0)) + floor(t * 24.0));
	v = mix(v, snow, 0.10 + 0.5 * slip);
	v *= 0.86 + 0.14 * sin(uv.y * 380.0);
	v *= 0.94 + 0.10 * hash(vec2(floor(t * 14.0), 1.0));
	v *= smoothstep(0.78, 0.45, length(p));
	ALBEDO = vec3(0.80, 0.90, 1.0) * v * 1.5;
}
