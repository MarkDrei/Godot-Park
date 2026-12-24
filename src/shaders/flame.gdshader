// Flames (MeshKit.flame): crossed cards whose shape licks upwards; white-hot at the foot, orange,
// then red at the tips. UV: across and up; vertex colour: the flame's own colour.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/air.gdshaderinc"

varying vec3 v_root;

void vertex() {
	v_root = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float y = UV.y;
	float seed = floor(v_root.x * 0.7) * 0.37 + floor(v_root.z * 0.7) * 0.61;
	float rise = TIME * 0.85 + seed * 3.0;
	float sway = (texture(noise_tex, vec2(seed, y * 0.22 - rise * 0.55)).r - 0.5) * 0.7 * y;
	float x = (UV.x - 0.5 + sway) * 2.0;
	float lick = texture(noise_tex, vec2(UV.x * 0.33 + seed, y * 0.3 - rise)).r;
	float width = pow(1.0 - y, 0.62) * smoothstep(-0.06, 0.16, y);
	float body = width - abs(x) + (lick - 0.5) * 0.75 * (0.25 + y);
	if (body < 0.1) {
		discard;
	}
	float hot = clamp(body * 1.5 + 0.28 - y * 0.55, 0.0, 1.0);
	vec3 c = mix(COLOR.rgb * vec3(0.85, 0.28, 0.12), COLOR.rgb, smoothstep(0.05, 0.4, hot));
	c = mix(c, vec3(1.0, 0.86, 0.5), smoothstep(0.4, 0.95, hot));
	ALBEDO = to_srgb(tone(c * mix(1.5, 3.2, night_amount)));
}
