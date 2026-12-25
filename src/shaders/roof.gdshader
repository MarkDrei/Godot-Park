// Pitched roofs: rows of rounded tiles following the slope, each a little different, moss in the
// damp corners, thick snow in winter. Works on any slanted face, no UV needed.
shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/light.gdshaderinc"
#include "res://src/shaders/relief.gdshaderinc"

varying vec3 v_world;
varying vec3 v_n;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	AIR(v_world)
}

void fragment() {
	vec3 n = normalize(v_n);
	vec3 c = COLOR.rgb;
	float height = 0.0;
	if (n.y > 0.12 && n.y < 0.985) {
		vec3 along = normalize(cross(vec3(0.0, 1.0, 0.0), n));
		vec3 up = cross(n, along);
		vec2 p = vec2(dot(v_world, along), dot(v_world, up));
		vec2 size = vec2(0.24, 0.32);
		float row = floor(p.y / size.y);
		p.x += mod(row, 2.0) * size.x * 0.5;
		vec2 id = vec2(floor(p.x / size.x), row);
		vec2 f = p / size - id;
		float px = footprint(p);
		float near = shown(px, 0.22);
		float r = hash_cell(id);
		c *= 1.0 + (r - 0.5) * 0.42 * shown(px, 0.7);
		c *= mix(vec3(1.0), mix(vec3(1.08, 0.97, 0.9), vec3(0.92, 0.98, 1.06), fract(r * 7.0)), 0.6 * near);
		float round_ = 1.0 - pow(abs(f.x * 2.0 - 1.0), 2.5);
		c *= mix(1.0, (0.62 + 0.38 * smoothstep(0.0, 0.3, round_)) * (0.6 + 0.4 * smoothstep(0.0, 0.14, f.y)), near);
		height = (round_ * 0.03 + (1.0 - f.y) * 0.025) * near;
		c = mix(c, c * 0.92, 1.0 - near);
	}
	c *= 0.86 + 0.28 * texture(noise_tex, v_world.xz * 0.12 + v_world.y * 0.05).r;
	float moss = smoothstep(0.6, 0.8, texture(noise_tex, v_world.xz * 0.21 + v_world.y * 0.1 + 0.5).r) * step(0.12, n.y);
	c = mix(c, vec3(0.12, 0.17, 0.05), moss * 0.22);
	float lying = 0.0;
	c = apply_wet(c);
	if (snow_amount > 0.02) {
		lying = smoothstep(0.12, 0.4, n.y + (texture(noise_tex, v_world.xz * 0.4).r - 0.5) * 0.3 - (1.0 - snow_amount) * 0.7);
		c = mix(c, SNOW, lying);
	}
	float close = 1.0 - smoothstep(20.0, 45.0, length(VERTEX));
	if (grade.w > 0.5 && close > 0.0) {
		n = relief_world(n, v_world, height * (1.0 - lying) * close);
	}
	LAMPS_SEE(n)
	LIGHT_UP(c, n, v_world, 1.0, vec3(0.0), vec4(0.1, mix(26.0, 80.0, wetness), mix(0.06, 0.4, wetness), 0.0))
}
