#[versions]

plain = "";
count = "#define COUNT";

#[compute]
#version 450
#VERSION_DEFINES
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 0) uniform image2D color_image;
layout(push_constant, std430) uniform Params {
	vec2 size;
	vec2 pad;
} p;
#ifdef COUNT
layout(std430, set = 0, binding = 1) restrict buffer Tally {
	uint broken;
	uint glaring;
	uint last;
	uint below;
} tally;
#endif

bool broken(vec3 c) {
	uvec3 e = floatBitsToUint(c) & uvec3(0x7f800000u);
	return e.x == 0x7f800000u || e.y == 0x7f800000u || e.z == 0x7f800000u;
}

bool bad(vec3 c) {
	return broken(c) || min(c.r, min(c.g, c.b)) < -0.0005;
}

void main() {
	ivec2 uv = ivec2(gl_GlobalInvocationID.xy);
	ivec2 sz = ivec2(p.size);
	if (uv.x >= sz.x || uv.y >= sz.y) {
		return;
	}
	vec4 c = imageLoad(color_image, uv);
	if (bad(c.rgb)) {
#ifdef COUNT
		if (broken(c.rgb)) {
			atomicAdd(tally.broken, 1u);
		} else {
			atomicAdd(tally.below, 1u);
		}
		tally.last = (uint(uv.y) << 16) | uint(uv.x);
#endif
		// looks farther and farther away until something good turns up
		vec3 acc = vec3(0.0);
		float n = 0.0;
		for (int r = 1; r <= 32 && n < 0.5; r *= 2) {
			for (int y = -1; y <= 1; y++) {
				for (int x = -1; x <= 1; x++) {
					vec3 q = imageLoad(color_image, clamp(uv + ivec2(x, y) * r, ivec2(0), sz - 1)).rgb;
					if (!bad(q)) {
						acc += clamp(q, vec3(0.0), vec3(60000.0));
						n += 1.0;
					}
				}
			}
		}
		c.rgb = n > 0.0 ? acc / n : vec3(0.0);
		imageStore(color_image, uv, c);
	} else if (max(c.r, max(c.g, c.b)) > 60000.0 || min(c.r, min(c.g, c.b)) < 0.0) {
#ifdef COUNT
		if (max(c.r, max(c.g, c.b)) > 60000.0) {
			atomicAdd(tally.glaring, 1u);
		}
#endif
		c.rgb = clamp(c.rgb, vec3(0.0), vec3(60000.0));
		imageStore(color_image, uv, c);
	}
}
