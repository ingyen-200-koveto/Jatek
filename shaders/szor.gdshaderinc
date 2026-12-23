// An animal's coat (szőr = hair). The skin is drawn once as it is, then a number of times more, each
// layer a little further out along the hair and showing only where a hair still reaches that far.
//
// What the mesh brings along: COLOR = the painted colour (linear, occlusion in it), alpha 0 = bare and
// wet; UV = x, y and UV2.x = z of the point at rest, so the hairs stay put on the skin while the bones
// move it; UV2.y = how long the hair is there (0..1, below zero on an ear); TANGENT = which way it lies.

uniform float hair_len = 0.015;                       // the longest hair (m)
uniform float cell = 0.0016;                          // how far apart the hairs grow (m)
uniform float lay : hint_range(0.0, 1.0) = 0.7;       // 0 stands up, 1 lies flat
uniform float fade = 1.0;                             // 0: too far away to tell hair from hair
uniform float curl = 0.0;                             // a hedgehog drawing itself into its ball...
uniform vec4 ball = vec4(0.0, 0.0, 0.0, 1.0);         // ...with its middle here, this big

varying vec3 rest;
varying float hair;

vec3 h33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

// the nearest hair: how far off its middle is (in cells), and a number of its own
vec2 strand(vec3 p) {
	vec3 i = floor(p - 0.5);
	float best = 9.0;
	float id = 0.0;
	for (int k = 0; k < 8; k++) {
		vec3 c = i + vec3(float(k & 1), float((k >> 1) & 1), float(k >> 2));
		vec3 r = h33(c + 1031.0);
		vec3 d = c + 0.5 + (r - 0.5) * 0.85 - p;
		float q = dot(d, d);
		if (q < best) {
			best = q;
			id = fract(r.x * 3.7 + r.y * 7.3);
		}
	}
	return vec2(sqrt(best), id);
}

vec3 into_ball(vec3 v, float out_by) {
	vec3 d = v - ball.xyz;
	float l = max(length(d), 1e-5);
	return mix(v, ball.xyz + d / l * (ball.w * 0.97 + out_by), smoothstep(0.0, 1.0, curl));
}

vec3 ball_side(vec3 n, vec3 v) {
	return curl > 0.0 ? normalize(mix(n, normalize(v - ball.xyz + vec3(0.0, 1e-5, 0.0)), smoothstep(0.0, 1.0, curl))) : n;
}
