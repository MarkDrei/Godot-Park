// Creek, ponds and basins that mirror their surroundings (high quality). Everything is in water_body.gdshaderinc.
shader_type spatial;
render_mode blend_mix, ambient_light_disabled, fog_disabled, cull_back;
#define MIRROR
#include "res://src/shaders/water_body.gdshaderinc"
