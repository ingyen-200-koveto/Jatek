shader_type spatial;
// Leaf cards from assets/textures/leaves_col.png (alpha-cut twigs). Vertex colour:
// r = how far out of the crown (inner leaves are shaded), g = per-card tint, b = wind phase,
// a = how much it sways. INSTANCE_CUSTOM.rgb tints a whole tree when its alpha is above 0.
render_mode cull_disabled;

global uniform float wind_strength;
global uniform float rain_amount;

uniform sampler2D leaf_col : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D leaf_nrm : hint_normal, filter_linear_mipmap;
uniform float sway = 0.06;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 back : source_color = vec3(0.2, 0.28, 0.06);
uniform float hue_var = 1.0;
uniform float shade_min = 0.45;

varying vec4 vc;
varying vec3 itint;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = COLOR.a;
	float t = TIME * (1.0 + wind_strength * 0.8);
	float ph = t * 1.4 + w.x * 0.31 + w.z * 0.27 + w.y * 0.5;
	vec3 off = vec3(sin(ph), sin(ph * 1.7 + 1.3) * 0.4, cos(ph * 0.83)) * sway * (0.4 + wind_strength) * k;
	// each twig flutters on its own
	off += vec3(sin(t * 6.1 + COLOR.b * 40.0), sin(t * 4.3 + COLOR.g * 23.0) * 0.5, cos(t * 5.3 + COLOR.b * 31.0)) * 0.015 * k * (0.4 + wind_strength);
	VERTEX += (inverse(MODEL_MATRIX) * vec4(off, 0.0)).xyz;
	vc = COLOR;
	itint = INSTANCE_CUSTOM.a > 0.0 ? INSTANCE_CUSTOM.rgb : vec3(1.0);
}

void fragment() {
	vec4 c = texture(leaf_col, UV);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	vec3 col = c.rgb * tint * itint;
	// some twigs a touch yellower, some a touch bluer
	col *= mix(vec3(0.9, 1.0, 1.08), vec3(1.12, 1.06, 0.78), vc.g * hue_var);
	col *= mix(shade_min, 1.0, vc.r);
	ALBEDO = col;
	// keep the crown-rounded normal on the back of a card as well
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL_MAP = texture(leaf_nrm, UV).rgb;
	NORMAL_MAP_DEPTH = 0.6;
	ROUGHNESS = mix(0.62, 0.32, rain_amount);
	SPECULAR = mix(0.25, 0.5, rain_amount);
	BACKLIGHT = back * mix(0.5, 1.0, vc.r);
}
