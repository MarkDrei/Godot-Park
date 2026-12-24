// A soft dark disc on the ground (BlobShadows).
shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, shadows_disabled, blend_mul;

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float k = 1.0 - 0.5 * smoothstep(1.0, 0.25, d);
	ALBEDO = vec3(k, k, min(k * 1.03, 1.0));
}
