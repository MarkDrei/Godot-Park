// The light of every lit surface, in one place, so all of them sit in the same air: light of the
// sky from above, light thrown back by the ground from below, the sun with its shadows and the
// shadows of the clouds, haze that takes on the colour of the horizon, and the final tone curve.
//
// Why not the engine's own lighting: the web renderer (Compatibility) adds a sun with shadows to
// the rest of the picture in sRGB, which burns out bright ground and leaves dark colours black. So
// fragment() works out everything but the shadow, light() puts it together and hands over the
// finished colour. There is always one main light, the sun or the moon (EnvironmentController): it is
// the one that calls light(). ALBEDO and EMISSION stay 0: whatever goes through them costs a gamma
// curve more in every pixel (doc/performance.md).
//
// A shader includes this after common.gdshaderinc, uses
//   render_mode ambient_light_disabled, fog_disabled;
// ends vertex() with AIR(world position) and fragment() with LIGHT_UP(colour, world normal, world
// position, ambient occlusion, glow, material), all colours linear; material = vec4(wrap, gloss,
// shine, glow-through). `#define DULL` before the include: no shine at all, `#define THIN`: the
// light may shine through (material.w).
#include "res://src/shaders/air.gdshaderinc"

global uniform vec4 main_dir;        // xyz to the main light: the sun by day, the moon at night
global uniform vec4 main_light;      // rgb its light

varying mediump vec3 v_air;          // haze (air_between), sunlight between the clouds; worked out per vertex

varying mediump vec3 lit_base;       // all light but the main light's and the lamps'
varying mediump vec3 lit_main;       // what the main light adds where it is not shaded
varying mediump vec3 lit_colour;
varying mediump vec4 lit_material;

#define AIR(world) \
	v_air = vec3(air_between((world) - CAMERA_POSITION_WORLD, (world).y), cloud_shadow((world).xz));

// After fragment() has bent a normal (world space): the lamps look at NORMAL, and they burn at night only.
#define LAMPS_SEE(n_world) \
	if (night_amount > 0.05) { \
		NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz); \
	}

// How much of a light from `l` a surface facing `n` throws back at the eye (`v` from it to the eye):
// x evenly, y as a shine, z shining through it.
mediump vec3 thrown(mediump vec3 n, mediump vec3 l, vec3 v, mediump vec4 material) {
	mediump float facing = dot(n, l);
	mediump vec3 out_ = vec3(max((facing + material.x) / (1.0 + material.x), 0.0), 0.0, 0.0);
#ifndef DULL
	if (material.z > 0.002) {
		out_.y = pow(max(dot(n, normalize(l + normalize(v))), 0.0), material.y) * material.z * smoothstep(-0.05, 0.1, facing);
	}
#endif
#ifdef THIN
	mediump float against = max(-dot(normalize(v), l), 0.0);
	out_.z = material.w * (0.25 + 0.75 * against * against * against) * (1.0 - out_.x * 0.6);
#endif
	return out_;
}

#ifdef THIN
#define THROWN(t) (lit_colour * (t.x + t.z * vec3(1.25, 1.1, 0.45)) + t.y)
#else
#define THROWN(t) (lit_colour * t.x + t.y)
#endif

#define LIGHT_UP(colour, normal, world, ao, glow, material) { \
	mediump vec3 l_normal = (normal); \
	lit_colour = (colour); \
	lit_material = (material); \
	mediump vec3 l_around = sky_dome(l_normal.y) * (ao); \
	if (night_amount >= 0.05) { \
		l_around += lamp_light(world) * (0.6 + 0.4 * abs(l_normal.y)); \
	} \
	lit_base = lit_colour * l_around + (glow); \
	mediump vec3 l_thrown = thrown(l_normal, main_dir.xyz, CAMERA_POSITION_WORLD - (world), lit_material); \
	lit_main = main_light.rgb * v_air.z * THROWN(l_thrown); \
	ALBEDO = vec3(0.0); \
	}

// The finished colour of a surface that throws back `c`.
mediump vec3 through_the_air(mediump vec3 c) {
	return tone(mix(c, haze.rgb + haze_sun.rgb * v_air.y, 1.0 - exp(-v_air.x)));
}

void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		SPECULAR_LIGHT = through_the_air(lit_base + lit_main * ATTENUATION);
	} else {
		mediump vec3 t = thrown(NORMAL, LIGHT, VIEW, lit_material);
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * ATTENUATION * THROWN(t);   // a running sum: ALBEDO 0 keeps it out of the picture
		SPECULAR_LIGHT = through_the_air(lit_base + lit_main + DIFFUSE_LIGHT);
	}
}
