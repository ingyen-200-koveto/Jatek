// Shared by everything that covers the ground in patches: grass, herbs, fallen leaves.
// The patches lie on a plain grid and know nothing about the place. What stands where is read here
// from maps of the land:
//   field   (every 0.5 m)  r grass, g long grass, b fallen leaves, a meadow flowers
//   tread   (0.25 m cells) r room to grow (0 under props), g how trodden, ba which way it lies
//   heights (every 0.5 m)  the terrain itself, so each root sits exactly on its triangles
// In the meshes every plant part carries its root (UV2, in the patch) and a number (COLOR.a): where
// only half of the plants have room, those with a number above 0.5 are not there.

#include "wind.gdshaderinc"

global uniform float rain_amount;
global uniform vec4 pp0;
global uniform vec4 pp1;
global uniform vec4 pp2;
global uniform vec4 pp3;
global uniform vec4 pp4;

uniform sampler2D field : filter_linear, repeat_disable;
uniform sampler2D tread : filter_linear, repeat_disable;
uniform sampler2D heights : filter_nearest, repeat_disable;
uniform vec2 org;
// plants numbered 0 stand out to x metres, those numbered w to y metres, those numbered 1 to z
uniform vec4 reach = vec4(15.0, 6.5, 4.5, 0.6);

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
	p = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)) * p;
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}

vec3 unit(vec3 a, vec3 other) {
	float l = dot(a, a);
	return l > 1e-10 ? a * inversesqrt(l) : other;
}

vec4 field_at(vec2 p) {
	return textureLod(field, ((p - org) * 2.0 + 0.5) / vec2(textureSize(field, 0)), 0.0);
}

vec4 tread_at(vec2 p) {
	return textureLod(tread, (p - org) * 4.0 / vec2(textureSize(tread, 0)), 0.0);
}

// height, and the slope along x and z
vec3 ground_at(vec2 p) {
	ivec2 n = textureSize(heights, 0);
	vec2 g = clamp((p - org) * 2.0, vec2(0.0), vec2(n - 2) + 0.999);
	ivec2 i = ivec2(g);
	vec2 f = g - vec2(i);
	float h10 = texelFetch(heights, i + ivec2(1, 0), 0).r;
	float h01 = texelFetch(heights, i + ivec2(0, 1), 0).r;
	if (f.x + f.y <= 1.0) {
		float h00 = texelFetch(heights, i, 0).r;
		vec2 s = vec2(h10 - h00, h01 - h00);
		return vec3(h00 + dot(s, f), s * 2.0);
	}
	float h11 = texelFetch(heights, i + ivec2(1, 1), 0).r;
	vec2 s2 = vec2(h11 - h01, h11 - h10);
	return vec3(h11 - dot(s2, 1.0 - f), s2 * 2.0);
}

// how far a plant with this number can be seen: they go one by one, never all at a line
float seen(float id, float dist) {
	float far = id < reach.w ? mix(reach.x, reach.y, id / reach.w) : mix(reach.y, reach.z, (id - reach.w) / max(0.001, 1.0 - reach.w));
	return 1.0 - smoothstep(far * 0.86, far, dist);
}

// a boot in the grass right now: direction away from it, and how much
vec3 boot(vec3 root, vec4 p) {
	vec2 d = root.xz - p.xz;
	float l = length(d);
	return vec3(d / max(l, 0.03), smoothstep(0.55, 0.1, l) * step(abs(root.y - p.y), 1.2));
}

vec3 boots(vec3 root) {
	vec3 a = boot(root, pp0);
	vec3 b = boot(root, pp1);
	vec3 c = boot(root, pp2);
	vec3 d = boot(root, pp3);
	vec3 e = boot(root, pp4);
	a = b.z > a.z ? b : a;
	c = d.z > c.z ? d : c;
	a = e.z > a.z ? e : a;
	return c.z > a.z ? c : a;
}

// lays a stem down towards dir
vec3 lay(vec3 rel, vec2 dir, float a) {
	rel.xz += dir * rel.y * a * 0.9;
	rel.y *= 1.0 - 0.78 * a;
	return rel;
}

// a stem bows further the higher up it, and comes down as it bows
vec3 bow(vec3 rel, vec2 root, float k) {
	vec2 l = wind_lean(root) * k * 0.42;
	rel.xz += l * rel.y;
	rel.y *= 1.0 - 0.45 * dot(l, l);
	return rel;
}
