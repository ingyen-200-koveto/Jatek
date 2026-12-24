shader_type spatial;
// Leaf cards from assets/textures/leaves_col.png (alpha-cut twigs). Vertex colour:
// r = how far out of the crown (inner leaves are shaded), g = per-card tint, b = wind phase,
// a = how much it sways. INSTANCE_CUSTOM.rgb tints a whole tree when its alpha is above 0.
render_mode cull_disabled;

#include "wind.gdshaderinc"
#include "kozel.gdshaderinc"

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
varying float cam_d;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float k = COLOR.a;
	// the bough it grows on, and each twig on its own
	vec3 off = wind_plant(w, MODEL_MATRIX[3].xyz, sway * k, 0.0) + wind_flutter(w, COLOR.bg) * k;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(off, 0.0)).xyz;
	cam_d = distance(w + off, CAMERA_POSITION_WORLD);
	vc = COLOR;
	itint = INSTANCE_CUSTOM.a > 0.0 ? INSTANCE_CUSTOM.rgb : vec3(1.0);
}

void fragment() {
	if (too_near(cam_d, FRAGCOORD.xy, 0.38, 0.75)) {
		discard;
	}
	vec4 c = texture(leaf_col, UV);
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	vec3 col = c.rgb * tint * itint;
	// some twigs a touch yellower, some a touch bluer
	vec2 v = clamp(vc.rg, 0.0, 1.0);
	col *= mix(vec3(0.9, 1.0, 1.08), vec3(1.12, 1.06, 0.78), v.g * hue_var);
	col *= mix(shade_min, 1.0, v.r);
	ALBEDO = col;
	// keep the crown-rounded normal on the back of a card as well
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	NORMAL_MAP = texture(leaf_nrm, UV).rgb;
	NORMAL_MAP_DEPTH = 0.6;
	ROUGHNESS = mix(0.62, 0.32, rain_amount);
	SPECULAR = mix(0.25, 0.5, rain_amount);
	BACKLIGHT = back * mix(0.5, 1.0, v.r);
}
