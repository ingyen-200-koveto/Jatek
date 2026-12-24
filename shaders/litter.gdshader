shader_type spatial;
// Last autumn's leaves, twigs and husks, lying on the ground and on the grass. UV runs along the
// leaf and across it (-1..1), so the veins are drawn here; the outlines are real edges in the mesh.
render_mode world_vertex_coords, cull_disabled;

#include "cover.gdshaderinc"

uniform vec3 tint : source_color = vec3(1.0);

varying vec3 vcol;
varying vec2 luv;
varying flat float num;
varying float cam_d;
varying float lift;

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(UV2.x, 0.0, UV2.y, 1.0)).xyz;
	vec3 rel = VERTEX - root;
	float id = COLOR.a;
	vec4 f = field_at(root.xz);
	vec4 t = tread_at(root.xz);
	vec3 g = ground_at(root.xz);
	root.y = g.x;
	cam_d = distance(root, CAMERA_POSITION_WORLD);
	float share = (f.b * (0.55 + 0.6 * vnoise(root.xz * 0.8 + 2.0)) + 0.012) * step(0.2, t.r);
	float s = step(id, share) * seen(floor(UV.x) / 64.0, cam_d);
	rel *= s;
	rel.y *= 1.0 - 0.6 * t.g;
	lift = rel.y;
	// it follows the slope, and rests on the grass where there is some
	rel.y += dot(g.yz, rel.xz) + (f.r * 0.022 * (1.0 - t.g) + 0.002) * s;
	VERTEX = root + rel;
	NORMAL = unit(NORMAL - vec3(g.y, 0.0, g.z) * 0.8, vec3(0.0, 1.0, 0.0));
	vcol = COLOR.rgb * tint;
	luv = vec2(fract(UV.x) / 0.98, UV.y);
	num = id;
}

void fragment() {
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 n = unit(NORMAL, up);
	// the side you see is the lit one, whichever way a leaf or twig is turned
	n = dot(n, VIEW) < 0.0 ? -n : n;
	float wet = rain_amount;
	vec3 col = clamp(vcol, 0.0, 1.5);
	float a = abs(luv.y);
	// midrib and side veins, only while they are wide enough to see
	float fine = clamp(1.3 - fwidth(luv.y) * 5.0, 0.0, 1.0);
	float v = fract(luv.x * 7.0 - a * 1.5) - 0.5;
	float rib = smoothstep(0.1, 0.02, a) + 0.6 * smoothstep(0.12, 0.03, abs(v)) * smoothstep(1.0, 0.75, a);
	col = mix(col, col * 1.45 + 0.012, rib * fine * 0.55);
	// blotches where it has begun to rot
	float b = vnoise(luv * vec2(4.0, 2.0) + num * 173.0);
	col *= mix(1.12, 0.62, smoothstep(0.45, 0.8, b));
	col *= FRONT_FACING ? 1.0 : 1.18;
	n = unit(n + unit(TANGENT, vec3(1.0, 0.0, 0.0)) * v * fine * 0.25, n);
	// a twig is only a pixel or two wide: its edges must not turn so far away that they go black
	n = unit(n + VIEW * max(0.0, 0.4 - dot(n, VIEW)), VIEW);
	ALBEDO = col * mix(1.0, 0.58, wet);
	NORMAL = n;
	ROUGHNESS = mix(0.8, 0.42, wet) + 0.1 * b;
	SPECULAR = mix(0.25, 0.45, wet);
	AO = mix(0.6, 1.0, smoothstep(0.0, 0.02, lift));
	AO_LIGHT_AFFECT = 0.4;
}
