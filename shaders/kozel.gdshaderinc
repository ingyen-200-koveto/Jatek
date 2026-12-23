// What hangs right in front of the eyes thins out to nothing: a walk through a bush is then leaves brushing
// past, not a black wall over the whole picture. (In the headlamp's shadow map the same goes for what hangs
// right in front of the lamp: one leaf there would black out half the field.)
// d: how far it is from the camera, in metres; at: the pixel. True: leave it out.
bool too_near(float d, vec2 at, float from, float to) {
	float k = smoothstep(from, to, d);
	return k < 1.0 && k <= fract(52.9829189 * fract(dot(at, vec2(0.06711056, 0.00583715))));
}
