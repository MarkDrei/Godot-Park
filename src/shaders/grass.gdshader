// Blades of grass round the camera (GrassField): the lawn's colour at the foot, lighter tips,
// waves of wind, shorter by the paths and in the shade, buried by snow.
shader_type spatial;
render_mode ambient_light_disabled, fog_disabled, cull_disabled, world_vertex_coords;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/light.gdshaderinc"
#include "res://src/shaders/land.gdshaderinc"
#include "res://src/shaders/field.gdshaderinc"

uniform float hole = 0.0;        // side of the finer layer's square: nothing grows where that one is

varying vec3 v_world;
varying vec3 v_colour;
varying vec2 v_shade;            // ambient occlusion, how much light shines through

void vertex() {
	vec3 home = MODEL_MATRIX[3].xyz;
	float inside;
	vec3 p = place(home.xz, CAMERA_POSITION_WORLD, -CAMERA_DIRECTION_WORLD, inside);
	vec4 land = land_at(p.xz);
	float pick = hash_cell(home.xz * 13.7);
	float size = inside * smoothstep(0.1, 0.25, land.r) * clearing(p.xz, CAMERA_POSITION_WORLD);
	if (hole > 0.0) {
		size *= smoothstep(hole * 0.3, hole * 0.44, length(p.xz - CAMERA_POSITION_WORLD.xz));
	}
	// Mown lawn along the ways, meadow with high patches further off; few tips above the snow.
	float meadow = smoothstep(0.42, 0.72, texture(noise_tex, p.xz * 0.021 + 0.55).r) * smoothstep(0.55, 0.95, land.r);
	size *= 0.42 + 0.28 * land.r + 0.68 * meadow;
	size *= 1.0 - 0.35 * land.g;
	float wood = smoothstep(-88.0, -100.0, p.z) * step(-131.0, p.x) * step(p.x, 131.0);
	size *= (1.0 - 0.42 * wood) * step(0.45 * wood, fract(pick * 5.3));   // sparse and low under the wood's trees
	size *= (1.0 - 0.72 * snow_amount) * step(pick, season_colour(year, ROW_GRASS, 0.0).a);
	if (size < 0.03) {
		VERTEX = vec3(p.x, -50.0, p.z);
	} else {
		p.y = land_height(p.xz) - 0.03 - 0.07 * snow_amount;
		vec3 local = (VERTEX - home) * vec3(0.55 + 0.45 * size, size, 0.55 + 0.45 * size);
		vec3 lean = bend(p, pick + UV.x) * UV.y * local.y;
		VERTEX = p + local + lean;
	}
	vec3 ground = grass_colour(p.xz);
	vec3 tip = season_colour(year, ROW_GRASS, 1.0).rgb * vec3(1.12, 1.1, 0.95);
	float own = fract(UV.x * 7.0 + pick * 3.0);
	vec3 c = mix(ground * 0.55, mix(ground * (0.92 + 0.3 * own), tip, 0.15 + 0.6 * own * own), UV.y);
	c *= mix(vec3(1.0), vec3(1.25, 1.06, 0.62), step(0.93, fract(own * 9.7)) * UV.y);   // here and there a dry blade
	v_colour = mix(c, SNOW, 0.35 * snow_amount * UV.y);
	v_shade = vec2(mix(0.55, 1.0, UV.y) * (1.0 - 0.4 * land.g), UV.y);
	v_world = VERTEX;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	LIGHT_UP(v_colour * (1.0 - 0.2 * wetness), vec3(0.0, 1.0, 0.0), v_world, v_shade.x, vec3(0.0), vec4(0.25, 30.0, 0.04 * v_shade.y, 0.35 * v_shade.y))
}
