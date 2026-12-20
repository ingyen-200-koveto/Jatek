shader_type spatial;
// Made things (wood, paint, metal, cloth, clay) textured with the hand-made maps in assets/textures,
// projected from three sides in the object's own space. The grain follows the object's long axis
// (grain_axis, set per object by MeshLib), so a plank's grain runs along the plank.
// tint multiplies the map; vertex colour too when use_vertex_color is on (the caravan's two-tone
// paint). panel > 0 draws riveted sheet seams that far apart along x (the caravan's aluminium skin).

#include "res://shaders/surface.gdshaderinc"
