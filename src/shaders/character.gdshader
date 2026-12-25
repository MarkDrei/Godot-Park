// People and animals: smooth bodies in rich colours, light wraps round them, a soft rim of sky
// light (wider on fur and feathers). COLOR.a tells what a person's surface is made of (BodyKit):
// 1 cloth with folds and weave, 0 skin the light shines into, 0.5 hair in strands with a sheen,
// 0.25 what gleams (glass, leather, metal). UV runs round the body and along it, 0 where there is none.
shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://src/shaders/common.gdshaderinc"
#define THIN
#include "res://src/shaders/light.gdshaderinc"

uniform float fur = 0.0;

varying vec3 v_world;
varying vec3 v_n;

void vertex() {
	if (IN_SHADOW_PASS) {
		VERTEX -= inverse(mat3(MODEL_MATRIX)) * sun_dir.xyz * 0.035;   // nobody casts stripes on their own cheek
	}
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	AIR(v_world)
}

void fragment() {
	vec3 n = normalize(v_n);
	vec3 c = pow(COLOR.rgb, vec3(1.16));
	vec4 material = vec4(0.45, 18.0, mix(0.07, 0.02, fur), 0.12 * fur);
	float ao = 1.0;
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	if (fur < 0.5) {
		float kind = COLOR.a;
		float near = 1.0 - smoothstep(5.0, 14.0, length(VERTEX));
		if (kind < 0.12) {          // skin: light creeps round it, reddish where it fades
			material = vec4(0.6, 26.0, 0.09, 0.14);
			c = mix(c, c * vec3(1.12, 0.86, 0.78), 0.5 * edge);
		} else if (kind < 0.38) {   // glass, leather, metal
			material = vec4(0.2, 90.0, 0.9, 0.0);
		} else if (kind < 0.7) {    // hair
			float strand = texture(noise_tex, vec2(UV.x * 7.0, UV.y * 0.35)).g * 0.6 + texture(noise_tex, vec2(UV.x * 17.0, UV.y * 0.6)).r * 0.4;
			c *= UV.x > 0.0 ? mix(1.0, 0.62 + 0.76 * strand, near) : 1.0;
			material = vec4(0.35, 22.0, 0.3, 0.1);
		} else if (UV.x > 0.0) {    // cloth
			float folds = texture(noise_tex, vec2(UV.x * 2.2, UV.y * 1.1)).r * 0.6 + texture(noise_tex, vec2(UV.x * 5.0, UV.y * 2.1) + 0.3).r * 0.4;
			c *= 0.86 + 0.28 * folds;
			ao = 0.92 + 0.16 * folds;
			material = vec4(0.4, 10.0, 0.03, 0.0);
		}
	}
	c = apply_wet(c);
	float rim = pow(edge, mix(3.0, 2.0, fur)) * (0.35 + 0.65 * max(n.y, 0.0));
	LIGHT_UP(c, n, v_world, ao, (c * mix(0.5, 1.3, fur) + 0.1) * sky_light.rgb * rim * 0.8, material)
}
