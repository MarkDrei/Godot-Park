// The ground: lawn in the season's colours, bare ground (sand, gravel, earth, rock) in the vertex
// colour (alpha: how much of the ground is grass, UV: how pebbly and earthy the bare ground is,
// x -1 rock; TerrainBuilder.GRAINS). Where they meet the edge is ragged. Fallen leaves and petals
// lie under the trees that shed them, the crowns and walls shade it softly, snow covers it.
shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/light.gdshaderinc"
#include "res://src/shaders/land.gdshaderinc"
#include "res://src/shaders/relief.gdshaderinc"
#include "res://src/shaders/rock.gdshaderinc"
#include "res://src/shaders/fallen.gdshaderinc"

varying vec3 v_world;
varying mediump vec3 v_n;
varying mediump vec3 v_lawn;      // the lawn's colour: patches many metres wide, so once per corner is enough

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = NORMAL;
	v_lawn = grass_colour(v_world.xz);
	FALLEN_VERTEX
	AIR(v_world)
}

void fragment() {
	vec2 p = v_world.xz;
	bool fine_look = grade.w > 0.5;      // not on the low quality level
	mediump vec4 land = land_at(p);
	mediump vec4 fine = texture(detail_tex, p * 0.55);
	mediump vec4 rough = texture(noise_tex, p * 0.31);

	// Lawn: blades up close, the colour of the grass that stands on it.
	mediump vec3 c = v_lawn * (0.48 + 0.75 * fine.r + 0.14 * rough.g);
	mediump float grass = 1.0;
	mediump vec3 n = v_n;
	mediump float shade = (1.0 - 0.42 * smoothstep(0.1, 1.0, land.g)) * (1.0 - 0.5 * land.b);
	mediump float shine = 0.0;
	float height = 0.0;
	mediump float relief_near = 0.0;
	if (COLOR.a < 0.995) {
		float f = footprint(p);
		// Bare ground: pebbles, earth or sand; mottled so large areas don't look flat.
		mediump float pebbly = max(UV.x, 0.0);
		mediump float grain = mix(mix(fine.a, fine.b, UV.y), fine.g, pebbly);
		mediump vec3 bare = COLOR.rgb * (0.62 + 0.76 * grain) * (0.86 + 0.28 * rough.r);
		height = pebbly * fine.g * 0.03 + UV.y * fine.b * 0.02;
		mediump float sand = clamp(1.0 - abs(UV.x) - UV.y, 0.0, 1.0);
		if (sand > 0.05 && fine_look && f < 0.45) {
			// Ripples left by the wind, here and there a shell or a pebble.
			float ripple = sin((p.y + p.x * 0.35) * 13.0 + rough.r * 11.0 + textureLod(noise_tex, p * 0.05, 0.0).r * 24.0);
			bare *= 1.0 + sand * ripple * 0.035 * shown(f, 0.45);
			mediump float bits = smoothstep(0.86, 0.93, textureLod(detail_tex, p.yx * 0.17 + 0.3, 0.0).g) * smoothstep(0.6, 0.7, rough.g) * sand * shown(f, 0.2);
			bare = mix(bare, vec3(0.8, 0.74, 0.66), bits * 0.6);
			height += sand * (ripple * 0.007 + fine.a * 0.008);
		}
		if (UV.x < -0.02) {
			float crag;
			vec3 rock = rock_look(COLOR.rgb, v_world, normalize(v_n), water_tex, crag);
			bare = mix(bare, rock, min(-UV.x * 1.6, 1.0));
			height += crag;
		}
		mediump float edge = COLOR.a + (rough.r - 0.5) * 0.75 + (fine.r - 0.5) * 0.5;
		grass = smoothstep(0.42, 0.62, edge) * step(0.01, COLOR.a);
		c = mix(bare, c, grass);
		relief_near = (UV.x < -0.02 ? 1.0 : 1.0 - smoothstep(14.0, 40.0, length(VERTEX))) * (1.0 - grass);
	}
	c = fallen_on(c, p, land, rough, 1.5, 0.18);
	c = apply_wet(c);

	// Snow: thinner under the crowns, blades and earth show where it is thin; it glitters.
	mediump float snow = 0.0;
	if (snow_amount > 0.01) {
		snow = snow_amount * 1.35 - land.g * 0.4 - (rough.r - 0.5) * 0.55 - (fine.r - 0.5) * 0.3 * grass;
		snow = smoothstep(0.28, 0.62, snow) * (UV.x < -0.02 ? smoothstep(0.32, 0.6, v_n.y + (rough.g - 0.5) * 0.5) : smoothstep(0.55, 0.75, v_n.y));
		mediump vec3 white = SNOW * (0.93 + 0.12 * fine.a) * mix(vec3(1.0), vec3(0.93, 0.96, 1.02), rough.g);
		c = mix(c, white, snow);
		if (fine_look && length(VERTEX) < 25.0) {
			shine = snow * pow(texture(noise_tex, p * 1.9 + VIEW.xy * 0.06).a, 34.0) * detail(p, 0.05) * 6.0;
		}
	}

	// Under water: darker, with a net of light; the rim just above it is wet.
	float under = -0.35 - v_world.y;
	if (under > -0.16) {
		c *= 1.0 - 0.42 * smoothstep(-0.16, 0.02, under);
		if (fine_look && under > 0.0) {
			mediump float net = min(texture(water_tex, p * 0.17 + vec2(TIME * 0.014, TIME * 0.006)).b, texture(water_tex, p * 0.21 - vec2(TIME * 0.009, TIME * 0.016)).b);
			c *= 1.0 + net * smoothstep(0.02, 0.2, under) * smoothstep(1.6, 0.3, under) * (1.0 - snow_amount) * 2.6;
		}
	}

	if (fine_look && relief_near > 0.1) {
		n = relief_world(normalize(n), v_world, height * (1.0 - snow) * relief_near);
		LAMPS_SEE(n)
	}
	shine += 0.35 * wetness * (1.0 - grass);
	LIGHT_UP(c, normalize(n), v_world, shade, vec3(0.0), vec4(0.1 + 0.25 * snow, 40.0, shine, 0.0))
}
