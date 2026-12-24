// Inside the ghost train (GhostRide), where no sky reaches: only the lanterns, slime and candles near a point light
// it. Vertex alpha below 0.5: it shines by itself.
shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, cull_disabled;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/air.gdshaderinc"

uniform vec4 lamps[12];             // where, how far it reaches
uniform vec4 colours[12];           // linear, a: how much it flickers
uniform int lamp_count = 0;
uniform vec4 flash = vec4(0.0);     // a fright's own light: where, how strong
uniform vec3 flash_colour = vec3(0.8, 0.7, 1.0);

varying vec3 v_world;
varying vec3 v_n;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(FRONT_FACING ? v_n : -v_n);
	vec3 base = COLOR.rgb;
	float grime = 0.62 + 0.75 * texture(noise_tex, vec2(v_world.x + v_world.z * 0.7, v_world.y + v_world.z * 0.31) * 0.21).r;
	vec3 light = vec3(0.022, 0.016, 0.045) * (0.7 + 0.3 * n.y);
	for (int i = 0; i < lamp_count; i++) {
		vec3 d = lamps[i].xyz - v_world;
		float l = length(d);
		float q = l / lamps[i].w;
		if (q < 1.0) {
			float f = (1.0 - q * q) * (1.0 - q * q) / (0.35 + q * 3.0);
			float flicker = 1.0 - colours[i].a * (0.5 + 0.5 * sin(TIME * 11.0 + float(i) * 2.7) * sin(TIME * 7.3 + float(i)));
			light += colours[i].rgb * f * flicker * max(dot(n, d / max(l, 0.01)) * 0.8 + 0.2, 0.0);
		}
	}
	vec3 fd = flash.xyz - v_world;
	float fl = length(fd);
	light += flash_colour * flash.w * max(dot(n, fd / max(fl, 0.01)) * 0.7 + 0.3, 0.0) / (1.0 + fl * fl * 0.16);
	vec3 c = COLOR.a < 0.5 ? base * 1.6 : base * light * grime;
	// The dark swallows what is far.
	float far = length(v_world - CAMERA_POSITION_WORLD);
	c = mix(vec3(0.004, 0.003, 0.012), c, exp(-far * (COLOR.a < 0.5 ? 0.02 : 0.055)));
	ALBEDO = to_srgb(tone(c));
}
