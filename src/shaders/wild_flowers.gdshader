// Wild flowers in the meadows round the camera (GrassField), in patches of one kind; which kinds
// bloom changes with the season. Lit per vertex like the grass.
shader_type spatial;
render_mode ambient_light_disabled, fog_disabled, cull_disabled, world_vertex_coords;
#include "res://src/shaders/common.gdshaderinc"
#define THIN
#define DULL
#include "res://src/shaders/light.gdshaderinc"
#include "res://src/shaders/land.gdshaderinc"
#include "res://src/shaders/field.gdshaderinc"

uniform sampler2D flowers_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 species = vec4(4.0, 5.0, 3.0, 6.0);
uniform float many = 1.0;
uniform bool placed = false;     // flowers of a bed (NatureModels.flower), where they were planted

varying mediump vec3 v_around;   // light from the sky, the ground and the lamps
varying mediump vec3 v_main;     // … from the sun

void vertex() {
	vec3 home = MODEL_MATRIX[3].xyz + CUSTOM0.xyz;         // (melted flowers: StaticBatch)
	vec3 cam = CAMERA_POSITION_WORLD;
	float inside = 1.0;
	vec3 p = placed ? home : place(home.xz, cam, -CAMERA_DIRECTION_WORLD, inside);
	vec4 land = land_at(p.xz);
	float pick = hash_cell(home.xz * 17.3);
	float kind;
	float size;
	if (placed) {
		size = step(pick, many);
		kind = COLOR.r * 14.0;   // the slot, stored linear
	} else {
		// Patches: where this noise is high; what grows there is another one.
		size = inside * smoothstep(0.45, 0.6, land.r) * (1.0 - smoothstep(0.35, 0.7, land.g)) * step(pick, many) * step(-90.0, p.z);
		kind = 0.0;
		if (size >= 0.05) {
			size *= smoothstep(0.52, 0.6, textureLod(noise_tex, p.xz * 0.021 + 0.55, 0.0).r + (pick - 0.5) * 0.16) * clearing(p.xz, cam);
			kind = textureLod(noise_tex, p.xz * 0.009 + 0.13, 0.0).r * 6.0 + pick * 0.9 - 1.2;
		}
	}
	if (size < 0.05) {
		VERTEX = vec3(p.x, -50.0, p.z);
	} else {
		float cell = kind < 1.0 ? species.x : (kind < 2.0 ? species.y : (kind < 3.0 ? species.z : species.w));
		p.y = placed ? home.y - 0.02 : land_height(p.xz) - 0.02;
		vec3 local = (VERTEX - home) * size;
		VERTEX = p + local + bend(p, pick) * (1.0 - UV.y) * local.y * 0.7;
		float shade = mix(1.0, 0.6, UV.y) * (1.0 - 0.4 * land.g);
		float wet = 1.0 - wetness * 0.38;
		v_around = sky_light.rgb * (shade * wet);
		if (night_amount >= 0.05) {
			v_around += lamp_light(VERTEX) * wet;
		}
		vec3 t = thrown(vec3(0.0, 1.0, 0.0), main_dir.xyz, cam - VERTEX, vec4(0.35, 0.0, 0.0, 0.4));
		v_main = main_light.rgb * (cloud_shadow(p.xz) * wet) * (t.x + t.z * vec3(1.25, 1.1, 0.45));
		v_air = vec3(air_between(VERTEX - cam, VERTEX.y), 1.0);
		UV = vec2((cell + mix(0.02, 0.98, UV.x)) / 8.0, mix(0.02, 0.985, UV.y));
	}
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	mediump vec4 t = texture(flowers_tex, UV);
	vec2 texel = max(abs(dFdx(UV)) * vec2(1024.0, 128.0), abs(dFdy(UV)) * vec2(1024.0, 128.0));
	if (t.a * (1.0 + max(0.0, log2(max(max(texel.x, texel.y), 0.001))) * 0.3) < 0.45) {
		discard;
	}
	LAMPS_SEE(vec3(0.0, 1.0, 0.0))
	mediump vec3 c = to_linear(t.rgb);
	lit_colour = c;
	lit_material = vec4(0.35, 30.0, 0.0, 0.4);
	lit_base = c * v_around;
	lit_main = c * v_main;
	ALBEDO = vec3(0.0);
}
