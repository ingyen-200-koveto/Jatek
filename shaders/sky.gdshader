shader_type sky;
render_mode use_half_res_pass;
// Dusk-to-night sky over the countryside: the gradient, the sun and its glow, stars, the moon, and
// clouds with depth. The main deck is soft heaps whose edges are eaten into billows; a few steps
// through the deck towards the sun (or the moon) give each heap a lit side, a dark belly and a
// silver rim when it stands in front of the light. Thin veils of high cloud lie above it. Rain
// thickens the deck into a low grey lid. At night far-off villages light the undersides faintly.
// The clouds are worked out at half resolution (they are soft) and laid over the full-size sky.

#include "res://shaders/sky.gdshaderinc"

uniform vec4 mist = vec4(0.0);        // a fog on the land: its colour (linear), and how much it hides of the sky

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
		// lying on the land it is thickest towards the horizon; overhead the moon still shows through
		col = mix(col, mist.rgb, mist.a * mix(1.0, 0.72, smoothstep(0.05, 0.85, h)));
		COLOR = max(col, vec3(0.0));
	}
}
