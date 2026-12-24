// The light of every lit surface, in one place, so all of them sit in the same air: light of the
// sky from above, light thrown back by the ground from below, the sun with its shadows and the
// shadows of the clouds, haze that takes on the colour of the horizon, and the final tone curve.
//
// Why not the engine's own lighting: the web renderer (Compatibility) draws a sun with shadows in
// a second pass and adds it to the first one in sRGB, which burns out bright ground and leaves
// dark colours black. Here the second pass adds exactly what is missing to the right sum. The
// engine also expects sRGB in ALBEDO, while the meshes carry linear vertex colours.
//
// A shader includes this after common.gdshaderinc, uses
//   render_mode ambient_light_disabled, fog_disabled, specular_schlick_ggx;
// and ends fragment() with LIGHT_UP(colour, world normal, world position, ambient occlusion,
// glow, material), all colours linear; material = vec4(wrap, gloss, shine, glow-through).
#include "res://src/shaders/air.gdshaderinc"

varying vec3 lit_colour;
varying vec3 lit_base;               // all light but the lamps' and the sun's
varying vec4 lit_haze;               // colour, amount
varying vec4 lit_material;
varying float lit_clouds;

global uniform sampler2D lamp_map : filter_linear, repeat_disable;   // LandMaps: brightness, height of the lamp

// The warm light of the lamps and fires near a point at night (all of them, drawn into a map).
vec3 lamp_light(vec3 p) {
	if (night_amount < 0.05) {
		return vec3(0.0);
	}
	vec2 l = textureLod(lamp_map, (p.xz + vec2(390.0, 270.0)) / vec2(1040.0, 540.0), 0.0).rg;
	float over = p.y + 1.0 - l.g * 32.0;       // above the lamp it gets dark soon
	return vec3(1.55, 1.02, 0.54) * (l.r * smoothstep(0.1, 0.75, night_amount) * (1.0 - smoothstep(-0.6, 3.5, over)));
}

#define LIGHT_UP(colour, normal, world, ao, glow, material) \
	lit_colour = (colour); \
	lit_base = lit_colour * (sky_dome((normal).y) * (ao) + lamp_light(world) * (0.6 + 0.4 * abs((normal).y))) + (glow); \
	lit_haze = haze_at((world) - CAMERA_POSITION_WORLD, (world).y); \
	lit_material = (material); \
	lit_clouds = cloud_shadow((world).xz); \
	ALBEDO = vec3(0.0); \
	METALLIC = 1.0; \
	ROUGHNESS = 1.0; \
	EMISSION = to_srgb(finish(lit_base, lit_haze));

void light() {
	float facing = dot(NORMAL, LIGHT);
	float wrap = lit_material.x;
	float diffuse = max((facing + wrap) / (1.0 + wrap), 0.0);
	vec3 power = LIGHT_COLOR / PI * ATTENUATION * (LIGHT_IS_DIRECTIONAL ? lit_clouds : 1.0);
	float shine = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), lit_material.y) * lit_material.z * smoothstep(-0.05, 0.1, facing);
	// Thin leaves glow when the light comes through them towards the eye.
	float through = lit_material.w * (0.25 + 0.75 * pow(max(-dot(VIEW, LIGHT), 0.0), 3.0)) * (1.0 - diffuse * 0.6);
	vec3 add = power * (lit_colour * (diffuse + through * vec3(1.25, 1.1, 0.45)) + shine);
	if (LIGHT_IS_DIRECTIONAL && sun_dir.w > 0.5 && SPECULAR_AMOUNT > 0.75) {
		// The sun's own pass is added in sRGB: hand over the difference to the right sum.
		SPECULAR_LIGHT = to_linear(to_srgb(finish(lit_base + add, lit_haze)) - to_srgb(finish(lit_base, lit_haze)));
	} else {
		DIFFUSE_LIGHT += add;   // only a running sum: METALLIC 1 keeps it out of the picture
		SPECULAR_LIGHT = finish(lit_base + DIFFUSE_LIGHT, lit_haze) - finish(lit_base, lit_haze);
	}
}
