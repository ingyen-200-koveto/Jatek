shader_type spatial;
// A hedgehog's spines (and, with hair = 1, the long hair along their edge) on a MultiMesh made by
// tools/sun_tuskek.gd. Each runs one unit down +Z from its root. COLOR.xyz = the way it points once the
// hedgehog has rolled up, INSTANCE_CUSTOM.xyz = where its root is then, both measured from itself;
// COLOR.w and INSTANCE_CUSTOM.w are its own two numbers. Along a spine: pale root, dark brown, a cream
// band, and a brown point.
render_mode cull_disabled;

uniform float curl = 0.0;
uniform float bristle = 0.0;           // half way: it has heard something
uniform float hair = 0.0;

varying float along;
varying vec2 own;

void vertex() {
	along = VERTEX.z;
	own = vec2(COLOR.w, INSTANCE_CUSTOM.w);
	float c = smoothstep(0.0, 1.0, curl);
	// thicker from far away, where it would be thinner than a pixel
	vec3 at = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float far = length(at - CAMERA_POSITION_WORLD);
	VERTEX.xy *= clamp(far * 0.62, 1.0, 2.4);
	// turn from where it lies (+Z) to where it points in the ball
	vec3 to = normalize(mix(vec3(0.0, bristle * 0.7 * (1.0 - hair), 1.0), COLOR.xyz, c));
	vec3 ax = vec3(-to.y, to.x, 0.0);
	float k = 1.0 / max(1.0 + to.z, 0.05);
	vec3 v = VERTEX;
	VERTEX = v * to.z + cross(ax, v) + ax * dot(ax, v) * k;
	NORMAL = NORMAL * to.z + cross(ax, NORMAL) + ax * dot(ax, NORMAL) * k;
	VERTEX *= mix(1.0, 1.0 - c, hair);
	VERTEX += INSTANCE_CUSTOM.xyz * c;
}

void fragment() {
	vec3 col;
	float a = clamp(along, 0.0, 1.0);
	if (hair > 0.5) {
		col = mix(vec3(0.075, 0.045, 0.026), mix(vec3(0.33, 0.21, 0.115), vec3(0.50, 0.37, 0.225), own.x), smoothstep(0.05, 0.95, a));
		col *= 0.75 + 0.45 * own.y;
		ROUGHNESS = 0.75;
		SPECULAR = 0.25;
	} else {
		float j = (own.x - 0.5) * 0.14;
		vec3 cream = mix(vec3(0.44, 0.31, 0.175), vec3(0.64, 0.51, 0.33), own.y);
		vec3 dark = mix(vec3(0.050, 0.026, 0.014), vec3(0.115, 0.062, 0.032), own.x);
		col = mix(cream * 0.55, dark, smoothstep(0.24 + j, 0.36 + j, a));
		col = mix(col, cream, smoothstep(0.70 + j, 0.76 + j, a));
		col = mix(col, mix(vec3(0.13, 0.075, 0.038), cream, step(0.75, own.y)), smoothstep(0.87, 0.93, a));
		// down between the others it is dark
		col *= mix(0.30, 1.0, smoothstep(0.05, 0.62, a));
		ROUGHNESS = 0.45;
		SPECULAR = 0.42;
	}
	ALBEDO = col;
	BACKLIGHT = col * 0.22;
}
