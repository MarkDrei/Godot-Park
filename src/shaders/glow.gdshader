// Lamp glass, bulbs, flames: frosted glass that catches the sky by day, bright from within at night.
shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://src/shaders/common.gdshaderinc"
#define THIN
#include "res://src/shaders/light.gdshaderinc"

uniform float strength = 2.5;

varying vec3 v_world;
varying vec3 v_n;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	AIR(v_world)
}

void fragment() {
	vec3 n = normalize(v_n);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - v_world);
	float front = max(dot(n, eye), 0.0);
	vec3 mirror = sky_env(reflect(-eye, n)) * (0.08 + 0.6 * pow(1.0 - front, 3.0)) * (1.0 - night_amount);
	vec3 hot = mix(COLOR.rgb, vec3(1.0, 0.93, 0.78), 0.45 * front) * (0.55 + 0.75 * front * front);
	LIGHT_UP(COLOR.rgb * 0.75, n, v_world, 1.0, mirror + hot * night_amount * strength, vec4(0.35, 90.0, 0.6, 0.25))
}
