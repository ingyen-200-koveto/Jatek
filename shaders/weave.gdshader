shader_type spatial;
// Woven surfaces: wicker baskets and jute sacks. Strands go around (u) and up (v), over and under.
render_mode cull_disabled;

uniform vec3 col_a : source_color = vec3(0.66, 0.48, 0.26);   // strand on top
uniform vec3 col_b : source_color = vec3(0.4, 0.27, 0.13);    // strand underneath, in the gaps
uniform vec2 count = vec2(48.0, 14.0);
uniform float rough = 0.8;
uniform float relief = 0.6;
uniform float wet = 0.0;

float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }

void fragment() {
	vec2 g = UV * count;
	vec2 c = floor(g);
	vec2 f = fract(g);
	float over = mod(c.x + c.y, 2.0);
	float across = smoothstep(0.0, 0.22, f.y) * smoothstep(1.0, 0.78, f.y);
	float up = smoothstep(0.0, 0.28, f.x) * smoothstep(1.0, 0.72, f.x);
	float top = mix(across, up, over);
	float v = 0.85 + 0.3 * h(c);                      // every strand a slightly different shade
	vec3 col = mix(col_b, col_a * v, top);
	col *= 0.62 + 0.38 * top;
	ALBEDO = col;
	ROUGHNESS = max(mix(rough, rough * 0.55, wet), 0.08);
	float nx = over > 0.5 ? (f.x - 0.5) : 0.0;
	float ny = over < 0.5 ? (f.y - 0.5) : 0.0;
	NORMAL_MAP = normalize(vec3(0.5 + nx * relief, 0.5 + ny * relief, 1.0));
}
