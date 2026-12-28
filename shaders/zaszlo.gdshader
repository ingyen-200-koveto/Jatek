shader_type spatial;
render_mode cull_disabled;
// A flag. Its mesh lies folded up on the pole: VERTEX runs along the hoist only, UV2.x says how many metres of
// cloth lie between this point and the pole, UV2.y how wide it is, NORMAL is the way up the pole. The wind of
// wind.gdshaderinc carries it off to one side; the less there is, the more it hangs.
#include "res://shaders/wind.gdshaderinc"

global uniform float rain_amount;
uniform sampler2D cloth : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
instance uniform float lee = 1.0;        // how much of the wind gets here (less under a porch)

void vertex() {
	mat3 turn = mat3(MODEL_MATRIX);
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 along = normalize(turn * NORMAL);
	float x = UV2.x;
	float f = wind_force(o.xz) * lee;
	float a = wind_go.y * 1.1 + o.x;
	float hang = mix(1.42, 0.10, smoothstep(0.06, 0.62, f)) + 0.07 * sin(a) * (1.0 - f);
	vec2 go = normalize(WIND_DIR + WIND_SIDE * 0.22 * sin(a * 0.6 + 1.0));
	vec3 out_ = vec3(go.x * cos(hang), -sin(hang), go.y * cos(hang));
	vec3 side = normalize(cross(out_, along));
	// waves that run from the pole to the free end and grow on their way; hanging, it only lies in folds
	float k = 5.2;
	float run = wind_go.z * 5.0 - x * k + UV.y * 1.3 + o.z;
	float grow = 0.030 + 0.115 * f;
	float fold = (1.0 - smoothstep(0.1, 0.6, f)) * 0.045;
	float w = x * grow * (sin(run) + 0.32 * sin(run * 1.8 + 1.0)) + fold * sin(UV.y * 17.0 + x * 2.0) * smoothstep(0.0, 0.25, x);
	float slope = grow * (sin(run) + 0.32 * sin(run * 1.8 + 1.0)) - x * grow * k * (cos(run) + 0.576 * cos(run * 1.8 + 1.0));
	vec3 to = out_ * x + side * w;
	vec3 n = side - out_ * slope + along * (fold * 17.0 / UV2.y * cos(UV.y * 17.0 + x * 2.0) * smoothstep(0.0, 0.25, x));
	VERTEX += transpose(turn) * to;
	NORMAL = normalize(transpose(turn) * n);
}

void fragment() {
	vec3 c = texture(cloth, UV).rgb;
	ALBEDO = c * mix(1.0, 0.72, rain_amount * 0.8);
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
	BACKLIGHT = c * 0.32;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
