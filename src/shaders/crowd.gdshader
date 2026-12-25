// The people in the stands (Spectators): one simple figure, many instances. COLOR.a says what is what: 1 the
// clothes (the instance's colour), 0.7 hair, 0.4 skin (each has their own), 0 as painted. UV.x is 1 on the arms,
// which go up when they cheer (`cheer` 0..1).
shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/light.gdshaderinc"

uniform float cheer = 0.0;

varying vec3 v_world;
varying vec3 v_n;
varying vec4 v_custom;

void vertex() {
	float seed = INSTANCE_CUSTOM.w;
	v_custom = INSTANCE_CUSTOM;
	float mood = clamp(cheer * 1.6 - seed * 0.6, 0.0, 1.0);
	float beat = TIME * (5.0 + seed * 2.5) + seed * 40.0;
	// Arms: from the lap up over the head, waving.
	if (UV.x > 0.5) {
		vec3 hub = vec3(sign(VERTEX.x) * 0.19, 1.02, 0.0);
		float a = -mood * (2.5 + 0.35 * sin(beat));
		float s = sin(a);
		float c = cos(a);
		vec3 q = VERTEX - hub;
		VERTEX = hub + vec3(q.x, q.y * c - q.z * s, q.y * s + q.z * c);
		NORMAL = vec3(NORMAL.x, NORMAL.y * c - NORMAL.z * s, NORMAL.y * s + NORMAL.z * c);
	}
	VERTEX.y += abs(sin(beat)) * 0.14 * mood + sin(TIME * 1.1 + seed * 30.0) * 0.006;
	VERTEX.x += sin(TIME * 0.8 + seed * 50.0) * 0.02 * VERTEX.y;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	AIR(v_world)
}

void fragment() {
	vec3 c = COLOR.rgb;
	float who = fract(v_custom.w * 7.0);
	if (COLOR.a > 0.85) {
		c = v_custom.rgb;
	} else if (COLOR.a > 0.55) {
		c = who < 0.3 ? vec3(0.035, 0.02, 0.012) : (who < 0.6 ? vec3(0.13, 0.06, 0.025) : (who < 0.8 ? vec3(0.45, 0.28, 0.11) : vec3(0.4, 0.39, 0.38)));
	} else if (COLOR.a > 0.25) {
		c = mix(vec3(0.84, 0.58, 0.42), vec3(0.3, 0.14, 0.07), pow(fract(v_custom.w * 13.0), 3.0));
	}
	LIGHT_UP(c, normalize(v_n), v_world, 1.0, vec3(0.0), vec4(0.4, 14.0, 0.04, 0.0))
}
