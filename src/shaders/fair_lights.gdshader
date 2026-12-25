// Fair bulbs: lit a little by day, bright at night, with a chase running through them
// (a wave along the model's local position, so a ring of bulbs on a turning wheel keeps it).
// With `chase` 0, or a vertex alpha of 0, they are steady lamps (light panels, tubes), brighter
// by day.
shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/light.gdshaderinc"

uniform float strength = 2.6;
uniform float day = 0.35;
uniform float speed = 3.5;
uniform float chase = 1.0;

varying vec3 v_local;
varying vec3 v_world;
varying vec3 v_n;

void vertex() {
	v_local = VERTEX;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	AIR(v_world)
}

void fragment() {
	float k = sin(dot(v_local, vec3(2.9, 2.3, 2.9)) - TIME * speed);
	float c = chase * COLOR.a;
	float lit = mix(1.0, mix(0.4, 1.0, smoothstep(-0.3, 0.5, k)), c);
	LIGHT_UP(COLOR.rgb * 0.7, v_n, v_world, 1.0, COLOR.rgb * (mix(0.9, day, c) + night_amount * strength) * lit, vec4(0.2, 60.0, 0.3, 0.0))
}
