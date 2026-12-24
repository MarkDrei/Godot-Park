// Marks and signs that show their colour as it is, day and night (aiming lines, rings, arrows).
shader_type spatial;
render_mode unshaded, fog_disabled;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/air.gdshaderinc"

void fragment() {
	ALBEDO = to_srgb(COLOR.rgb);   // MeshKit's colours are linear, the renderer reads ALBEDO as sRGB
}
