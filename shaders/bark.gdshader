shader_type spatial;
// Bark from the hand-made textures (assets/textures/bark_*): albedo + roughness, normal map.
// Moss creeps up the shady north side and sits on the tops of big limbs; rain darkens and wets it.
// Vertex colour r = how much light gets there (a hollow, a crack), a = how much a branch sways with
// the leaves.

#include "wind.gdshaderinc"

global uniform float rain_amount;

uniform sampler2D bark_col : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D bark_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D moss_col : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D moss_nrm : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float moss_amount = 1.0;
uniform float moss_height = 2.6;
uniform float sway = 0.06;
uniform float uv_scale = 1.0;
uniform float stands = 1.0;       // 0: a log, a stump, a post: no wind moves it

varying vec3 wn;
varying float lh;
varying float vsway;
varying float shade;

void vertex() {
	lh = VERTEX.y;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vsway = COLOR.a;
	shade = COLOR.r;
	if (stands > 0.0) {
		// the trunk bends with the crown it carries (see leafcard.gdshader)
		vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 off = wind_plant(w, MODEL_MATRIX[3].xyz, sway * COLOR.a, 0.0) * stands;
		VERTEX += (inverse(MODEL_MATRIX) * vec4(off, 0.0)).xyz;
	}
}

void fragment() {
	vec2 uv = UV * uv_scale;
	vec4 c = texture(bark_col, uv);
	vec3 col = c.rgb * tint;
	float rough = c.a;
	vec3 nm = texture(bark_nrm, uv).rgb;
	// moss: north (-z) side low on the trunk, and on the upper faces of thick limbs
	vec4 mc = texture(moss_col, uv * 0.8 + vec2(0.31, 0.17));
	float m_noise = texture(moss_col, uv * 0.23).g * 4.0;
	float side = clamp(-wn.z * 0.7 + 0.15, 0.0, 1.0) * smoothstep(moss_height, 0.2, lh);
	float tops = smoothstep(0.45, 0.85, wn.y) * 0.8;
	float moss = smoothstep(0.35, 0.75, (side + tops) * (0.6 + m_noise * 0.8)) * moss_amount;
	col = mix(col, mc.rgb, moss);
	nm = mix(nm, texture(moss_nrm, uv * 0.8 + vec2(0.31, 0.17)).rgb, moss);
	rough = mix(rough, 0.8, moss);
	float wet = rain_amount;
	col *= mix(1.0, 0.72, wet);
	float dark = clamp(shade, 0.0, 1.0);
	ALBEDO = col * dark;
	AO = dark;
	AO_LIGHT_AFFECT = 0.6;
	ROUGHNESS = max(mix(rough, rough * 0.55, wet), 0.08);
	SPECULAR = 0.35 * dark;
	NORMAL_MAP = nm;
	NORMAL_MAP_DEPTH = 1.0;
}
