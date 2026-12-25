// Static props: vertex colour with a fine grain, darker towards the ground, snow on what faces
// up, wet in the rain.
shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/light.gdshaderinc"

uniform float snow_factor = 1.0;
uniform bool all_snow = false;   // heaps of snow (SeasonalDecor)

varying vec3 v_world;
varying vec3 v_n;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	AIR(v_world)
}

void fragment() {
	vec3 a = abs(v_n);
	vec2 q = a.y > max(a.x, a.z) ? v_world.xz : (a.x > a.z ? v_world.zy : v_world.xy);
	vec3 c = COLOR.rgb * (0.82 + 0.36 * texture(detail_tex, q * 0.45).a);
	c = all_snow ? SNOW * (0.94 + 0.1 * texture(detail_tex, q * 0.7).a) : apply_snow(c, v_n.y, snow_factor, v_world.xz);
	c = apply_wet(c);
	LIGHT_UP(c, v_n, v_world, 1.0, vec3(0.0), vec4(all_snow ? 0.4 : 0.12, mix(24.0, 70.0, wetness), mix(0.03, 0.25, wetness), 0.0))
}
