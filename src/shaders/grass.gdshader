// Blades of grass round the camera (GrassField): the lawn's colour at the foot, lighter tips,
// waves of wind, shorter by the paths and in the shade, buried by snow. All of it, the light too, is
// worked out per vertex: a blade is a few pixels wide.
shader_type spatial;
render_mode ambient_light_disabled, fog_disabled, cull_disabled, world_vertex_coords;
#include "res://src/shaders/common.gdshaderinc"
#define THIN
#define DULL
#include "res://src/shaders/light.gdshaderinc"
#include "res://src/shaders/land.gdshaderinc"
#include "res://src/shaders/field.gdshaderinc"

uniform float hole = 0.0;        // side of the finer layer's square: nothing grows where that one is

varying mediump vec3 v_colour;
varying mediump vec3 v_around;   // the colour in the light of the sky, the ground and the lamps
varying mediump vec3 v_main;     // … and what the sun adds

void vertex() {
	vec3 home = vec3(UV2.x, 0.0, UV2.y);       // where the tuft stands in the square (UV: random per blade, how far up it)
	vec3 cam = CAMERA_POSITION_WORLD;
	float inside;
	vec3 p = place(home.xz, cam, -CAMERA_DIRECTION_WORLD, inside);
	vec4 land = land_at(p.xz);
	float pick = hash_cell(home.xz * 13.7);
	float size = inside * smoothstep(0.1, 0.25, land.r);
	if (hole > 0.0) {
		size *= smoothstep(hole * 0.3, hole * 0.44, length(p.xz - cam.xz));
	}
	float wood = p.z < -88.0 && abs(p.x) < 131.0 ? smoothstep(-88.0, -100.0, p.z) : 0.0;
	size *= (1.0 - 0.42 * wood) * step(0.45 * wood, fract(pick * 5.3));   // sparse and low under the wood's trees
	vec4 light_ = season_colour(now.x, ROW_GRASS, 1.0);
	vec4 dark = season_colour(now.x, ROW_GRASS, 0.0);
	size *= (1.0 - 0.72 * now.w) * step(pick, dark.a);
	if (size >= 0.03) {
		// Mown lawn along the ways, meadow with high patches further off; few tips above the snow.
		float meadow = smoothstep(0.42, 0.72, textureLod(noise_tex, p.xz * 0.021 + 0.55, 0.0).r) * smoothstep(0.55, 0.95, land.r);
		size *= (0.42 + 0.28 * land.r + 0.68 * meadow) * (1.0 - 0.35 * land.g) * clearing(p.xz, cam);
	}
	if (size < 0.03) {
		VERTEX = vec3(p.x, -50.0, p.z);
	} else {
		p.y = land_height(p.xz) - 0.03 - 0.07 * now.w;
		vec3 local = VERTEX * vec3(0.55 + 0.45 * size, size, 0.55 + 0.45 * size);
		vec3 lean = bend(p, pick + UV.x) * UV.y * local.y;
		VERTEX = p + local + lean;
		vec3 ground = grass_mix(p.xz, dark.rgb, light_.rgb);
		vec3 tip = light_.rgb * vec3(1.12, 1.1, 0.95);
		float own = fract(UV.x * 7.0 + pick * 3.0);
		vec3 c = mix(ground * 0.55, mix(ground * (0.92 + 0.3 * own), tip, 0.15 + 0.6 * own * own), UV.y);
		c *= mix(vec3(1.0), vec3(1.25, 1.06, 0.62), step(0.93, fract(own * 9.7)) * UV.y);   // here and there a dry blade
		c = mix(c, SNOW, 0.35 * now.w * UV.y) * (1.0 - 0.2 * wetness);
		vec3 light_around = sky_light.rgb * (mix(0.55, 1.0, UV.y) * (1.0 - 0.4 * land.g));
		if (night_amount >= 0.05) {
			light_around += lamp_light(VERTEX);
		}
		vec3 t = thrown(vec3(0.0, 1.0, 0.0), main_dir.xyz, cam - VERTEX, vec4(0.25, 0.0, 0.0, 0.35 * UV.y));
		v_colour = c;
		v_around = c * light_around;
		v_main = c * main_light.rgb * cloud_shadow(p.xz) * (t.x + t.z * vec3(1.25, 1.1, 0.45));
		v_air = vec3(air_between(VERTEX - cam, VERTEX.y), 1.0);
	}
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	LAMPS_SEE(vec3(0.0, 1.0, 0.0))
	lit_colour = v_colour;
	lit_material = vec4(0.25, 30.0, 0.0, 0.1);
	lit_base = v_around;
	lit_main = v_main;
	ALBEDO = vec3(0.0);
}
