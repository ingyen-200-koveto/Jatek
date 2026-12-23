shader_type spatial;
// One rocket: a spark climbs, then a ball of stars bursts out of it, slows down in the air, droops and
// goes out. `age` is run by the show; every instance is one star.
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;

uniform float age = -1.0;                         // seconds since the fuse was lit (below 0: nothing)
uniform float climb = 1.15;                       // how long it goes up
uniform vec3 from = vec3(0.0, -18.0, 0.0);        // where it started, seen from the burst
uniform vec3 tint = vec3(1.0, 0.5, 0.2);
uniform vec3 tint2 = vec3(1.0, 0.9, 0.6);
uniform float wide = 7.0;
uniform float willow = 0.0;                       // 1: long golden strands that hang down
uniform float power = 1.0;
varying flat vec3 col;
varying flat float glow;

vec3 where(vec3 d, float t, float speed) {
	float drag = mix(1.9, 1.35, willow);
	vec3 p = d * wide * speed * (1.0 - exp(-drag * t));
	p.y -= mix(0.55, 1.15, willow) * t * t;
	return p;
}

void vertex() {
	vec4 own = INSTANCE_CUSTOM;                     // direction (0..1 per axis), own chance
	vec3 d = normalize(own.xyz * 2.0 - 1.0);
	float speed = 0.82 + 0.18 * own.w;
	float t = age - climb;
	vec3 at;
	vec3 before;
	float size;
	if (age < 0.0) {
		at = vec3(0.0, -200.0, 0.0);
		before = at;
		size = 0.0;
		glow = 0.0;
	} else if (t < 0.0) {
		// on its way up, a short tail of sparks behind it
		float k = 1.0 - pow(1.0 - clamp((age - own.w * 0.22) / climb, 0.0, 1.0), 1.7);
		at = mix(from, vec3(0.0), k) + d * 0.10 * own.w;
		before = at - normalize(-from) * 0.35;
		size = own.w < 0.35 ? 0.10 : 0.0;
		glow = 1.0 - own.w * 2.4;
	} else {
		float life = mix(1.9, 3.3, willow) * (0.75 + 0.25 * own.w);
		float k = clamp(t / life, 0.0, 1.0);
		at = where(d, t, speed);
		before = where(d, max(0.0, t - mix(0.09, 0.30, willow)), speed);
		size = mix(0.11, 0.085, willow) * (1.0 - 0.5 * k);
		float flicker = mix(1.0, 0.35 + 0.65 * step(0.45, fract(own.w * 17.0 + TIME * (9.0 + 6.0 * own.x))), smoothstep(0.45, 0.8, k));
		glow = (1.0 - smoothstep(0.55, 1.0, k)) * flicker + 2.2 * exp(-t * 7.0);
	}
	vec3 wp = (MODEL_MATRIX * vec4(at, 1.0)).xyz;
	vec3 wb = (MODEL_MATRIX * vec4(before, 1.0)).xyz;
	vec3 a = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	vec3 b = (VIEW_MATRIX * vec4(wb, 1.0)).xyz;
	vec3 along = a - b;
	float l = length(along);
	vec3 dir = l > 0.0001 ? along / l : vec3(0.0, 1.0, 0.0);
	vec3 side = normalize(cross(dir, vec3(0.0, 0.0, 1.0)) + vec3(0.00001, 0.0, 0.0));
	size *= max(1.0, -a.z * 0.022);
	vec3 p = mix(b, a, VERTEX.y * 0.5 + 0.5) + side * VERTEX.x * size + dir * VERTEX.y * size;
	POSITION = PROJECTION_MATRIX * vec4(p, 1.0);
	col = mix(tint, tint2, step(0.72, fract(own.w * 7.3)));
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float k = exp(-q.x * q.x * 5.0) * smoothstep(-1.0, 0.7, -q.y) * (1.0 - smoothstep(0.75, 1.0, abs(q.y)));
	ALBEDO = mix(col, vec3(1.0), 0.35 * exp(-q.x * q.x * 30.0)) * k * glow * power;
}
