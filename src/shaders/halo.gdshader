// Soft shine round lamps and fires at night (LampHalos): one card per lamp, turned to the camera,
// larger in fog, fading right before the lens.
shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, depth_draw_never, shadows_disabled, cull_disabled, world_vertex_coords;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/air.gdshaderinc"

varying float v_power;
varying vec3 v_colour;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec2 q = (VERTEX - at).xy;              // -1..1; instance scale is 1
	bool fire = COLOR.r < 0.5;
	vec3 to = at - CAMERA_POSITION_WORLD;
	float d = length(to);
	vec3 ahead = to / max(d, 0.01);
	vec3 right = normalize(cross(ahead, vec3(0.0, 1.0, 0.001)));
	vec3 up = cross(right, ahead);
	float mist = clamp(haze_sun.a * 60.0, 0.0, 1.0);
	float flicker = fire ? 0.85 + 0.15 * sin(TIME * 11.0 + at.x * 3.0) * sin(TIME * 7.3 + at.z) : 1.0;
	float size = (fire ? 1.9 : 1.35) * (1.0 + 1.2 * mist) + d * 0.004;
	VERTEX = at + (right * q.x + up * q.y) * size - ahead * 0.35;
	v_power = smoothstep(0.12, 0.7, night_amount) * smoothstep(0.8, 4.0, d) * flicker * (0.5 + 0.35 * mist) * exp(-d * haze.a * 0.8);
	v_colour = fire ? vec3(1.0, 0.5, 0.2) : vec3(1.0, 0.74, 0.42);
}

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float glow = pow(max(1.0 - d, 0.0), 2.6) * 0.75 + pow(max(1.0 - d, 0.0), 9.0) * 0.8;
	ALBEDO = v_colour * glow * v_power;
}
