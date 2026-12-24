// The Möwenbucht's sea, mirroring pier, boats and shore (high quality). Everything is in water_body.gdshaderinc.
shader_type spatial;
render_mode blend_mix, ambient_light_disabled, fog_disabled, cull_back;
#define SEA
#define MIRROR
#include "res://src/shaders/water_body.gdshaderinc"
