shader_type spatial;
render_mode world_vertex_coords, cull_disabled, depth_draw_never, shadows_disabled;
// Wires and ropes in the air: a ribbon that always turns to the eye. Far away it keeps a pixel's
// width and grows paler instead, so it never breaks up into dots.
// VERTEX on the rope's middle, NORMAL along it, UV.x -1 / 1 which edge, UV.y metres along, UV2.x radius.

#include "wind.gdshaderinc"

uniform vec3 colour : source_color = vec3(0.05, 0.05, 0.055);
uniform vec3 thread : source_color = vec3(0.95, 0.36, 0.05);
uniform float twist = 0.0;        // turns of the coloured thread a metre
uniform float sway = 0.0;

varying float thin;
varying float around;

void vertex() {
	vec3 along = normalize(NORMAL);
	vec3 p = VERTEX;
	float f = wind_force(p.xz);
	p += vec3(WIND_DIR.x, 0.18, WIND_DIR.y) * (0.6 * f + sin(wind_go.y * 1.4 + p.x * 0.35 + p.z * 0.2) * (0.25 + 0.6 * f)) * sway * UV2.y;
	vec3 eye = CAMERA_POSITION_WORLD - p;
	float d = max(length(eye), 0.05);
	vec3 side = cross(along, eye / d);
	side = length(side) > 0.001 ? normalize(side) : vec3(1.0, 0.0, 0.0);
	float px = d * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float r = max(UV2.x, px * 0.75);
	thin = UV2.x / r;
	around = UV.x;
	VERTEX = p + side * UV.x * r;
	NORMAL = eye / d;
}

void fragment() {
	float a = clamp(around, -1.0, 1.0);
	vec3 c = colour;
	if (twist > 0.0) {
		float t = UV.y * twist + a * 0.35;
		float w = fwidth(UV.y * twist);
		float on = smoothstep(0.30, 0.22, abs(fract(t) - 0.5));
		c = mix(c, thread, mix(on, 0.45, clamp(w * 2.0, 0.0, 1.0)));
	}
	ALBEDO = c;
	// round, as far as the light can tell
	vec3 s = normalize(cross(NORMAL, vec3(0.0, 1.0, 0.0)) + vec3(1e-4, 0.0, 0.0));
	NORMAL = normalize(NORMAL + s * a * 0.6);
	ROUGHNESS = 0.55;
	SPECULAR = 0.4;
	ALPHA = clamp(thin * 1.5, 0.0, 1.0) * smoothstep(1.0, 0.75, abs(a));
}
