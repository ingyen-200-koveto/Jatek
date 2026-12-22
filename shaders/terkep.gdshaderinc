// Grandad's map: what has not been opened yet is only pencil, the watercolour spreads over the rest.
uniform sampler2D painted : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D sketch : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D places : hint_default_black, filter_linear;      // red: the beech wood, green: the marsh
uniform float map_rows = 0.7771739;                                 // the paper scraps are below the map

vec3 map_colour(vec2 uv, vec2 opened) {
	vec3 c = texture(painted, uv).rgb;
	vec2 m = vec2(uv.x, min(uv.y / map_rows, 1.0));
	vec3 d = texture(sketch, m).rgb;
	vec2 p = texture(places, m).rg * step(uv.y, map_rows);
	vec2 inside = smoothstep(vec2(0.0), vec2(0.05), p);
	vec2 front = opened * 1.15;
	vec2 wet = smoothstep(1.0 - front, 1.1 - front, p);
	float k = (1.0 - inside.x * (1.0 - wet.x)) * (1.0 - inside.y * (1.0 - wet.y));
	// a little pigment gathers where the paint is still running
	vec2 rim = inside * wet * (1.0 - wet) * 4.0 * step(opened, vec2(0.999));
	return mix(d, c, k) * (1.0 - 0.22 * max(rim.x, rim.y));
}
