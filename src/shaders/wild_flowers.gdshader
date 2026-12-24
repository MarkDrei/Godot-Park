// Wild flowers in the meadows round the camera (GrassField), in patches of one kind; which kinds
// bloom changes with the season.
shader_type spatial;
render_mode ambient_light_disabled, fog_disabled, cull_disabled, world_vertex_coords;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/light.gdshaderinc"
#include "res://src/shaders/land.gdshaderinc"
#include "res://src/shaders/field.gdshaderinc"

uniform sampler2D flowers_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 species = vec4(4.0, 5.0, 3.0, 6.0);
uniform float many = 1.0;
uniform bool placed = false;     // flowers of a bed (NatureModels.flower), where they were planted

varying vec3 v_world;
varying float v_shade;

void vertex() {
	vec3 home = MODEL_MATRIX[3].xyz;
	float inside = 1.0;
	vec3 p = placed ? home : place(home.xz, CAMERA_POSITION_WORLD, -CAMERA_DIRECTION_WORLD, inside);
	vec4 land = land_at(p.xz);
	float pick = hash_cell(home.xz * 17.3);
	// Patches: where this noise is high; what grows there is another one.
	float patch_ = texture(noise_tex, p.xz * 0.021 + 0.55).r;
	float size = inside * smoothstep(0.45, 0.6, land.r) * (1.0 - smoothstep(0.35, 0.7, land.g)) * clearing(p.xz, CAMERA_POSITION_WORLD);
	size *= smoothstep(0.52, 0.6, patch_ + (pick - 0.5) * 0.16) * step(pick, many) * step(-90.0, p.z);
	float kind = texture(noise_tex, p.xz * 0.009 + 0.13).r * 6.0 + pick * 0.9 - 1.2;
	if (placed) {
		size = step(pick, many) * 1.0;
		kind = COLOR.r * 14.0;   // the slot, stored linear
	}
	float cell = kind < 1.0 ? species.x : (kind < 2.0 ? species.y : (kind < 3.0 ? species.z : species.w));
	if (size < 0.05) {
		VERTEX = vec3(p.x, -50.0, p.z);
	} else {
		p.y = placed ? home.y - 0.02 : land_height(p.xz) - 0.02;
		vec3 local = (VERTEX - home) * size;
		VERTEX = p + local + bend(p, pick) * (1.0 - UV.y) * local.y * 0.7;
	}
	UV = vec2((cell + mix(0.02, 0.98, UV.x)) / 8.0, mix(0.02, 0.985, UV.y));
	v_shade = mix(1.0, 0.6, UV.y) * (1.0 - 0.4 * land.g);
	v_world = VERTEX;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec4 t = texture(flowers_tex, UV);
	vec2 texel = max(abs(dFdx(UV)) * vec2(1024.0, 128.0), abs(dFdy(UV)) * vec2(1024.0, 128.0));
	if (t.a * (1.0 + max(0.0, log2(max(max(texel.x, texel.y), 0.001))) * 0.3) < 0.45) {
		discard;
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	LIGHT_UP(apply_wet(to_linear(t.rgb)), vec3(0.0, 1.0, 0.0), v_world, v_shade, vec3(0.0), vec4(0.35, 30.0, 0.0, 0.4))
}
