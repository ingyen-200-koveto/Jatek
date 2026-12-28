// Terrain: mud, grass, leaf litter and asphalt blended by vertex colour (r, g, b, a),
// how wet the place is from UV2.x, deep sucking mud from UV2.y, and a farm track with two wheel ruts
// from UV (metres from its middle, metres along it; its direction is the tangent).
// The surfaces are the hand-made textures in assets/textures (albedo + roughness, normal map; the
// mud has its height instead of roughness), each laid twice so the tiling never lines up.
// Water is not a painted spot: it stands at a level and fills whatever lies lower, the hollows
// between the clods, the boot prints and the ruts.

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
uniform float gauge = 0.65;      // from the middle of a track to each rut
uniform sampler2D tread : filter_linear, repeat_disable, hint_default_black;   // see Cover
uniform vec2 org;

varying vec3 wpos;
varying vec3 wnorm;
#ifdef BAKED
// the valley: flat grids that take their shape and what they are made of from maps, a point every
// half metre (tools/volgy.py)
uniform sampler2D heights : filter_nearest, repeat_disable;
uniform sampler2D made : filter_linear_mipmap, repeat_disable;       // mud, grass, leaves, road
uniform sampler2D wetness : filter_linear_mipmap, repeat_disable;    // puddle, deep mud, puddle with the ruts' water, ploughed
uniform vec2 plough_dir = vec2(0.7792, 0.6268);     // along the furrows
uniform sampler2D tracks : filter_linear, repeat_disable;     // as UV and TANGENT of the small maps
uniform sampler2D under : filter_linear, repeat_disable, hint_default_black;   // how deep under water, and a brook's stony bed
uniform sampler2DArray hullam : filter_linear_mipmap, repeat_enable;           // the waves over it (tools/hullam.py)
#ifdef HOLE
uniform vec4 hole = vec4(0.0);   // its middle and half its size
#endif
#else
varying vec4 mask;
varying float puddle;
varying float deep;
varying vec2 track;
varying vec3 tdir;
#endif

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

#ifdef BAKED
float land(ivec2 i) {
	return texelFetch(heights, clamp(i, ivec2(0), textureSize(heights, 0) - 1), 0).r;
}

void vertex() {
	// VERTEX.y: how far the skirt round each grid hangs down (it hides the seams between coarse and
	// fine); UV.x: the grid's step in half metres
	wpos = MODEL_MATRIX[3].xyz + VERTEX;
	ivec2 i = ivec2(round((wpos.xz - org) * 2.0));
	int e = int(UV.x + 0.5);
	wpos.y = land(i);
	wnorm = normalize(vec3(land(i - ivec2(e, 0)) - land(i + ivec2(e, 0)), float(e), land(i - ivec2(0, e)) - land(i + ivec2(0, e))));
	VERTEX.y += wpos.y - MODEL_MATRIX[3].y;
	NORMAL = wnorm;
}
#else
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	mask = COLOR;
	puddle = UV2.x;
	deep = UV2.y;
	track = UV;
	tdir = TANGENT;
}
#endif

// the two ruts of a track in metres: worn flat at the bottom, the mud squeezed up beside them,
// deeper where the ground was soft
float ruts(float lat, float al) {
	float side = lat < 0.0 ? 3.0 : 11.0;
	float r = abs(abs(lat) - gauge + 0.12 * (vnoise2(vec2(al * 0.7, side)) - 0.5) + 0.3 * (vnoise2(vec2(al * 0.17, side + 0.4 * sign(lat))) - 0.5));
	float soft = 0.4 + 0.95 * vnoise2(vec2(al * 0.4 + 3.0, side));
	float q = r / 0.145;
	float e = (r - 0.235) / 0.07;
	return soft * (0.034 * exp(-e * e) - 0.07 * exp(-q * q * q * q));
}

#ifdef BAKED
// a ploughed field: slice after slice turned over, in metres, broken into clods along the way
// q: across the furrows, along them
float furrow(vec2 q) {
	float s = q.x / 0.52 + 0.30 * (vnoise2(vec2(q.y * 0.22, 1.7)) - 0.5);
	float id = floor(s);
	float f = s - id;
	float slice = smoothstep(0.0, 0.66, f) * smoothstep(1.0, 0.74, f);
	float clod = vnoise2(vec2(q.y * 2.7 + id * 5.3, id * 3.1 + f * 1.6)) * 0.62 + vnoise2(vec2(q.y * 8.1 - id * 2.7, id * 1.9 + f * 4.4)) * 0.38;
	return slice * (0.052 + 0.085 * clod);
}
#endif

#ifdef BAKED
// stones worn round by the water, lying about in cells of this size, `many` of every hundred taken: xy how their
// tops slope, z how high there (0: none), w which stone it is
vec4 stones(vec2 p, float size, float many) {
	vec2 q = p / size;
	vec2 i = floor(q);
	vec2 f = q - i;
	vec4 top = vec4(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			float h = hash2(i + o);
			if (h > many) {
				continue;
			}
			float h2 = hash2(i + o + 31.7);
			vec2 d = f - o - 0.2 - 0.6 * vec2(fract(h * 7.31), h2);
			// each is long one way, and as big as it happens to be
			float t = h2 * 6.283;
			vec2 u = vec2(cos(t), sin(t));
			vec2 e = vec2(dot(d, u), dot(d, vec2(-u.y, u.x)) * (1.15 + 0.6 * fract(h * 23.7))) / (0.30 + 0.24 * fract(h2 * 11.3));
			float l = dot(e, e);
			float z = 1.0 - l * (0.35 + 0.65 * l);
			if (z > top.z) {
				top = vec4((u * e.x + vec2(-u.y, u.x) * e.y) * (0.30 + 1.1 * l), z, fract(h * 17.3 + h2));
			}
		}
	}
	return top;
}
#endif

// slow, soft swells in deep mud, in metres
float sludge(vec2 p) {
	return vnoise2(p * 2.6) * 0.035 + vnoise2(p * 7.3 + 3.1) * 0.012;
}

// a texture laid twice, the second time turned, shifted and a little larger. k picks between them in
// patches with narrow seams, so the pattern never repeats and never shows double.
const mat2 TURN = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));

vec4 two(sampler2D t, vec2 p, float size, float k) {
	vec4 a = texture(t, p / size);
	vec4 b = texture(t, TURN * p / (size * 1.17) + vec2(0.37, 0.71));
	return mix(a, b, smoothstep(0.44, 0.56, k + dot(b.rgb - a.rgb, vec3(0.35))));
}

vec2 nxy(sampler2D t, vec2 p, float size, float k) {
	vec2 a = texture(t, p / size).rg * 2.0 - 1.0;
	vec2 b = (texture(t, TURN * p / (size * 1.17) + vec2(0.37, 0.71)).rg * 2.0 - 1.0);
	b.y = -b.y;
	b = b * TURN;
	b.y = -b.y;
	return mix(a, b, smoothstep(0.44, 0.56, k));
}

void fragment() {
#ifdef HOLE
	if (all(lessThan(abs(wpos.xz - hole.xy), hole.zw))) {
		discard;
	}
#endif
	vec2 p = wpos.xz;
#ifdef BAKED
	vec2 at = ((p - org) * 2.0 + 0.5) / vec2(textureSize(made, 0));
	vec4 mask = texture(made, at);
	vec4 wt = texture(wetness, at);
	float puddle = wt.b;
	float deep = wt.g;
	vec4 tk = texture(tracks, at);
	vec2 track = tk.xy;
	vec3 tdir = vec3(tk.z, 0.0, tk.w);
	vec2 un = texture(under, at).rg;
	float sunk = un.r * 0.85 - 0.25;                       // metres under the open water (below 0: over it)
	float dry = 1.0 - smoothstep(-0.05, 0.0, sunk);        // (what stands on the land in puddles ends at its edge)
	puddle *= dry;
	deep *= mix(0.45, 1.0, dry);
	float td = dot(tdir, tdir);
	tdir = td > 1e-6 ? tdir * inversesqrt(td) : vec3(1.0, 0.0, 0.0);
#endif
	float n1 = vnoise2(p * 0.35);
	float n2 = vnoise2(p * 2.2);
	float n3 = vnoise2(p * 9.0);
	float n4 = vnoise2(p * 31.0);
	float k = vnoise2(TURN * p * 0.55 + 3.7) * 0.75 + n2 * 0.25;
	vec4 g = two(grass_col, p, tile.x, k);
	vec4 md = two(mud_col, p, tile.y, k);
	vec4 lv = two(litter_col, p, tile.z, k);
	vec4 rd = two(road_col, p, tile.w, k);
	// a slow wash of colour over each, so a meadow is not one even green
	g.rgb *= grass_tint * mix(vec3(0.85, 0.9, 0.85), vec3(1.15, 1.08, 0.9), n1);
	// near the eye the blades stand on it: what shows between them is the shaded thatch
	float eye = distance(wpos, CAMERA_POSITION_WORLD);
	float away = smoothstep(4.0, 17.0, eye);
	g.rgb = mix(g.rgb * vec3(0.5, 0.56, 0.42), g.rgb, away);
	lv.rgb *= litter_tint * (0.85 + 0.3 * n1) * mix(1.0, 0.7, rain_amount);
	md.rgb *= 0.9 + 0.2 * n2;
	vec2 lat = vec2(-tdir.z, tdir.x);
	float on = smoothstep(2.1, 1.7, abs(track.x));
#ifdef BAKED
	on *= smoothstep(0.45, 0.15, mask.a);      // carts leave no ruts in the metalled places
#endif
	float rut = 0.0;
	float rut_s = 0.0;
	if (on > 0.0) {
		rut = ruts(track.x, track.y) * on;
		rut_s = (ruts(track.x + 0.012, track.y) * on - rut) / 0.012;
	}
	float worn = smoothstep(-0.008, -0.03, rut);
	// where many boots have gone the thatch is broken and the soil shows
	float trod = texture(tread, (p - org) * 4.0 / vec2(textureSize(tread, 0))).g;
	g.rgb = mix(g.rgb, md.rgb * 0.75, trod * (0.25 + 0.35 * n3) * (1.0 - away));
	// height blend: litter and grass sit on top of the mud, so their edges are ragged, not smeared
	vec4 m = mask / max(0.001, mask.r + mask.g + mask.b + mask.a);
	m.g *= 1.0 - worn;
	m.b *= 1.0 - 0.8 * worn;
	m.r += worn + 0.001;
	vec4 hgt = m + vec4((md.a - 0.47) * 0.5, dot(g.rgb, vec3(1.2)) * 0.6, dot(lv.rgb, vec3(1.0)) * 0.6, 0.03);
	float mx = max(max(hgt.x, hgt.y), max(hgt.z, hgt.w)) - 0.22;
	vec4 w = max(hgt - mx, vec4(0.0));
	w /= max(0.0001, w.x + w.y + w.z + w.w);
	float wet = rain_amount;
	// the mud's hollows keep a film of water, its crowns dry first
	float md_rough = mix(mix(0.55, 0.34, wet), mix(0.92, 0.72, wet), smoothstep(0.34, 0.74, md.a));
	vec3 col = md.rgb * w.r + g.rgb * w.g + lv.rgb * w.b + rd.rgb * w.a;
	float rough = md_rough * w.r + g.a * mix(1.0, mix(0.5, 0.86, 1.0 - away), wet) * w.g + (lv.a * w.b + rd.a * w.a) * mix(1.0, 0.5, wet);
	vec2 tn = nxy(mud_nrm, p, tile.y, k) * 1.25 * w.r + nxy(grass_nrm, p, tile.x, k) * w.g * mix(0.5, 1.0, away) + nxy(litter_nrm, p, tile.z, k) * w.b + nxy(road_nrm, p, tile.w, k) * w.a;
	col *= mix(1.0, 0.75, wet * (w.r + w.a));
	m = w;
	float till = 0.0;
	vec2 till_s = vec2(0.0);
#ifdef BAKED
	if (wt.a > 0.01) {
		vec2 cr = vec2(-plough_dir.y, plough_dir.x);
		vec2 q = vec2(dot(p, cr), dot(p, plough_dir));
		// (seen from afar the furrows run together)
		float fine = wt.a * smoothstep(0.30, 0.07, max(fwidth(q.x), 0.35 * fwidth(q.y)));
		till = furrow(q);
		till_s = cr * (furrow(q + vec2(0.03, 0.0)) - till) + plough_dir * (furrow(q + vec2(0.0, 0.03)) - till);
		till_s *= fine / 0.03;
		// what was below lies on top now, damp and dark in the furrow, dry on the crests
		float up = smoothstep(0.012, 0.105, till);
		col *= mix(1.0, mix(0.44, 1.16, up) * mix(0.90, 1.10, n4), fine);
		col = mix(col, col * vec3(1.10, 0.98, 0.86), fine * up);
		rough = mix(rough, mix(rough * 0.80, 0.95, up), fine * 0.8);
		till = (till - 0.05) * fine;
	}
#endif
	// deep mud: dark, glossy sludge
	float dk = smoothstep(0.05, 0.6, deep);
	vec3 slime = mix(vec3(0.07, 0.042, 0.022), vec3(0.13, 0.075, 0.036), n3) * (0.85 + 0.3 * n4);
	slime = mix(slime, md.rgb * 0.6, 0.35);
	col = mix(col, slime, dk * 0.85);
	rough = mix(rough, mix(0.3, 0.1, wet), dk);
	// tyre bars pressed into the soft floor of the ruts
	float bars = worn * smoothstep(0.4, 0.62, vnoise2(p * 0.8 + 4.0)) * on;
	float phase = track.y * 80.0 + abs(abs(track.x) - gauge) * 34.0;
	col *= 1.0 - 0.28 * bars * smoothstep(0.2, -0.6, sin(phase));
	// how far the water stands above the ground here, in metres
	// (far off the clods are smaller than a pixel: there the water keeps to its larger shape)
	float lump = (md.a - 0.47) * 0.045 * (1.0 - 0.6 * dk) * (1.0 - 0.85 * smoothstep(6.0, 22.0, eye)) + rut + till;
	float level = mix(-0.05, 0.014, puddle) + (vnoise2(p * 0.6 + 9.0) - 0.5) * 0.02;
	float depth = level - lump;
	float some = smoothstep(0.03, 0.14, puddle);
	float blur = clamp(fwidth(depth), 0.0, 0.05);
	float pd = smoothstep(-blur * 0.6, 0.0035 + blur, depth) * some;
	float rim = smoothstep(-0.02 - blur, 0.0, depth) * some;
	col *= mix(1.0, 0.62, rim);
	rough = mix(rough, min(rough, 0.3), rim);
	col = mix(col, mix(col * 0.8, vec3(0.03, 0.021, 0.012), smoothstep(0.0, 0.035, depth)), pd);
	// the rings of the drops are drawn while they are wider than a pixel; beyond that they only
	// blur the mirror
	float rings = wet * smoothstep(0.045, 0.012, max(length(dFdx(p)), length(dFdy(p))));
	rough = mix(rough, 0.03 + 0.14 * (wet - rings), pd);
	vec2 rip = vec2(0.0);
	float calm = rings * pd;
	if (calm > 0.0) {
		rip = (ripple(p, 0.33, 1.1) + ripple(p + 7.7, 0.21, 1.37)) * calm;
	}
	// texture relief (image up the tile = -z in the world); flattened under water and in the sludge
	vec3 bump = vec3(tn.x, 0.0, -tn.y) * 0.9 * (1.0 - pd) * (1.0 - dk * 0.7);
	bump -= vec3(lat.x, 0.0, lat.y) * rut_s * (1.0 - pd);
	bump -= vec3(till_s.x, 0.0, till_s.y) * (1.0 - pd);
	bump -= vec3(tdir.x, 0.0, tdir.z) * 0.42 * cos(phase) * bars * (1.0 - pd);
	if (dk > 0.001) {
		float s0 = sludge(p);
		vec2 ss = vec2(sludge(p + vec2(0.02, 0.0)) - s0, sludge(p + vec2(0.0, 0.02)) - s0) / 0.02;
		bump += vec3(-ss.x, 0.0, -ss.y) * dk * (1.0 - pd);
	}
	vec3 nrm = wnorm + bump + vec3(rip.x, 0.0, rip.y) * 0.5;
	nrm = dot(nrm, nrm) > 1e-12 ? normalize(nrm) : vec3(0.0, 1.0, 0.0);
	float shine = 1.0;
#ifdef BAKED
	if (sunk > -0.16) {
		// at the water's edge the ground is dark and slick, and under it silt, or the washed stones of a brook
		float lap = (n3 - 0.5) * 0.05 + (n2 - 0.5) * 0.04;
		float soak = smoothstep(-0.13, -0.02, sunk + lap);
		float in_ = smoothstep(-0.012, 0.03, sunk + lap * 0.35);
		col *= mix(1.0, 0.55, soak * (1.0 - in_));
		rough = mix(rough, 0.32, soak * (1.0 - in_) * 0.8);
		vec3 silt = mix(vec3(0.100, 0.078, 0.047), vec3(0.185, 0.150, 0.095), n2 * 0.6 + n4 * 0.4);
		silt = mix(silt, lv.rgb * 0.62, smoothstep(0.52, 0.80, n1 * 0.45 + n3 * 0.55) * 0.8);
		vec3 sn = vec3(tn.x, 0.0, -tn.y) * 0.35;
		// stones: in the bed of a brook, and here and there along a shore
		float st = max(un.g, 0.85 * smoothstep(0.35, 0.05, abs(sunk - 0.02)) * smoothstep(0.50, 0.66, vnoise2(p * 0.45 + 21.0)));
		st *= smoothstep(-0.10, -0.03, sunk);
		if (st > 0.02 && eye < 40.0) {
			// gravel, pebbles on it, and now and then a cobble
			vec4 s4 = stones(p * 1.03 + 5.3, 0.052, 0.92);
			vec4 mid = stones(TURN * p + 1.7, 0.135, 0.62);
			vec4 big = stones(p, 0.42, 0.34);
			float high = 0.30 * s4.z;
			if (mid.z > 0.02) {
				s4 = mid;
				high = 0.25 + 0.55 * mid.z;
			}
			if (big.z > 0.02) {
				s4 = big;
				high = 0.35 + 0.65 * big.z;
			}
			// (all from the same hills: grey-brown, a few red ones, a few of white quartz)
			vec3 stone = mix(vec3(0.115, 0.098, 0.077), vec3(0.235, 0.205, 0.160), fract(s4.w * 7.1));
			stone = mix(stone, vec3(0.180, 0.112, 0.076), step(0.86, fract(s4.w * 13.7)));
			stone = mix(stone, vec3(0.34, 0.32, 0.28), step(0.965, fract(s4.w * 5.9)) * in_);
			// (the gravel runs together a few steps off)
			float fine = mid.z > 0.02 || big.z > 0.02 ? 1.0 : 0.75 * smoothstep(9.0, 2.5, eye);
			stone = mix(vec3(0.150, 0.128, 0.098), stone, fine);
			stone *= mix(1.0 - 0.72 * fine, 1.0 + 0.10 * fine, smoothstep(0.0, 0.60, s4.z)) * (0.55 + 0.9 * (md.g + md.b) / 0.24 * 0.5) * (0.84 + 0.32 * n4);
			// slime grows on those that lie still
			stone = mix(stone, vec3(0.070, 0.088, 0.034), 0.55 * smoothstep(0.42, 0.8, n2) * smoothstep(0.3, 0.9, s4.z) * in_);
			float cover = smoothstep(0.30, 0.55, st * (0.60 + 0.5 * high) + (n2 - 0.5) * 0.40) * smoothstep(40.0, 24.0, eye);
			silt = mix(silt * 0.85, stone, cover);
			vec3 up = vec3(s4.x, 0.0, s4.y) * smoothstep(16.0, 5.0, eye);
			sn = mix(sn, up, cover);
			col = mix(col, stone * 0.62, cover * soak * (1.0 - in_));
			nrm = normalize(nrm + up * cover * soak * (1.0 - in_));
		}
		col = mix(col, silt, in_);
		nrm = normalize(mix(nrm, normalize(wnorm + sn), in_));
		rough = mix(rough, 0.92, in_);
		// the waves gather the light into a net that runs over the bottom
		float tt = TIME * 0.24;
		float f0 = fract(tt) * 64.0;
		float a0 = floor(f0);
		vec2 cq = vec2(dot(p, vec2(0.910, 0.4146)), dot(p, vec2(-0.4146, 0.910))) / 3.1;
		float net = mix(texture(hullam, vec3(cq, a0)).b, texture(hullam, vec3(cq, mod(a0 + 1.0, 64.0))).b, f0 - a0) * 4.0;
		col *= mix(1.0, 0.55 + 0.45 * net, in_ * smoothstep(0.02, 0.14, sunk) * smoothstep(0.62, 0.30, sunk) * 0.85);
		shine = 1.0 - in_;
	}
#endif
	// a slope that would face away from the eye can't be seen: without this the steep sides of twigs
	// and leaves come out as dotted black lines in the headlamp
	vec3 toeye = (CAMERA_POSITION_WORLD - wpos) / max(eye, 0.01);
	nrm = normalize(nrm + toeye * max(0.0, 0.3 - dot(nrm, toeye)) * 1.5);
	NORMAL = normalize((VIEW_MATRIX * vec4(nrm, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.07, 1.0);
	SPECULAR = mix(0.5, 0.22, m.g * (1.0 - pd) * (1.0 - dk)) * (0.12 + 0.88 * shine);
}
