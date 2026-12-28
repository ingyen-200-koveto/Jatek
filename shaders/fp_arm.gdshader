shader_type spatial;
// The first-person hands and sleeves: painted textures (tools/blender/hand_paint.py and
// sleeve_paint.py), the outfit's own colour, and the rain: cloth darkens as it soaks, rubber and
// skin turn glossy and beads of water sit on them.
// Vertex colour of the sleeves: r = how deep in a fold (0 dark), g = part (0 cloth, 0.5 strap,
// 1 press stud).

global uniform float rain_amount;

uniform sampler2D col_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float gain = 1.0;            // brings the texture's mid grey up to 1
uniform float relief = 1.0;
uniform bool folds = false;          // the vertex colours are there
uniform float soak = 0.35;           // how much cloth darkens in the rain
uniform vec2 span = vec2(300.0, 300.0);   // millimetres in one texture
uniform float bead_k = 1.0;
uniform vec2 fat = vec2(0.0);             // fuller than the mesh was made: the hand and the forearm (metres)
uniform vec2 band = vec2(-1.0, -1.0);     // a reflecting tape round the sleeve (millimetres from its edge)

// The upper arm (FpHand._upper_mesh): a straight tube behind the forearm, bent over the elbow to the shoulder.
// xyz: where that is, in the forearm's space; w: how long the tube is, 0 for everything else.
instance uniform vec4 bend = vec4(0.0);

varying vec4 vc;

float h21(vec2 p) {
	return fract(sin(dot(p, vec2(41.7, 289.3))) * 43758.5453);
}

// one layer of drops: xy = slope of the water, z = how much of a drop is here
vec3 beads(vec2 mm, float cell, float seed) {
	vec2 g = mm / cell;
	vec2 id = floor(g);
	float a = h21(id + seed);
	float b = h21(id + seed + 7.7);
	float life = fract(TIME * 0.045 * (0.6 + a) + b);
	float r = mix(0.10, 0.34, h21(id + seed + 3.1)) * smoothstep(0.0, 0.35, life) * smoothstep(1.0, 0.97, life);
	r *= step(h21(id + seed + 11.0), 0.62 * rain_amount);
	vec2 c = vec2(0.5) + (vec2(a, b) - 0.5) * 0.3;
	vec2 d = fract(g) - c;
	float l = length(d) / max(r, 1e-3);
	float in_k = smoothstep(1.0, 0.8, l) * step(1e-3, r);
	return vec3(d / max(r, 1e-3) * in_k, in_k);
}

void vertex() {
	vc = folds ? COLOR : vec4(1.0, 0.0, 0.0, 1.0);
	// (the glove's cuff ends 66 mm behind the wrist: from there the arm swells out)
	VERTEX += NORMAL * mix(fat.x, fat.y, smoothstep(0.066, 0.150, VERTEX.z));
	if (bend.w > 0.0) {
		float t = CUSTOM0.x;
		vec3 p0 = vec3(0.0, 0.0, VERTEX.z - t * bend.w);
		vec3 p1 = p0 + vec3(0.0, 0.0, min(0.07, 0.4 * distance(bend.xyz, p0)));
		vec3 mid = mix(mix(p0, p1, t), mix(p1, bend.xyz, t), t);
		vec3 on = normalize(mix(p1 - p0, bend.xyz - p1, t));
		// the shortest turn from the forearm's way into this one
		vec3 w = vec3(-on.y, on.x, 0.0);
		float k = 1.0 / max(1.0 + on.z, 0.05);
		vec3 o = vec3(VERTEX.xy, 0.0);
		VERTEX = mid + o * on.z + cross(w, o) + w * dot(w, o) * k;
		NORMAL = NORMAL * on.z + cross(w, NORMAL) + w * dot(w, NORMAL) * k;
		TANGENT = TANGENT * on.z + cross(w, TANGENT) + w * dot(w, TANGENT) * k;
		BINORMAL = BINORMAL * on.z + cross(w, BINORMAL) + w * dot(w, BINORMAL) * k;
	}
}

void fragment() {
	vec3 col = texture(col_tex, UV).rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	vec2 n = texture(nrm_tex, UV).rg * 2.0 - 1.0;
	float strap = step(0.25, vc.g) * step(vc.g, 0.75);
	float stud = step(0.75, vc.g);
	col *= tint * gain;
	// deep in a fold it is darker and duller
	float fold = folds ? mix(0.45, 1.06, smoothstep(0.05, 0.75, vc.r)) : 1.0;
	col *= fold;
	float wetk = orm.b * rain_amount;
	col *= mix(1.0, 1.0 - soak, (1.0 - orm.b) * rain_amount);
	float rough = mix(orm.g, orm.g * 0.42, wetk);
	float metal = 0.0;
	col *= mix(1.0, 0.86, strap);
	if (stud > 0.5) {
		col = vec3(0.5, 0.48, 0.43);
		rough = 0.32;
		metal = 0.9;
		n = vec2(0.0);
		orm.r = 1.0;
	}
	vec2 mm = UV * span;
	if (band.y > 0.0) {
		float along = (1.0 - UV.y) * span.y;        // from the sleeve's edge towards the elbow
		float w = fwidth(along) + 0.05;
		float on = smoothstep(band.x - w, band.x + w, along) * smoothstep(band.y + w, band.y - w, along);
		// the cloth is a little darker where the tape's edge lies on it
		col *= 1.0 - 0.35 * (1.0 - on) * smoothstep(band.x - 2.5, band.x, along) * smoothstep(band.y + 2.5, band.y, along);
		float weave = 0.5 + 0.5 * sin(mm.x * 5.0) * sin(mm.y * 5.0);
		weave = mix(0.5, weave, 1.0 - smoothstep(0.3, 1.2, w * 3.0));
		// a lamp beside your eyes comes straight back from it
		col = mix(col, vec3(0.92, 0.95, 0.93) * (0.86 + 0.2 * weave) * mix(0.7, 1.05, fold), on);
		rough = mix(rough, 0.45, on);
		n *= 1.0 - 0.6 * on;
	}
	vec3 w = beads(mm, 6.5, 0.0) + beads(mm + 3.7, 3.4, 19.0) * 0.8;
	float wk = clamp(w.z, 0.0, 1.0) * orm.b * bead_k * (1.0 - stud);
	n = mix(n * relief, w.xy * 0.85, wk);
	rough = mix(rough, 0.09, wk);
	col *= mix(1.0, 0.82, wk);
	ALBEDO = col;
	NORMAL_MAP = vec3(n * 0.5 + 0.5, 1.0);
	ROUGHNESS = clamp(rough, 0.09, 1.0);
	METALLIC = metal;
	SPECULAR = mix(0.28, 0.5, max(orm.b, stud));
	AO = orm.r * (folds ? mix(0.35, 1.0, smoothstep(0.0, 0.7, vc.r)) : 1.0);
	AO_LIGHT_AFFECT = 0.35;
}
