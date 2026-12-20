shader_type spatial;
// Terrain: mud, grass, leaf litter and asphalt blended by vertex colour (r, g, b, a),
// puddles from UV2.x with rain ripples, deep sucking mud from UV2.y.
// The surfaces are the hand-made textures in assets/textures (albedo + roughness, normal map),
// each read at two sizes and turned so the tiling never lines up.

global uniform float rain_amount;

uniform sampler2D grass_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mud_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D litter_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D litter_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// metres per texture tile
uniform vec4 tile = vec4(2.0, 1.7, 1.9, 2.6);
uniform vec3 grass_tint : source_color = vec3(1.0);
uniform vec3 litter_tint : source_color = vec3(1.0);

varying vec3 wpos;
varying vec3 wnorm;
varying vec4 mask;
varying float puddle;
varying float deep;

float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}

// small lumps in the mud, in metres; the grid is turned so its squares never line up with the view
float lumps(vec2 p) {
	vec2 q = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)) * p;
	return vnoise2(q * 9.0) * 0.008 + vnoise2(q * 31.0 + 5.3) * 0.0028;
}

vec2 ripple(vec2 p, float cell, float speed) {
	vec2 id = floor(p / cell);
	vec2 f = p / cell - id;
	vec2 acc = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 c = o + vec2(hash2(id + o), hash2(id + o + 17.1));
			float t = fract(TIME * speed + hash2(id + o + 3.3));
			vec2 d = f - c;
			float dist = length(d) * cell;
			float w = dist - t * 0.15;
			float ring = sin(clamp(w * 180.0, -3.14159, 3.14159)) * smoothstep(0.025, 0.0, abs(w)) * (1.0 - t);
			acc += normalize(d + vec2(1e-4)) * ring;
		}
	}
	return acc;
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	mask = COLOR;
	puddle = UV2.x;
	deep = UV2.y;
}

// slow, soft swells in deep mud, in metres
float sludge(vec2 p) {
	return vnoise2(p * 2.6) * 0.035 + vnoise2(p * 7.3 + 3.1) * 0.012;
}

// a texture at two sizes, the second turned and shifted; k mixes them
vec4 two(sampler2D t, vec2 p, float size, float k) {
	vec4 a = texture(t, p / size);
	vec4 b = texture(t, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / (size * 2.3) + vec2(0.37, 0.71));
	return mix(a, b, k);
}

vec2 nxy(sampler2D t, vec2 p, float size) {
	return texture(t, p / size).rg * 2.0 - 1.0;
}

void fragment() {
	vec2 p = wpos.xz;
	float n1 = vnoise2(p * 0.35);
	float n2 = vnoise2(p * 2.2);
	float n3 = vnoise2(p * 9.0);
	float n4 = vnoise2(p * 31.0);
	float k = smoothstep(0.3, 0.7, vnoise2(p * 0.18 + 3.7)) * 0.6;
	vec4 g = two(grass_col, p, tile.x, k);
	vec4 md = two(mud_col, p, tile.y, k);
	vec4 lv = two(litter_col, p, tile.z, k);
	vec4 rd = two(road_col, p, tile.w, k);
	// a slow wash of colour over each, so a meadow is not one even green
	g.rgb *= grass_tint * mix(vec3(0.85, 0.9, 0.85), vec3(1.15, 1.08, 0.9), n1);
	lv.rgb *= litter_tint * (0.85 + 0.3 * n1);
	md.rgb *= 0.9 + 0.2 * n2;
	// height blend: litter and grass sit on top of the mud, so their edges are ragged, not smeared
	vec4 m = mask / max(0.001, mask.r + mask.g + mask.b + mask.a);
	vec4 hgt = m + vec4(0.0, dot(g.rgb, vec3(1.2)), dot(lv.rgb, vec3(1.0)), 0.05) * 0.6;
	float mx = max(max(hgt.x, hgt.y), max(hgt.z, hgt.w)) - 0.22;
	vec4 w = max(hgt - mx, vec4(0.0));
	w /= max(0.0001, w.x + w.y + w.z + w.w);
	vec3 col = md.rgb * w.r + g.rgb * w.g + lv.rgb * w.b + rd.rgb * w.a;
	float rough = md.a * w.r + g.a * w.g + lv.a * w.b + rd.a * w.a;
	vec2 tn = nxy(mud_nrm, p, tile.y) * w.r + nxy(grass_nrm, p, tile.x) * w.g + nxy(litter_nrm, p, tile.z) * w.b + nxy(road_nrm, p, tile.w) * w.a;
	float wet = rain_amount;
	rough = mix(rough, rough * 0.5, wet);
	col *= mix(1.0, 0.75, wet * (w.r + w.a));
	m = w;
	// deep mud: dark, glossy sludge
	float dk = smoothstep(0.05, 0.6, deep);
	vec3 slime = mix(vec3(0.07, 0.042, 0.022), vec3(0.13, 0.075, 0.036), n3) * (0.85 + 0.3 * n4);
	slime = mix(slime, md.rgb * 0.6, 0.35);
	col = mix(col, slime, dk * 0.85);
	rough = mix(rough, mix(0.3, 0.1, wet), dk);
	float pd = smoothstep(0.5, 0.62, puddle + (n2 - 0.5) * 0.3);
	col = mix(col, col * 0.35 + vec3(0.01, 0.012, 0.014), pd);
	rough = mix(rough, 0.03, pd);
	vec2 rip = (ripple(p, 0.33, 1.1) + ripple(p + 7.7, 0.21, 1.37)) * wet * pd;
	// texture relief (image up the tile = -z in the world); flattened under water and in the sludge
	vec3 bump = vec3(tn.x, 0.0, -tn.y) * 0.9 * (1.0 - pd) * (1.0 - dk * 0.7);
	if (dk > 0.001) {
		float s0 = sludge(p);
		vec2 ss = vec2(sludge(p + vec2(0.02, 0.0)) - s0, sludge(p + vec2(0.0, 0.02)) - s0) / 0.02;
		bump += vec3(-ss.x, 0.0, -ss.y) * dk * (1.0 - pd);
	}
	vec3 nrm = wnorm + bump + vec3(rip.x, 0.0, rip.y) * 0.5;
	nrm = dot(nrm, nrm) > 1e-12 ? normalize(nrm) : vec3(0.0, 1.0, 0.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(nrm, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.07, 1.0);
	SPECULAR = 0.5;
}
