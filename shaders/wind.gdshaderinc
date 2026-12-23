// The wind, one and the same for everything it moves: gusts that travel over the land, bow what they
// pass and let it spring back. World (world.gd) carries the air along frame by frame. Nothing here may
// be worked out as TIME times a strength: whenever the strength changes, that jumps.
//   wind_strength  how hard it blows: 0 still air .. 1 a storm
//   wind_go        x: how far the air has come (m, runs round at 448), y: a slow clock for boughs and
//                  stems, z: a quick one for leaves (radians; they run round at 1000 turns, so use them
//                  times whole thousandths only)

#ifndef WIND_INC
#define WIND_INC

global uniform float wind_strength;
global uniform vec4 wind_go;

const vec2 WIND_DIR = vec2(0.910, 0.4146);
const vec2 WIND_SIDE = vec2(-0.4146, 0.910);

float wind_hash(vec2 p) {
	p.x = mod(p.x, 64.0);
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// 0 between two gusts .. 1 in the middle of one. They are longer across the wind than along it.
float wind_gust(vec2 p) {
	vec2 q = vec2((dot(p, WIND_DIR) - wind_go.x) / 7.0, dot(p, WIND_SIDE) / 12.0);
	vec2 i = floor(q);
	vec2 f = fract(q);
	f = f * f * (3.0 - 2.0 * f);
	float n = mix(mix(wind_hash(i), wind_hash(i + vec2(1.0, 0.0)), f.x),
		mix(wind_hash(i + vec2(0.0, 1.0)), wind_hash(i + vec2(1.0, 1.0)), f.x), f.y);
	return smoothstep(0.22, 0.88, n);
}

// How hard it blows at p right now.
float wind_force(vec2 p) {
	return wind_strength * (0.30 + 1.0 * wind_gust(p));
}

// Stems out of the ground at p: how far they lean, for every metre of their height.
vec2 wind_lean(vec2 p) {
	float f = wind_force(p);
	float a = wind_go.y * 2.4 + p.x * 0.83 + p.y * 0.61;
	float spring = sin(a) * 0.62 + sin(a * 2.2 + p.x * 1.9) * 0.26;
	return WIND_DIR * (f * 1.05 + spring * (0.05 + 0.34 * f)) + WIND_SIDE * sin(a * 0.7 + p.y * 1.3) * (0.04 + 0.22 * f);
}

// Where the wind takes a point w of a tree or bush that stands at o (both in the world): the whole
// plant bends from the ground up, and its boughs and twigs, `loose` metres of play, swing on top.
vec3 wind_plant(vec3 w, vec3 o, float loose, float own) {
	float f = wind_force(w.xz);
	float h = clamp(w.y - o.y, 0.0, 18.0);
	float beat = wind_go.y * 0.8 + o.x * 0.7 + o.z * 0.9;
	float bow = h * h * 0.0017 * f * (1.0 + 0.30 * sin(beat) + 0.12 * sin(beat * 2.5 + 1.0));
	float a = wind_go.y * 1.7 + dot(w, vec3(0.31, 0.50, 0.27)) + own;
	float amp = loose * (0.18 + 1.45 * f);
	vec2 to = WIND_DIR * (bow + amp * (0.75 * f + 0.65 * sin(a))) + WIND_SIDE * amp * 0.45 * sin(a * 0.8 + 2.0);
	return vec3(to.x, amp * 0.34 * sin(a * 1.6 + 1.3), to.y);
}

// The trembling of single leaves: hardly any in still air, a rustle in every gust.
vec3 wind_flutter(vec3 w, vec2 own) {
	float f = wind_force(w.xz);
	float a = wind_go.z;
	return vec3(sin(a * 7.0 + own.x * 40.0), 0.6 * sin(a * 5.0 + own.y * 23.0), sin(a * 6.0 + own.x * 31.0)) * 0.017 * f;
}

#endif
