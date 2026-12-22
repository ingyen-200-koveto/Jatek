shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// Knotted game netting on one flat sheet between the posts: UV in metres, along the fence and up from
// the ground. Each wire covers its true share of a pixel, so the net thins out smoothly far away.

uniform vec3 colour : source_color = vec3(0.56, 0.57, 0.55);
uniform float r = 0.0021;
uniform float across = 0.155;

float line(float y, float c, float w) {
	return clamp((min(y + w, c + r) - max(y - w, c - r)) / (2.0 * w), 0.0, 1.0);
}

// how much of [0, x] the uprights cover
float under(float x) {
	return floor(x / across) * 2.0 * r + min(mod(x, across), 2.0 * r);
}

void fragment() {
	const float ys[12] = {0.06, 0.18, 0.30, 0.43, 0.57, 0.73, 0.91, 1.11, 1.33, 1.57, 1.83, 1.93};
	vec2 w = max(fwidth(UV) * 0.5, vec2(1e-5));
	float h = 0.0;
	for (int i = 0; i < 12; i++) {
		h += line(UV.y, ys[i], w.y);
	}
	float v = UV.y < 1.832 && UV.y > 0.058 ? (under(UV.x + w.x + 40.0) - under(UV.x - w.x + 40.0)) / (2.0 * w.x) : 0.0;
	// the knots
	float k = clamp(h, 0.0, 1.0) * clamp(v, 0.0, 1.0);
	float a = 1.0 - (1.0 - clamp(h, 0.0, 1.0)) * (1.0 - clamp(v, 0.0, 1.0));
	float rust = smoothstep(0.5, 0.9, fract(sin(floor(UV.x / across) * 12.9) * 4375.5));
	ALBEDO = mix(colour, vec3(0.20, 0.10, 0.05), rust * 0.5 + 0.35 * k);
	METALLIC = 0.35;
	ROUGHNESS = 0.45;
	ALPHA = clamp(a * mix(1.0, 1.7, smoothstep(0.002, 0.02, w.y)), 0.0, 1.0);
}
