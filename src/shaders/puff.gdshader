// Dust, sand, foam, spray: soft clouds that turn to the camera, swell and thin out (GameFx).
shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, shadows_disabled, cull_disabled;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/air.gdshaderinc"

varying float v_life;
varying float v_seed;
varying vec3 v_world;

void vertex() {
	v_seed = fract(float(INSTANCE_ID) * 0.61803);
	v_life = INSTANCE_CUSTOM.y;
	vec3 at = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz) * (0.45 + 0.9 * sqrt(v_life)) * (0.7 + 0.6 * v_seed);
	float a = v_seed * 6.28 + v_life * (v_seed - 0.5) * 2.0;
	vec2 q = vec2(VERTEX.x * cos(a) - VERTEX.y * sin(a), VERTEX.x * sin(a) + VERTEX.y * cos(a)) * size;
	v_world = at + INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y;
	VERTEX = (VIEW_MATRIX * vec4(v_world, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(1.0);
}

void fragment() {
	vec2 q = UV - 0.5;
	float d = length(q) * 2.0;
	float n = texture(noise_tex, UV * 0.35 + v_seed * 3.0).r;
	float a = smoothstep(1.0, 0.15, d + (n - 0.5) * 0.9) * COLOR.a * smoothstep(0.0, 0.08, v_life) * (1.0 - v_life) * (1.0 - v_life);
	vec3 sky = sky_light.rgb * 1.5 + haze.rgb * 0.5 * (1.0 - night_amount);
	// Lit by the sun and the ground, too: brighter than the shade and hardly blue.
	vec3 light = dot(sky, vec3(0.3, 0.6, 0.1)) * mix(vec3(1.0), vec3(1.55, 1.42, 1.2), 1.0 - night_amount);
	vec4 air = haze_at(v_world - CAMERA_POSITION_WORLD, v_world.y);
	ALBEDO = to_srgb(finish(COLOR.rgb * light * (0.85 + 0.3 * (0.5 - q.y)), air));
	ALPHA = clamp(a, 0.0, 1.0);
}
