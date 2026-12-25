// The body of the plant shaders. The season's palette colours the leaves; a card becomes a
// blossoming twig in spring and a bare one once its leaves have fallen. Everything sways in the
// wind, snow lies on top. A card is lit as a whole (all its corners share one normal), so vertex()
// works out its light and fragment() only cuts out the twig and mixes its colours.
// CUSTOM0: where a melted plant stands (StaticBatch, TreeField), CUSTOM1: a card's own normal.
#include "res://src/shaders/common.gdshaderinc"
#define THIN
#include "res://src/shaders/light.gdshaderinc"
#include "res://src/shaders/land.gdshaderinc"
#include "res://src/shaders/plant_kinds.gdshaderinc"

global uniform vec4 walker;      // where the player walks (EnvironmentController)
global uniform vec4 now;         // x the time of the year, y wind, z tree_near: up to where trees are drawn in full (TreeField)

varying mediump vec3 v_dark;     // the season's darker and lighter leaf colour; wood: the normal
varying mediump vec3 v_light;
varying mediump vec3 v_other;    // blossom or bark (what the atlas masks in blue)
varying mediump vec3 v_around;   // light from the sky, the ground and the lamps
varying mediump vec4 v_main;     // … from the sun, a: its shine
varying mediump vec4 v_card;     // y 1 wood, 2 leaves, 3 bare twig; w upwards; leaves: x how light the twig is, z how much smaller
                                 // copies thin out; wood: x 1 birch, 2 pine, z metres above the ground
varying vec2 v_place;            // wood: where on the branch; leaves: x > 0 near the camera or before the player, y how much
                                 // one looks at the card's face (below 0: it does not know, the pixel has to find out)

// Leaves right in front of the camera, and those between it and the player, thin out: how much
// stays (0..1) of what lies at `to_leaf` from the camera; `wider`: metres added to that lane.
float staying(vec3 to_leaf, vec3 cam, float wider) {
	vec3 to_player = walker.xyz + vec3(0.0, walker.w * 0.6, 0.0) - cam;
	float far_player = length(to_player);
	vec3 way = to_player / max(far_player, 0.01);
	float along = dot(to_leaf, way);
	float aside = length(to_leaf - way * along) - wider;
	// (Not in the first person, where the camera is the player: photos, rides, the telescope.)
	float lane = along > -wider && along < far_player - 0.3 + wider && far_player > 1.2 && far_player < 16.0
		? smoothstep(0.5, 1.5, aside / (0.35 + 0.65 * max(along, 0.0) / max(far_player, 0.01))) : 1.0;
	return min(smoothstep(0.7, 2.6, length(to_leaf) - wider), lane);
}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz + CUSTOM0.xyz;         // (melted plants: StaticBatch)
	float turn = hash_cell(floor(root.xz * 1.7) + 0.5);    // each plant is a little different
	float row = floor(COLOR.b * 31.0 + 0.5);
	float when = now.x + (turn - 0.5) * 0.2;
	vec4 dark = season_colour(when, row, 0.0);
	vec4 light_ = season_colour(when, row, 1.0);
	float pick = COLOR.g;
	bool wood = UV.x > 1.5;
	bool gone = false;
#ifdef NEAR_TREES
	gone = distance(root.xz, CAMERA_POSITION_WORLD.xz) >= now.z;
#endif
	float bare;
	vec3 other = dress(row, turn, pick, wood, dark.a, light_.a, UV, bare, gone);

	// Wind: the whole plant leans and swings, each twig trembles.
	float high = max(VERTEX.y - root.y, 0.0);
	float gust = 0.6 + 0.8 * textureLod(noise_tex, root.xz * 0.006 - vec2(TIME * 0.03, TIME * 0.012), 0.0).r;
	float swing = sin(TIME * 0.9 + root.x * 0.21 + root.z * 0.17);
	vec3 push = vec3(0.8, 0.0, 0.5) * ((swing * 0.4 + 0.35) * high * high * 0.0022);
	float tremble = sin(TIME * (2.2 + pick * 1.6) + pick * 40.0 + VERTEX.x * 0.7);
	push += vec3(tremble, 0.35 * tremble, sin(TIME * 1.7 + pick * 23.0)) * (COLOR.a * 0.055);
	VERTEX += push * (gust * now.y * 1.6);
	if (IN_SHADOW_PASS) {
		VERTEX -= sun_dir.xyz * (wood ? 0.05 : 0.3);   // a leaf must not cast stripes on itself
	}

	// Light.
	vec3 n = normalize(NORMAL);
	NORMAL = n;
	vec3 view = CAMERA_POSITION_WORLD - VERTEX;
	float over_ground = wood ? VERTEX.y - land_height(VERTEX.xz) : 0.0;
	float shade = wood ? 0.62 + 0.38 * smoothstep(0.0, 0.7, over_ground) : COLOR.r;
	vec4 material = wood ? vec4(0.15, 16.0, 0.02, 0.0) : vec4(0.5, 14.0, 0.05, bare > 0.5 ? 0.0 : 0.55);
	vec3 t = thrown(n, main_dir.xyz, view, material);
	float wet = 1.0 - 0.18 * wetness;
	v_around = sky_dome(n.y) * ((0.62 + 0.5 * shade) * wet);
	if (night_amount >= 0.05) {
		v_around += lamp_light(VERTEX) * ((0.6 + 0.4 * abs(n.y)) * wet);
	}
	float clear = cloud_shadow(root.xz);
	v_main = vec4(main_light.rgb * (t.x + t.z * vec3(1.25, 1.1, 0.45)) * (clear * wet), t.y * clear);
	v_air = vec3(air_between(-view, VERTEX.y), clear);

	// Colours.
	float inside = wood ? 1.0 : 0.62 + 0.38 * shade;     // darker deep in the crown
	vec3 tint = mix(vec3(1.06, 0.98, 0.86), vec3(0.92, 1.02, 1.06), fract(turn * 7.3)) * ((0.9 + 0.2 * fract(turn * 13.7)) * inside);
	v_dark = dark.rgb * tint;
	v_light = light_.rgb * tint;
	v_other = other * inside;
	if (wood) {
		v_card = vec4(row == BIRCH ? 1.0 : (row == PINE ? 2.0 : 0.0), 1.0, over_ground, n.y);
		v_place = UV;
		v_dark = n;           // a branch has few sides: which pixels look up shows only between its corners
	} else {
		v_card = vec4(pick * 0.3 - 0.12, 2.0 + bare, row == WILLOW ? 0.05 : 0.18, n.y);
		bool close = dot(view, view) < 300.0;
		v_place = vec2(close && staying(-view, CAMERA_POSITION_WORLD, 1.3) < 0.995 ? 1.0 : 0.0,
			CUSTOM1.xyz == vec3(0.0) ? -2.0 : abs(dot(normalize(view), CUSTOM1.xyz)));
	}
	if (gone) {
		VERTEX = root - vec3(0.0, 100.0, 0.0);
	}
}

#define v_bare step(2.5, v_card.y)

void fragment() {
	mediump vec3 c;
	if (v_card.y < 1.5) {
		// Bark: furrows along the branch; white with dark marks on birches.
		vec2 q = v_place;
		mediump float furrow = texture(noise_tex, vec2(q.x, q.y * 0.16)).r * 0.6 + texture(noise_tex, vec2(q.x * 2.0, q.y * 0.4)).g * 0.4;
		c = v_other * (0.55 + 0.9 * furrow);
		if (v_card.x > 1.5) {
			c = mix(c * vec3(0.6, 0.72, 0.85), c * 1.25, smoothstep(1.0, 4.5, v_card.z));
		} else if (v_card.x > 0.5) {
			mediump float marks = texture(noise_tex, vec2(q.x * 0.5, q.y * 0.9)).r + 0.5 * texture(noise_tex, vec2(q.x, q.y * 2.3)).b;
			c = mix(v_other * (0.86 + 0.2 * furrow), vec3(0.03), smoothstep(0.93, 1.02, marks));
		}
		if (snow_amount > 0.01) {
			c = apply_snow(c, normalize(v_dark).y, 1.0, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz);
		}
	} else {
		if (v_place.x > 0.0 && !IN_SHADOW_PASS) {
			mediump float stay = staying((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz, CAMERA_POSITION_WORLD, 0.0);
			mediump float grid = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
			if (stay < 0.995 && stay < grid + 0.02) {
				discard;
			}
		}
		mediump vec4 t = texture(plants_tex, UV, -1.0);   // one mipmap sharper: the leaves stay visible in the distance
		// Leaves thin out in the smaller mipmaps: keep the crown full. Cards seen from the edge fade.
		vec2 texel = max(abs(dFdx(UV)), abs(dFdy(UV))) * 1024.0;
		mediump float a = t.a * (1.0 + max(0.0, log2(max(max(texel.x, texel.y), 0.001)) - 1.0) * v_card.z);
		mediump float facing = v_place.y;
		if (facing < -1.0) {
			vec3 face = cross(dFdx(VERTEX), dFdy(VERTEX));
			float across = dot(face, VERTEX);
			facing = sqrt(across * across / max(dot(face, face) * dot(VERTEX, VERTEX), 1e-20));
		}
		if (a < 1.0 - 0.6 * smoothstep(0.05, 0.3, facing)) {
			discard;
		}
		mediump vec3 leaf = mix(v_dark, v_light, clamp(t.g * 0.85 + v_card.x, 0.0, 1.0)) * (0.28 + 1.25 * t.r);
		c = mix(leaf, v_other * (v_bare > 0.5 ? 0.45 + 1.1 * t.r : 0.35 + 0.8 * t.r), t.b);
		if (snow_amount > 0.01) {
			// Snow in the crown: on the upper sides, hoarfrost on bare twigs.
			mediump float white = v_bare > 0.5 ? 0.62 * snow_amount * (0.5 + 0.5 * v_card.w + 0.3 * t.r)
				: smoothstep(0.35, 0.75, v_card.w * 0.4 + t.r * 0.95 + snow_amount * 0.34 - 0.42);
			c = mix(c, SNOW * (0.72 + 0.3 * t.r), clamp(white, 0.0, 0.94));
		}
	}
	LAMPS_SEE(vec3(0.0, 1.0, 0.0))
	lit_colour = c;
	lit_material = vec4(0.5, 14.0, 0.05, 0.0);
	lit_base = c * v_around;
	lit_main = c * v_main.rgb + main_light.rgb * v_main.a;
	ALBEDO = vec3(0.0);
}
