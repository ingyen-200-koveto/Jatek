shader_type spatial;
// A page torn out of a notebook, held by one nail: the picture is a part of a sheet of them all, the
// loose lower half stirs in the wind, and the lamp shines through it a little from behind.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform sampler2D sheet : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 part = vec4(0.0, 0.0, 1.0, 1.0);      // where on the sheet: corner, size
uniform float seed = 0.0;
uniform float shelter = 0.0;                      // 1: no wind gets here
global uniform float wind_strength;

void vertex() {
	float free = smoothstep(0.30, 1.0, UV.y);
	float gust = 0.5 + 0.5 * sin(TIME * 0.9 + seed) * sin(TIME * 0.37 + seed * 2.0);
	float blow = (0.25 + wind_strength) * (1.0 - shelter) * gust;
	VERTEX += NORMAL * free * free * (0.010 * blow + 0.012 * blow * sin(TIME * 9.0 + UV.x * 4.0 + UV.y * 3.0 + seed));
}

void fragment() {
	vec4 c = texture(sheet, part.xy + clamp(UV, vec2(0.004), vec2(0.996)) * part.zw);
	ALBEDO = c.rgb * 0.94;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 0.88;
	SPECULAR = 0.25;
	BACKLIGHT = vec3(0.22, 0.19, 0.13);
}
