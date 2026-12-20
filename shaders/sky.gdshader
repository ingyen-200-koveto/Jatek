shader_type sky;
render_mode use_half_res_pass;
// Dusk-to-night sky over the countryside: the gradient, the sun and its glow, stars, the moon, and
// clouds with depth. The main deck is soft heaps whose edges are eaten into billows; a few steps
// through the deck towards the sun (or the moon) give each heap a lit side, a dark belly and a
// silver rim when it stands in front of the light. Thin veils of high cloud lie above it. Rain
// thickens the deck into a low grey lid. At night far-off villages light the undersides faintly.
// The clouds are worked out at half resolution (they are soft) and laid over the full-size sky.

uniform vec3 zenith : source_color = vec3(0.25, 0.4, 0.65);
uniform vec3 horizon : source_color = vec3(0.95, 0.7, 0.45);
uniform vec3 ground_col : source_color = vec3(0.08, 0.09, 0.07);
uniform vec3 sun_col : source_color = vec3(1.0, 0.7, 0.4);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.75, 0.55);
uniform vec3 cloud_dark : source_color = vec3(0.35, 0.33, 0.4);
uniform vec3 sun_dir = vec3(0.0, 0.2, -1.0);      // towards the sun
uniform vec3 moon_dir = vec3(-0.4, 0.45, -0.8);   // towards the moon
uniform float cloud_cover = 0.5;                  // 0 clear .. 1 a closed lid
uniform float night = 0.0;
uniform float flash = 0.0;
uniform sampler2D shape_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;

const vec2 WIND = vec2(0.011, 0.0045);   // km a second, roughly with the rain

float hash13(vec3 p3) {
	p3 = fract(p3 * 0.1031);
	p3 += dot(p3, p3.zyx + 31.32);
	return fract((p3.x + p3.y) * p3.z);
}

// where a view ray meets a cloud layer `height` km up (flattened towards the horizon, as the
// curve of the earth does)
vec2 deck(vec3 d, float height) {
	return d.xz / (max(d.y, 0.0) + 0.075) * height;
}

float overcast() {
	return smoothstep(0.62, 0.92, cloud_cover);
}

// the big forms only: cheap, used for the steps towards the light
float base(vec2 p) {
	vec2 w = TIME * WIND;
	float b = texture(shape_tex, p * 0.085 + w * 0.085).r * 0.64
		+ texture(shape_tex, p * 0.21 - w * 0.06 + vec2(0.31, 0.77)).r * 0.36;
	float t = 1.0 - cloud_cover;
	return smoothstep(t - 0.04, t + 0.24, b);
}

// the broadest forms alone: what the light has to get through on its way in (smooth, so the
// steps towards the light do not print shifted copies of the heaps across the sky)
float bulk(vec2 p) {
	vec2 w = TIME * WIND;
	float b = texture(shape_tex, p * 0.085 + w * 0.085).r;
	float t = 1.0 - cloud_cover;
	return smoothstep(t - 0.1, t + 0.3, b);
}

// full density: billows eaten into the edges of the big forms
float density(vec2 p, out float bill) {
	float d = base(p);
	vec2 w = TIME * WIND;
	bill = texture(detail_tex, p * 0.55 + w * 0.7).r * 0.65 + texture(detail_tex, p * 1.45 - w * 0.4 + vec2(0.5, 0.2)).r * 0.35;
	float erode = (1.0 - bill) * mix(0.55, 0.25, overcast());
	return clamp((d - erode * (1.0 - d * 0.7)) / (1.0 - erode * 0.3), 0.0, 1.0);
}

// Henyey-Greenstein: how much light a cloud sends on towards the eye at this angle
float hg(float c, float g) {
	float g2 = g * g;
	return (1.0 - g2) / (12.566 * pow(max(1.0 + g2 - 2.0 * g * c, 1e-4), 1.5));
}

vec3 sky_gradient(vec3 d) {
	float h = d.y;
	vec3 col = mix(horizon, zenith, pow(clamp(h, 0.0, 1.0), 0.55));
	// villages beyond the woods: a faint warm glow along the horizon at night
	col += vec3(0.07, 0.045, 0.025) * night * (1.0 - smoothstep(0.0, 0.3, h)) * (1.0 - overcast() * 0.4);
	return mix(col, ground_col, smoothstep(0.0, -0.08, h));
}

// the light that falls on the clouds: the sun until it is well down, then the moon
void cloud_light(out vec3 ldir, out vec3 lcol) {
	float sun_k = smoothstep(-0.2, 0.04, sun_dir.y) * (1.0 - night * 0.9);
	float moon_k = night * smoothstep(0.0, 0.15, moon_dir.y);
	// the deck sits high: it still sees the sun a while after it has set for us
	vec3 s = normalize(sun_dir + vec3(0.0, 0.12, 0.0));
	ldir = normalize(mix(s, normalize(moon_dir), clamp(moon_k / max(sun_k + moon_k, 1e-3), 0.0, 1.0)) + vec3(0.0, 1e-3, 0.0));
	lcol = sun_col * 2.4 * sun_k + vec3(0.42, 0.5, 0.68) * 0.5 * moon_k;
}

vec4 clouds(vec3 d, bool cheap) {
	if (d.y < -0.03) {
		return vec4(sky_gradient(d), 0.0);
	}
	vec3 ldir;
	vec3 lcol;
	cloud_light(ldir, lcol);
	float oc = overcast();
	vec3 amb_top = mix(horizon, zenith, 0.55);
	vec3 amb = mix(amb_top, cloud_dark, 0.35) * (1.0 - oc * 0.35);
	// under a full rain deck the sunset colours drain to grey
	float lum = dot(amb, vec3(0.3, 0.55, 0.15));
	amb = mix(amb, vec3(lum) * vec3(0.95, 0.97, 1.03), oc * 0.65);
	float cosv = dot(d, ldir);
	float phase = hg(cosv, 0.55) * 0.75 + hg(cosv, -0.15) * 0.25;

	// thin high veils, stretched out by the wind up there
	vec2 pc = deck(d, 7.5);
	vec2 pr = vec2(pc.x * 0.8 - pc.y * 0.6, pc.x * 0.6 + pc.y * 0.8);
	float ci = texture(shape_tex, pr * vec2(0.02, 0.05) + TIME * vec2(0.0008, 0.0002)).r;
	ci *= texture(detail_tex, pr * vec2(0.06, 0.13) + vec2(0.3, 0.6)).r * 0.6 + 0.6;
	// thinner towards the horizon, where perspective would crowd the streaks into a fan
	float ca = smoothstep(0.5, 0.82, ci) * 0.24 * (1.0 - oc) * smoothstep(0.04, 0.3, d.y);
	vec3 ccol = amb_top * 1.1 + lcol * (0.35 + phase * 2.0);

	// the main deck
	vec2 p = deck(d, 1.6);
	float bill;
	float dens = density(p, bill);
	vec3 lit = ccol;
	float da = 0.0;
	if (dens > 0.001) {
		// a few hundred metres through the deck towards the light
		vec2 ld = ldir.xz;
		float ll = length(ld);
		ld = ll > 1e-4 ? ld / ll : vec2(0.0);
		// short steps that grow, started at a different point for every pixel: no banding
		float stepk = mix(0.07, 0.2, 1.0 - clamp(ldir.y, 0.0, 1.0));
		float jit = fract(sin(dot(d.xz * 517.0 + d.y * 91.0, vec2(12.9898, 78.233))) * 43758.5453);
		float od = 0.0;
		int n = cheap ? 2 : 4;
		for (int i = 0; i < n; i++) {
			float s = (float(i) + jit) * (4.0 / float(n));
			od += bulk(p + ld * stepk * s * (1.0 + 0.35 * s)) * (4.0 / float(n));
		}
		od += dens * 0.6;
		float thick = mix(1.3, 2.6, oc);
		float tr = exp(-od * thick * 0.55);
		// thin edges glow, hearts stay dark (the "powder" look of real heaps)
		float powder = 1.0 - exp(-dens * 3.0);
		vec3 direct = lcol * tr * mix(0.55, 1.0, powder) * (0.6 + phase * 6.0) * (1.0 - oc * 0.5);
		vec3 belly = mix(cloud_dark, amb, 0.5) * mix(1.0, 0.45, clamp(dens * 1.3, 0.0, 1.0));
		lit = mix(belly, amb * 1.05 + cloud_lit * 0.08 * (1.0 - night), bill * 0.35) + direct;
		// lightning inside the clouds
		lit += vec3(0.75, 0.8, 1.0) * flash * (0.5 + bill) * 2.2;
		// village glow on the undersides near the horizon
		lit += vec3(0.08, 0.05, 0.03) * night * (1.0 - smoothstep(0.0, 0.35, d.y)) * dens;
		da = 1.0 - exp(-dens * mix(3.2, 6.0, oc));
	}
	// the deck in front of the veils
	float a = da + ca * (1.0 - da);
	vec3 col = (lit * da + ccol * ca * (1.0 - da)) / max(a, 1e-4);
	// far clouds sink into the haze at the horizon
	float haze = 1.0 - smoothstep(0.0, 0.28, d.y);
	col = mix(col, sky_gradient(d) * 1.05, haze * 0.55);
	a *= smoothstep(-0.03, 0.05, d.y) * mix(1.0, 0.85, haze);
	return vec4(max(col, vec3(0.0)), clamp(a, 0.0, 1.0));
}

void sky() {
	vec3 d = EYEDIR;
	if (AT_HALF_RES_PASS) {
		vec4 c = clouds(d, AT_CUBEMAP_PASS);
		COLOR = c.rgb;
		ALPHA = c.a;
	} else {
		float h = d.y;
		vec3 col = sky_gradient(d);
		vec3 sd = normalize(sun_dir);
		float sun = max(dot(d, sd), 0.0);
		float sun_up = step(-0.02, sd.y);
		col += sun_col * (pow(sun, 6.0) * 0.45 + pow(sun, 64.0) * 1.2) * (1.0 - night);
		col += sun_col * smoothstep(0.9995, 0.9999, sun) * 6.0 * (1.0 - night) * sun_up;
		// stars: one in a few hundred cells of the sky, each its own brightness and twinkle
		vec3 sp = d * 260.0;
		vec3 cell = floor(sp);
		float r = hash13(cell);
		vec3 off = vec3(hash13(cell + 7.1), hash13(cell + 3.3), hash13(cell + 5.7)) * 0.6 + 0.2;
		float star = smoothstep(0.32, 0.0, length(fract(sp) - off)) * step(0.9955, r);
		star *= (0.45 + 0.55 * hash13(cell + 1.9)) * (0.75 + 0.25 * sin(TIME * (2.0 + r * 9.0) + r * 60.0));
		col += vec3(0.85, 0.88, 1.0) * star * night * smoothstep(0.05, 0.3, h) * 1.4;
		// the moon, with its darker seas, and a halo
		vec3 md = normalize(moon_dir);
		float mdot = max(dot(d, md), 0.0);
		float disc = smoothstep(0.99955, 0.99975, mdot);
		vec3 mr = normalize(cross(md, vec3(0.0, 1.0, 0.0)) + vec3(1e-4));
		vec3 mu = cross(mr, md);
		vec2 mq = vec2(dot(d, mr), dot(d, mu)) * 55.0;
		float seas = texture(shape_tex, mq * 0.5 + vec2(0.2, 0.4)).r;
		vec3 moon_c = vec3(0.92, 0.94, 1.0) * mix(1.0, 0.72, smoothstep(0.45, 0.7, seas));
		col += moon_c * disc * 2.6 * night + vec3(0.55, 0.62, 0.85) * pow(mdot, 90.0) * 0.22 * night;
		// clouds over all of it; the moon shines through thin ones as a corona
		vec4 cl = AT_CUBEMAP_PASS ? clouds(d, true) : HALF_RES_COLOR;
		float halo = pow(mdot, 18.0) * night * cl.a * (1.0 - cl.a) * 1.6;
		col = mix(col, cl.rgb, cl.a) + vec3(0.6, 0.66, 0.85) * halo;
		col += vec3(0.7, 0.75, 1.0) * flash * smoothstep(-0.05, 0.3, h) * 0.6;
		COLOR = max(col, vec3(0.0));
	}
}
