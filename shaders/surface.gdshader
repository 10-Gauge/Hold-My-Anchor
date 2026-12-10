shader_type spatial;
render_mode cull_back;

// Default material for props and scenery: standard lighting, with
// procedural surface detail (wood grain, rust, chipped paint, knit, stone)
// so nothing needs UVs or texture files. Detail is in object space so it
// sticks to moving things.

#include "res://shaders/surface.gdshaderinc"
