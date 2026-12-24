// Mountains, boulders and cut stone: layers and cracks in relief, moss and grass where soil can
// lie, snow on what is flat enough. Vertex alpha 0: a wooded slope seen from afar, a mottle of
// tree tops in the colours of the season.
shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/light.gdshaderinc"
#include "res://src/shaders/land.gdshaderinc"
#include "res://src/shaders/relief.gdshaderinc"
#include "res://src/shaders/rock.gdshaderinc"

global uniform sampler2D water_tex : repeat_enable, filter_linear_mipmap;

varying vec3 v_world;
varying vec3 v_n;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_n);
	float height;
	vec3 c = rock_look(COLOR.rgb, v_world, n, water_tex, height);
	float patchy = texture(noise_tex, v_world.xz * 0.045 + 0.3).r;
	float shade = 1.0;
	// Woods: crowns by the dozen, conifers among them, thinner towards the rock.
	float woods = smoothstep(0.35, 0.65, 1.0 - COLOR.a + (patchy - 0.5) * 0.9) * step(COLOR.a, 0.99);
	if (woods > 0.01) {
		vec2 q = v_world.xz + v_world.y * vec2(0.5, 0.3);
		float d = texture(noise_tex, q / 62.0).b;             // about 4.4 m from crown to crown
		float kind = texture(noise_tex, floor(q / 4.4) * 0.37).a;
		float crown = 1.0 - smoothstep(0.05, 0.62, d);
		vec3 leaf = kind < 0.45 ? season_colour(year, 6.0, 0.4 + kind).rgb
			: mix(season_colour(year + kind * 0.2 - 0.1, kind < 0.7 ? 0.0 : 1.0, 0.0), season_colour(year + kind * 0.2 - 0.1, kind < 0.7 ? 0.0 : 1.0, 1.0), kind).rgb;
		float bare = kind < 0.45 ? 1.0 : season_colour(year, 0.0, 0.0).a;
		leaf = mix(vec3(0.13, 0.1, 0.08), leaf, bare);
		c = mix(c, leaf * (0.3 + 0.85 * crown), woods);
		shade = mix(1.0, 0.5 + 0.5 * crown, woods);
		height = mix(height, crown * 1.6, woods);
		n = normalize(mix(n, vec3(0.0, 1.0, 0.0), 0.35 * woods));
	}
	// Grass and moss on ledges.
	float ledge = smoothstep(0.72, 0.92, n.y + (patchy - 0.5) * 0.4) * (1.0 - woods) * step(COLOR.a, 0.99);
	c = mix(c, grass_colour(v_world.xz) * 0.8, ledge * 0.75);
	float moss = smoothstep(0.55, 0.75, texture(noise_tex, v_world.xz * 0.19 + v_world.y * 0.13).r) * smoothstep(0.1, 0.7, n.y);
	c = mix(c, vec3(0.1, 0.15, 0.04), moss * 0.35 * (1.0 - woods));
	c = apply_wet(c);
	float white = smoothstep(0.42, 0.66, n.y + (patchy - 0.5) * 0.5 - (1.0 - snow_amount) * 0.4 + 0.12 * (1.0 - woods)) * step(0.02, snow_amount);
	c = mix(c, SNOW * (0.85 + 0.2 * patchy), white * mix(1.0, 0.8, woods));
	float near = 1.0 - smoothstep(60.0, 260.0, length(VERTEX));
	if (grade.w > 0.5) {
		NORMAL = relief(normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz), VERTEX, height * (0.35 + 0.65 * near) * (1.0 - 0.8 * white));
	}
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	LIGHT_UP(c, wn, v_world, shade, vec3(0.0), vec4(0.12, mix(18.0, 60.0, wetness), mix(0.03, 0.3, wetness), 0.0))
}
