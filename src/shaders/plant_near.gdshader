// The trees round the camera (TreeField), in full: those nearer than tree_near.
// Everything is in plant_body.gdshaderinc.
shader_type spatial;
render_mode ambient_light_disabled, fog_disabled, cull_disabled, world_vertex_coords;
#define NEAR_TREES
#include "res://src/shaders/plant_body.gdshaderinc"
