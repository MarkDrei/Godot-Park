// The track something flying leaves for a moment (GameFx.Trail): a ribbon towards the camera, fading
// towards its end (vertex alpha) and to its sides.
shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, shadows_disabled, cull_disabled;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/air.gdshaderinc"

void fragment() {
	ALBEDO = to_srgb(COLOR.rgb);
	ALPHA = COLOR.a * smoothstep(1.0, 0.2, abs(UV.y - 0.5) * 2.0);
}
