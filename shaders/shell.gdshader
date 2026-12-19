shader_type spatial;
// Helix pomatia shell: creamy brown with faint spiral bands and growth lines, wet and glossy.
render_mode cull_disabled;

global uniform vec4 lamp_pos;   // the local headlamp: xyz = where, w = 1 when on
global uniform vec3 lamp_dir;

instance uniform vec3 tint = vec3(1.0);
instance uniform float highlight = 0.0;
instance uniform float seed = 0.0;
instance uniform float bands = 0.0;      // 1 = grove snail: yellow with bold dark bands

varying vec3 local_pos;
varying vec3 world_pos;

float hash(float n) { return fract(sin(n) * 43758.5453); }
float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

void vertex() {
	local_pos = VERTEX;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float u = UV.x;            // 0 at the apex, 1 at the aperture
	float v = UV.y;            // around the whorl
	vec3 cream = vec3(0.5, 0.37, 0.23);
	vec3 brown = vec3(0.3, 0.18, 0.09);
	vec3 rust = vec3(0.4, 0.2, 0.1);
	// faint spiral bands
	float sb = 0.0;
	for (int i = 0; i < 4; i++) {
		float c = 0.18 + float(i) * 0.17 + (hash(seed + float(i)) - 0.5) * 0.05;
		sb += smoothstep(0.045, 0.0, abs(v - c)) * (0.35 + 0.4 * hash(seed * 3.1 + float(i)));
	}
	// growth lines across the whorl
	float g = u * 180.0 + noise1(u * 40.0 + seed) * 6.0;
	float fine = 1.0 - smoothstep(0.25, 0.6, fwidth(g));
	float lines = smoothstep(0.7, 1.0, fract(g)) * 0.5 * fine + noise1(g * 0.21) * 0.25;
	vec3 col = mix(cream, brown, clamp(sb * 0.7 + lines * 0.45, 0.0, 1.0));
	col = mix(col, rust, smoothstep(0.35, 0.0, u) * 0.7);     // older whorls darker
	col *= mix(0.85, 1.12, noise1(u * 90.0 + v * 7.0 + seed));
	if (bands > 0.5) {
		vec3 yellow = mix(vec3(0.72, 0.58, 0.16), vec3(0.75, 0.45, 0.35), step(0.6, hash(seed * 7.3)));
		float b = 0.0;
		for (int i = 0; i < 5; i++) {
			float c = 0.14 + float(i) * 0.15;
			b = max(b, smoothstep(0.035, 0.012, abs(v - c)) * step(0.3, hash(seed + float(i) * 3.7)));
		}
		col = mix(yellow * (0.9 + 0.2 * noise1(u * 70.0 + seed)), vec3(0.12, 0.06, 0.03), b);
		col = mix(col, vec3(0.1, 0.05, 0.03), smoothstep(0.975, 0.995, u));
	}
	col *= tint;
	if (!FRONT_FACING) {
		col = vec3(0.32, 0.22, 0.17);
		NORMAL = -NORMAL;
	}
	// the lip of the aperture is pale and smooth
	col = mix(col, bands > 0.5 ? vec3(0.08, 0.04, 0.03) : vec3(0.74, 0.64, 0.52), smoothstep(0.985, 1.0, u));
	ALBEDO = col;
	ROUGHNESS = 0.32 - lines * 0.1;
	SPECULAR = 0.6;
	CLEARCOAT = 0.7;
	CLEARCOAT_ROUGHNESS = 0.15;
	EMISSION = vec3(1.0, 0.85, 0.5) * highlight * 0.35;
	// a wet shell flashes back at the headlamp: this is how pickers spot them at night
	vec3 tl = world_pos - lamp_pos.xyz;
	float dl = max(length(tl), 0.001);
	float cone = smoothstep(0.8, 0.9, dot(tl / dl, lamp_dir));
	float reach = 1.0 - smoothstep(4.0, 9.0, dl);
	float facing = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION += vec3(1.0, 0.92, 0.75) * col * 2.2 * cone * reach * facing * lamp_pos.w;
}
