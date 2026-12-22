shader_type spatial;
// Grandad's map on its board: places not opened yet are only pencil lines, and when one opens the
// watercolour spreads over it from the middle.
#include "terkep.gdshaderinc"
instance uniform vec2 opened = vec2(1.0);                           // how far the paint has got in each

void fragment() {
	ALBEDO = map_colour(UV, opened);
	ROUGHNESS = 0.92;
	SPECULAR = 0.25;
}
