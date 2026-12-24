// Shared body of surface.gdshader (one-sided) and surface_2s.gdshader (both sides, the caravan shell).

global uniform float rain_amount;

uniform sampler2D col_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float tiles = 1.0;
uniform float rough_mul = 1.0;
uniform float metal = 0.0;
uniform float bump = 1.0;
uniform float outdoor = 1.0;
uniform bool use_vertex_color = false;
uniform float panel = 0.0;
// the Csigabusz's livery, laid on by height in metres: teal below, a rust belt, cream above, a
// pale roof. Only the outer skin: the inside skin carries a warm vertex colour and keeps it.
uniform bool livery = false;
uniform vec3 liv_low : source_color = vec3(0.24, 0.48, 0.45);
uniform vec3 liv_belt : source_color = vec3(0.72, 0.3, 0.12);
uniform vec3 liv_high : source_color = vec3(0.91, 0.87, 0.75);
uniform vec3 liv_roof : source_color = vec3(0.86, 0.86, 0.83);
uniform vec4 liv_y = vec4(1.2, 1.42, 2.97, 0.0);
instance uniform int grain_axis = 0;
// >= 0 overrides grain_axis: for MultiMesh pickets and rails, which can't carry instance uniforms
uniform int grain_fixed = -1;

varying vec3 op;
varying vec3 on;
varying vec3 vcol;

void vertex() {
	// in metres even when the object (or a MultiMesh instance) is scaled
	op = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	on = NORMAL;
	vcol = COLOR.rgb;
}

void fragment() {
	vec3 w = pow(abs(on), vec3(6.0));
	w /= max(w.x + w.y + w.z, 1e-4);
	vec3 p = op * tiles;
	int g = grain_fixed >= 0 ? grain_fixed : grain_axis;
	vec2 uvx = g == 1 ? p.yz : p.zy;
	vec2 uvy = g == 2 ? p.zx : p.xz;
	vec2 uvz = g == 1 ? p.yx : p.xy;
	vec4 c = texture(col_tex, uvx) * w.x + texture(col_tex, uvy) * w.y + texture(col_tex, uvz) * w.z;
	vec2 nx = texture(nrm_tex, uvx).rg * 2.0 - 1.0;
	vec2 ny = texture(nrm_tex, uvy).rg * 2.0 - 1.0;
	vec2 nz = texture(nrm_tex, uvz).rg * 2.0 - 1.0;
	// each map's x goes along its first axis, its y up the image (against its second axis)
	vec3 dx = g == 1 ? vec3(0.0, nx.x, -nx.y) : vec3(0.0, -nx.y, nx.x);
	vec3 dy = g == 2 ? vec3(-ny.y, 0.0, ny.x) : vec3(ny.x, 0.0, -ny.y);
	vec3 dz = g == 1 ? vec3(-nz.y, nz.x, 0.0) : vec3(nz.x, -nz.y, 0.0);
	vec3 d = (dx * w.x + dy * w.y + dz * w.z) * bump;
	vec3 col = c.rgb * tint;
	// on a sliver thinner than a pixel the vertex colour runs on past the edge: never below black or above white
	vec3 v = clamp(vcol, 0.0, 1.0);
	if (livery && v.r - v.b < 0.08) {
		float y = op.y;
		float e = 0.004;
		vec3 lc = mix(liv_low, liv_belt, smoothstep(liv_y.x - e, liv_y.x + e, y));
		lc = mix(lc, liv_high, smoothstep(liv_y.y - e, liv_y.y + e, y));
		// a thin cream line under the belt and a dark one over the skirt
		lc = mix(lc, liv_high, (1.0 - smoothstep(0.012, 0.016, abs(y - (liv_y.x - 0.05)))) * 0.9);
		lc = mix(lc, lc * 0.55, 1.0 - smoothstep(0.6, 0.62, y));
		lc = mix(lc, liv_roof, smoothstep(liv_y.z - e, liv_y.z + e, y) * smoothstep(0.3, 0.7, on.y));
		col = c.rgb * lc;
	}
	if (use_vertex_color) {
		col *= v;
	}
	float rough = c.a * rough_mul;
	if (panel > 0.0) {
		// sheet seams across the length, a row of rivets down each, and a lap line every 0.5 m up
		float sx = abs(fract(op.x / panel + 0.5) - 0.5) * panel;
		float ends = 1.0 - smoothstep(0.55, 0.85, abs(on.x));
		float seam = smoothstep(0.006, 0.0015, sx) * ends;
		float along = abs(on.z) > 0.5 ? op.y : op.z;
		float rv = length(vec2(sx - 0.012, (fract(along / 0.06) - 0.5) * 0.06));
		float rivet = smoothstep(0.0055, 0.0035, rv) * ends;
		col *= 1.0 - 0.45 * seam;
		col = mix(col, col * 1.12 + 0.02, rivet);
		rough = mix(rough, 0.25, rivet);
		d += vec3(sign(fract(op.x / panel + 0.5) - 0.5) * seam * 0.6, 0.0, 0.0);
		vec3 rd = vec3(sx - 0.012, (fract(along / 0.06) - 0.5) * 0.06, 0.0);
		d += vec3(rd.x, rd.y, 0.0) / max(rv, 1e-4) * rivet * 0.5;
		// dirt run down below the seams and towards the bottom
		float run = smoothstep(0.03, 0.0, sx) * smoothstep(0.6, 0.0, op.y) * 0.25;
		col *= 1.0 - run - smoothstep(0.35, 0.0, op.y) * 0.25;
	}
	float wet = rain_amount * outdoor;
	col *= mix(1.0, 0.8, wet * (1.0 - metal));
	vec3 n = on + d;
	n = dot(n, n) > 1e-12 ? normalize(n) : vec3(0.0, 1.0, 0.0);
	if (!FRONT_FACING) {
		n = -n;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(MODEL_NORMAL_MATRIX * n, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = clamp(mix(rough, rough * 0.6, wet), 0.08, 1.0);
	METALLIC = metal;
}
