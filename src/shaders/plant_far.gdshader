// The trees further away than tree_near (TreeField): beyond the reach of the shadows and of the
// lamps, too far to see them sway. The light of a card is worked out at its corners and goes right
// into its colours, so a pixel only cuts out the twig and mixes them. The full version is
// plant_body.gdshaderinc, their looks have to agree.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, skip_vertex_transform;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/air.gdshaderinc"
#include "res://src/shaders/land.gdshaderinc"
#include "res://src/shaders/plant_kinds.gdshaderinc"

global uniform vec4 main_dir;
global uniform vec4 main_light;
global uniform vec4 now;         // x the time of the year, z tree_near (EnvironmentController)

varying mediump vec3 v_dark;     // the season's darker and lighter leaf colour in this light
varying mediump vec3 v_light;
varying mediump vec3 v_other;    // blossom or bark
varying mediump vec4 v_haze;     // the air's colour in front of it, a: how thick it is
varying mediump vec3 v_card;     // x how light the twig is, y 1 wood, 2 leaves, 3 bare twig; z how much smaller copies thin out

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz + CUSTOM0.xyz;
	vec3 at = VERTEX + MODEL_MATRIX[3].xyz;
	vec2 off = root.xz - CAMERA_POSITION_WORLD.xz;
	bool gone = dot(off, off) < now.z * now.z;
	float turn = hash_cell(floor(root.xz * 1.7) + 0.5);    // each plant is a little different
	float row = floor(COLOR.b * 31.0 + 0.5);
	float when = now.x + (turn - 0.5) * 0.2;
	vec4 dark = season_colour(when, row, 0.0);
	vec4 light_ = season_colour(when, row, 1.0);
	bool wood = UV.x > 1.5;
	float bare;
	vec3 other = dress(row, turn, COLOR.g, wood, dark.a, light_.a, UV, bare, gone);
	POSITION = vec4(0.0, 0.0, 2.0, 1.0);          // outside the picture
	if (!gone) {
		vec3 n = NORMAL;
		vec3 view = CAMERA_POSITION_WORLD - at;
		float shade = wood ? 0.62 + 0.38 * smoothstep(0.0, 0.7, at.y - root.y) : COLOR.r;
		float facing = dot(n, main_dir.xyz);
		float wrap = wood ? 0.15 : 0.5;
		float lit = max((facing + wrap) / (1.0 + wrap), 0.0);
		float d = length(view);
		float against = max(-dot(view, main_dir.xyz) / d, 0.0);
		float through = wood || bare > 0.5 ? 0.0 : 0.55 * (0.25 + 0.75 * against * against * against) * (1.0 - lit * 0.6);
		vec3 lights = sky_dome(n.y) * (0.62 + 0.5 * shade) + main_light.rgb * cloud_shadow(root.xz) * (lit + through * vec3(1.25, 1.1, 0.45));
		if (night_amount >= 0.05) {
			lights += lamp_light(at) * (0.6 + 0.4 * abs(n.y));
		}
		float inside = wood ? 1.0 : 0.62 + 0.38 * shade;     // darker deep in the crown
		lights *= (1.0 - 0.18 * wetness) * inside;
		vec3 tint = mix(vec3(1.06, 0.98, 0.86), vec3(0.92, 1.02, 1.06), fract(turn * 7.3)) * (0.9 + 0.2 * fract(turn * 13.7));
		if (snow_amount > 0.01) {
			// Snow on the upper sides, hoarfrost on bare twigs.
			float white = wood ? smoothstep(0.5, 0.72, n.y - (1.0 - snow_amount) * 0.35)
				: (bare > 0.5 ? 0.62 * snow_amount * (0.65 + 0.5 * n.y) : smoothstep(0.35, 0.75, n.y * 0.4 + 0.45 + snow_amount * 0.34 - 0.42));
			white = clamp(white, 0.0, 0.94);
			vec3 snow = SNOW * 0.87 / inside;
			v_dark = mix(dark.rgb * tint, snow, white) * lights;
			v_light = mix(light_.rgb * tint, snow * 1.15, white) * lights;
			v_other = mix(other, snow, white) * lights;
		} else {
			v_dark = dark.rgb * tint * lights;
			v_light = light_.rgb * tint * lights;
			v_other = other * lights;
		}
		vec2 air = air_between(-view, at.y);
		v_haze = vec4(haze.rgb + haze_sun.rgb * air.y, 1.0 - exp(-air.x));
		v_card = vec3(COLOR.g * 0.3 - 0.12, wood ? 1.0 : 2.0 + bare, row == WILLOW ? 0.05 : 0.18);
		VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
		POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	}
}

void fragment() {
	mediump vec3 c = v_other;
	if (v_card.y > 1.5) {
		mediump vec4 t = texture(plants_tex, UV, -1.0);   // one mipmap sharper: the leaves stay visible in the distance
		// Leaves thin out in the smaller mipmaps: keep the crown full.
		vec2 texel = max(abs(dFdx(UV)), abs(dFdy(UV))) * 1024.0;
		if (t.a * (1.0 + max(0.0, log2(max(max(texel.x, texel.y), 0.001)) - 1.0) * v_card.z) < 0.4) {
			discard;
		}
		mediump vec3 leaf = mix(v_dark, v_light, clamp(t.g * 0.85 + v_card.x, 0.0, 1.0)) * (0.28 + 1.25 * t.r);
		c = mix(leaf, v_other * (v_card.y > 2.5 ? 0.45 + 1.1 * t.r : 0.35 + 0.8 * t.r), t.b);
	}
	// (As fog: the only linear way out of an unshaded material. ALBEDO is read as sRGB, turned linear
	// and back again, three gamma curves for nothing.)
	ALBEDO = vec3(0.0);
	FOG = vec4(tone(mix(c, v_haze.rgb, v_haze.a)), 1.0);
}
