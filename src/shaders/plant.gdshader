// Trees, bushes, hedges and other plants on one surface (PlantKit): wood and cards with twigs.
// The season's palette colours the leaves; a card becomes a blossoming twig in spring and a bare
// one once its leaves have fallen. Everything sways in the wind, snow lies on top.
shader_type spatial;
render_mode ambient_light_disabled, fog_disabled, cull_disabled;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/light.gdshaderinc"
#include "res://src/shaders/land.gdshaderinc"

global uniform sampler2D plants_tex : filter_linear_mipmap, repeat_disable;
global uniform float wind_strength;
global uniform vec4 walker;      // where the player walks (EnvironmentController)

varying vec3 v_world;
varying vec3 v_n;
varying vec3 v_dark;
varying vec3 v_light;
varying vec3 v_other;        // blossom or bark (what the atlas masks in blue)
varying vec4 v_info;         // light in the crown, pick, 1 wood, 1 bare twig (the last three: one value per card)
varying flat float v_row;    // kind of plant (SeasonPalette.KINDS)

// Rows of SeasonPalette.KINDS.
const float CHESTNUT = 2.0;
const float BIRCH = 3.0;
const float CHERRY = 4.0;
const float WILLOW = 5.0;
const float FIR = 6.0;
const float PINE = 7.0;
const float FLOWER_BUSH = 9.0;
const float APPLE = 14.0;

vec3 bark_colour(float row) {
	if (row == BIRCH) {
		return vec3(0.74, 0.72, 0.67);
	} else if (row == PINE) {
		return vec3(0.33, 0.15, 0.075);
	} else if (row == CHERRY || row == APPLE) {
		return vec3(0.17, 0.085, 0.062);
	} else if (row == 1.0) {
		return vec3(0.2, 0.17, 0.145);
	} else if (row == FIR || row == CHESTNUT) {
		return vec3(0.12, 0.078, 0.052);
	}
	return vec3(0.17, 0.105, 0.064);
}

// The flowers of a bush: each bush one of five colours.
vec3 bush_flower(float h) {
	if (h < 0.25) {
		return vec3(0.95, 0.68, 0.08);
	} else if (h < 0.5) {
		return vec3(0.78, 0.12, 0.38);
	} else if (h < 0.68) {
		return vec3(0.92, 0.9, 0.86);
	} else if (h < 0.86) {
		return vec3(0.42, 0.2, 0.72);
	}
	return vec3(0.86, 0.16, 0.1);
}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float turn = hash_cell(floor(root.xz * 1.7) + 0.5);    // each plant is a little different
	float row = floor(COLOR.b * 31.0 + 0.5);
	float when = year + (turn - 0.5) * 0.2;
	vec4 dark = season_colour(when, row, 0.0);
	vec4 light = season_colour(when, row, 1.0);
	float pick = COLOR.g;
	v_info = vec4(COLOR.r, pick, step(1.5, UV.x), 0.0);
	v_row = row;
	vec3 tint = mix(vec3(1.06, 0.98, 0.86), vec3(0.92, 1.02, 1.06), fract(turn * 7.3)) * (0.9 + 0.2 * fract(turn * 13.7));
	v_dark = dark.rgb * tint;
	v_light = light.rgb * tint;
	v_other = bark_colour(row);
	if (v_info.z < 0.5) {
		vec2 cell = floor(UV * 4.0);
		vec2 q = UV * 4.0 - cell;
		if (pick > dark.a) {
			bool woody = row < 5.5 || row == 8.0 || row == FLOWER_BUSH || row == APPLE;
			if (woody && pick < dark.a + (1.0 - dark.a) * 0.72) {
				UV = (vec2(3.0, 1.0) + q) * 0.25;   // a bare twig
				v_info.w = 1.0;
			} else {
				VERTEX = vec3(0.0);
			}
		} else if (fract(pick * 7.31) < light.a) {
			if (row == CHERRY || row == APPLE) {
				UV = ((cell.y > 2.5 ? vec2(1.0, 3.0) : vec2(1.0, 1.0)) + q) * 0.25;
				v_other = row == CHERRY ? mix(vec3(0.95, 0.42, 0.6), vec3(1.0, 0.74, 0.82), turn) : vec3(1.0, 0.86, 0.88);
			} else {
				UV = (vec2(2.0, 3.0) + q) * 0.25;
				v_other = row == CHESTNUT ? vec3(0.95, 0.88, 0.78) : bush_flower(turn);
			}
		}
	}
	if (row == BIRCH || v_info.w < 0.5 && v_other == bark_colour(row)) {
		v_other = v_info.z > 0.5 ? v_other : vec3(0.15, 0.09, 0.055);   // the twigs between leaves are brown on every tree
	}
	// Wind: the whole plant leans and swings, each twig trembles.
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float high = max(world.y - root.y, 0.0);
	float gust = 0.6 + 0.8 * textureLod(noise_tex, root.xz * 0.006 - vec2(TIME * 0.03, TIME * 0.012), 0.0).r;
	float swing = sin(TIME * 0.9 + root.x * 0.21 + root.z * 0.17);
	float tremble = sin(TIME * (2.2 + pick * 1.6) + pick * 40.0 + world.x * 0.7);
	vec3 push = vec3(0.8, 0.0, 0.5) * (swing * 0.4 + 0.35) * high * high * 0.0022;
	push += vec3(tremble, 0.35 * tremble, sin(TIME * 1.7 + pick * 23.0)) * COLOR.a * 0.055;
	push *= gust * wind_strength * 1.6;
	if (IN_SHADOW_PASS) {
		push -= sun_dir.xyz * (v_info.z > 0.5 ? 0.05 : 0.3);   // a leaf must not cast stripes on itself
	}
	VERTEX += inverse(mat3(MODEL_MATRIX)) * push;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_n);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);   // both sides are lit alike
	vec3 c;
	float shade = v_info.x;
	vec4 material;
	if (v_info.z > 0.5) {
		// Bark: furrows along the branch; white with dark marks on birches.
		vec2 q = vec2(UV.x * 1.0, UV.y);
		float furrow = texture(noise_tex, vec2(q.x * 1.0, q.y * 0.16)).r * 0.6 + texture(noise_tex, vec2(q.x * 2.0, q.y * 0.4)).g * 0.4;
		c = v_other * (0.55 + 0.9 * furrow);
		if (v_row == BIRCH) {
			float marks = texture(noise_tex, vec2(q.x * 0.5, q.y * 0.9)).r + 0.5 * texture(noise_tex, vec2(q.x * 1.0, q.y * 2.3)).b;
			c = mix(v_other * (0.86 + 0.2 * furrow), vec3(0.03), smoothstep(0.93, 1.02, marks));
		} else if (v_row == PINE) {
			c = mix(c * vec3(0.6, 0.72, 0.85), c * 1.25, smoothstep(1.0, 4.5, v_world.y - land_height(v_world.xz)));
		}
		c = apply_snow(c, n.y, 1.0, v_world.xz);
		shade = 0.62 + 0.38 * smoothstep(0.0, 0.7, v_world.y - land_height(v_world.xz));
		material = vec4(0.15, 16.0, 0.02, 0.0);
	} else {
		// Leaves right in front of the camera, and those between it and the player, thin out.
		if (!IN_SHADOW_PASS) {
			vec3 to_leaf = v_world - CAMERA_POSITION_WORLD;
			vec3 to_player = walker.xyz + vec3(0.0, walker.w * 0.6, 0.0) - CAMERA_POSITION_WORLD;
			float far_player = length(to_player);
			float along = dot(to_leaf, to_player / max(far_player, 0.01));
			float aside = length(to_leaf - to_player / max(far_player, 0.01) * along);
			// (Not in the first person, where the camera is the player: photos, rides, the telescope.)
			float lane = along > 0.0 && along < far_player - 0.3 && far_player > 1.2 && far_player < 16.0 ? smoothstep(0.5, 1.5, aside / (0.35 + 0.65 * along / max(far_player, 0.01))) : 1.0;
			float stay = min(smoothstep(0.7, 2.6, length(to_leaf)), lane);
			float grid = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
			if (stay < 0.995 && stay < grid + 0.02) {
				discard;
			}
		}
		vec4 t = texture(plants_tex, UV, -1.0);   // one mipmap sharper: the leaves stay visible in the distance
		// Leaves thin out in the smaller mipmaps: keep the crown full. Cards seen from the edge fade.
		vec2 texel = max(abs(dFdx(UV)), abs(dFdy(UV))) * 1024.0;
		float a = t.a * (1.0 + max(0.0, log2(max(max(texel.x, texel.y), 0.001)) - 1.0) * (v_row == WILLOW ? 0.05 : 0.18));
		float facing = abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), VIEW));
		if (a < 0.4 + 0.6 * (1.0 - smoothstep(0.05, 0.3, facing))) {
			discard;
		}
		vec3 leaf = mix(v_dark, v_light, clamp(t.g * 0.85 + v_info.y * 0.3 - 0.12, 0.0, 1.0)) * (0.28 + 1.25 * t.r);
		c = mix(leaf, v_other * (v_info.w > 0.5 ? 0.45 + 1.1 * t.r : 0.35 + 0.8 * t.r), t.b);
		c *= 0.62 + 0.38 * shade;
		// Snow in the crown: on the upper sides, hoarfrost on bare twigs.
		float white = v_info.w > 0.5 ? 0.62 * snow_amount * (0.5 + 0.5 * n.y + 0.3 * t.r)
			: smoothstep(0.35, 0.75, n.y * 0.4 + t.r * 0.95 + snow_amount * 0.34 - 0.42) * step(0.02, snow_amount);
		c = mix(c, SNOW * (0.72 + 0.3 * t.r), clamp(white, 0.0, 0.94));
		material = vec4(0.5, 14.0, 0.05, v_info.w > 0.5 ? 0.0 : 0.55);
	}
	c *= 1.0 - 0.18 * wetness;
	LIGHT_UP(c, n, v_world, 0.62 + 0.5 * shade, vec3(0.0), material)
}
