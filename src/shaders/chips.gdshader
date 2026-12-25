// Splinters, sand, scraps, confetti: the small things a minigame throws about (GameFx). Each particle
// tumbles about its own axis and shrinks away at the end of its life; lit like everything else.
shader_type spatial;
render_mode ambient_light_disabled, fog_disabled, cull_disabled;
#include "res://src/shaders/common.gdshaderinc"
#define THIN
#include "res://src/shaders/light.gdshaderinc"

uniform float spin = 9.0;
uniform float shine = 0.0;      // sparks and confetti glitter

varying vec3 v_world;
varying vec3 v_n;

mat3 turned(vec3 axis, float a) {
	float s = sin(a);
	float c = cos(a);
	float k = 1.0 - c;
	return mat3(vec3(axis.x * axis.x * k + c, axis.x * axis.y * k + axis.z * s, axis.x * axis.z * k - axis.y * s),
			vec3(axis.x * axis.y * k - axis.z * s, axis.y * axis.y * k + c, axis.y * axis.z * k + axis.x * s),
			vec3(axis.x * axis.z * k + axis.y * s, axis.y * axis.z * k - axis.x * s, axis.z * axis.z * k + c));
}

void vertex() {
	float seed = fract(float(INSTANCE_ID) * 0.61803);
	float life = INSTANCE_CUSTOM.y;
	vec3 axis = normalize(vec3(seed - 0.5, 0.4, fract(seed * 7.0) - 0.5));
	mat3 m = turned(axis, life * spin * (0.5 + seed) + seed * 6.28);
	VERTEX = m * VERTEX * smoothstep(1.0, 0.7, life);
	NORMAL = m * NORMAL;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	AIR(v_world)
}

void fragment() {
	vec3 n = normalize(FRONT_FACING ? v_n : -v_n);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - v_world);
	float glint = pow(max(dot(reflect(-eye, n), normalize(sun_dir.xyz + vec3(0.0, 0.4, 0.0))), 0.0), 8.0) * shine;
	LIGHT_UP(COLOR.rgb, n, v_world, 1.0, COLOR.rgb * shine * 0.35 + vec3(glint), vec4(0.4, 30.0, 0.1, 0.2))
}
