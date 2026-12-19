shader_type spatial;
// Hedgehog spines on a MultiMesh: each quill runs one unit down +Z (scaled per instance), its root
// on the skin, local +Y the skin normal. Bands along the quill: pale root, a wide dark brown band,
// a cream band and a brownish tip. With hair = 1 the same quills draw the coarse brown fur instead.
// bristle raises them all towards the normal (it rolls up and the spines stand on end).
render_mode cull_disabled;

uniform float bristle = 0.0;
uniform float hair = 0.0;

varying float along;
varying vec4 var_c;

void vertex() {
	along = VERTEX.z;
	var_c = INSTANCE_CUSTOM;
	float ang = bristle * (0.6 + 0.3 * INSTANCE_CUSTOM.g) * (1.0 - hair);
	float c = cos(ang);
	float s = sin(ang);
	VERTEX = vec3(VERTEX.x, VERTEX.y * c + VERTEX.z * s, -VERTEX.y * s + VERTEX.z * c);
	NORMAL = vec3(NORMAL.x, NORMAL.y * c + NORMAL.z * s, -NORMAL.y * s + NORMAL.z * c);
}

void fragment() {
	vec3 col;
	if (hair > 0.5) {
		vec3 root = vec3(0.22, 0.16, 0.11);
		vec3 tip = mix(vec3(0.5, 0.39, 0.27), vec3(0.62, 0.52, 0.38), var_c.r);
		col = mix(root, tip, smoothstep(0.0, 0.9, along));
		col *= 0.8 + 0.35 * var_c.b;
		ROUGHNESS = 0.8;
		SPECULAR = 0.25;
	} else {
		float j = (var_c.r - 0.5) * 0.12;
		vec3 cream = vec3(0.86, 0.8, 0.66) * (0.9 + 0.15 * var_c.b);
		vec3 dark = mix(vec3(0.16, 0.1, 0.06), vec3(0.27, 0.18, 0.1), var_c.g);
		vec3 tipc = vec3(0.36, 0.25, 0.15);
		// what shows on a hedgehog is mostly the outer half of each quill: cream band and dark tip
		col = cream;
		col = mix(col, dark, smoothstep(0.2 + j, 0.26 + j, along) * (1.0 - smoothstep(0.56 + j, 0.62 + j, along)));
		col = mix(col, tipc * 0.75, smoothstep(0.86 + j * 0.5, 0.92, along));
		// a few spines are pale all over, as on real hedgehogs
		col = mix(col, cream * 0.95, step(0.94, var_c.a * var_c.r + 0.06 * var_c.b));
		ROUGHNESS = 0.42;
		SPECULAR = 0.45;
	}
	ALBEDO = col;
	BACKLIGHT = col * 0.25;
}
