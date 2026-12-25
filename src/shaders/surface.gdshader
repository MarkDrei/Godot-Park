// Paths, curbs, plazas, sidewalks, streets, bridges and bark: vertex colour with a pattern in relief.
// Paths and curbs carry UV (u along the path, v across from the middle, in metres); plazas carry the
// offset from their centre; bridges and trunks use their local coordinates (x along the bridge).
// Stones of every size come from one tiling texture (stones_tex: tone, hue, distance to the edges).
// Moss grows in the joints, leaves gather in autumn, snow is trodden down in the middle of the ways,
// puddles mirror the sky in the rain. Detail fades out with distance.
shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/light.gdshaderinc"
#include "res://src/shaders/land.gdshaderinc"
#include "res://src/shaders/relief.gdshaderinc"
#include "res://src/shaders/fallen.gdshaderinc"

global uniform sampler2D stones_tex : repeat_enable, filter_linear_mipmap;

uniform int pattern = 0;   // index in Materials.PATTERNS
uniform vec4 streets[16];  // asphalt: x or z of a street's axis, 0 along z / 1 along x, half its median, lanes each way

varying vec3 v_local;          // on the thing itself, also when it is melted with others (StaticBatch)
varying vec3 v_world;
varying mediump vec3 v_n;

void vertex() {
	v_local = CUSTOM0.xyz == vec3(0.0) ? VERTEX : CUSTOM0.xyz;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	FALLEN_VERTEX
	AIR(v_world)
}

const float ROWS = 16.0;   // stones along and across the texture

// The stone at `q` (stones along and across) of `size` metres: tone and hue (xy), how far to its
// edge along and across (zw, metres). A mipmap sharper than usual, since the joints smooth
// themselves; `f` the footprint of a pixel.
mediump vec4 stone_at(vec2 q, vec2 size, float f) {
	float texels = max(f * 15.0 / size.y, 1.0);
	mediump vec4 t = textureLod(stones_tex, q / ROWS, log2(texels));
	mediump vec2 d = max(t.ba - 0.03125 * texels, vec2(0.0));       // the texels beside the joint stand for the joint itself
	return vec4(t.rg, (d + min(d * 0.5, vec2(0.03125))) * size * 0.5);
}

// Per-stone tone and hue, grain, rounded edges and joints; `stone` its tone and hue (0..1), `edge` the
// distance to its edge, `f` the footprint of a pixel; `height` gets the relief in metres, `gap` 1 in the joints.
mediump vec3 shade_stones(mediump vec3 c, vec2 p, mediump vec2 stone, mediump float edge, float joint, float joint_dark, float tone_, float size, float bulge,
		float f, out float height, out mediump float gap) {
	mediump float aa = max(fwidth(edge), 1e-4);
	mediump float mid = shown(f, size);
	gap = (1.0 - smoothstep(joint - aa, joint + aa, edge)) * shown(f, 0.09);
	c *= 1.0 + (stone.x - 0.5) * tone_ * 1.5 * mid;
	c *= mix(vec3(1.0), mix(vec3(1.05, 0.99, 0.92), vec3(0.94, 1.0, 1.07), stone.y), mid);
	mediump float grain = texture(detail_tex, p * 0.6 + stone.x * 3.0).a;
	c *= 0.8 + 0.4 * grain;
	height = smoothstep(joint * 0.6, joint + 0.022, edge) * bulge + (stone.y - 0.5) * bulge * 0.35 + (grain - 0.5) * 0.004;
	return c * (1.0 - gap * (1.0 - joint_dark));
}

mediump vec3 paved(mediump vec3 c, vec2 p, vec2 size, float joint, float joint_dark, float tone_, float bulge, float f, out float height, out mediump float gap) {
	mediump vec4 t = stone_at(p / size, size, f);
	return shade_stones(c, p, t.rg, min(t.z, t.w), joint, joint_dark, tone_, size.x, bulge, f, height, gap);
}

// Stones laid in rings around a plaza's centre (p = offset from the centre, metres);
// every sixth ring is darker.
mediump vec3 rings(mediump vec3 c, vec2 p, float f, out float height, out mediump float gap) {
	float w = 0.42;
	float r = length(p);
	float row = floor(r / w);
	float rc = (row + 0.5) * w;
	float n = max(3.0, floor(TAU * rc / 0.5));
	mediump vec4 t = stone_at(vec2((atan(p.y, p.x) / TAU + 0.5) * n, r / w), vec2(TAU * rc / n, w), f);
	if (mod(row, 6.0) == 5.0) {
		c *= vec3(0.74, 0.7, 0.68);
	}
	return shade_stones(c, p, t.rg, min(t.z, t.w), 0.018, 0.55, 0.16, 0.5, 0.012, f, height, gap);
}

mediump vec3 bark(mediump vec3 c, vec3 l, out float height) {
	mediump float a = texture(noise_tex, vec2((l.x + l.z) * 0.9, l.y * 0.16)).r;
	mediump float b = texture(noise_tex, vec2((l.x - l.z) * 2.1, l.y * 0.35)).g;
	height = (a * 0.7 + b * 0.3) * 0.05;
	return c * (0.5 + 0.7 * a + 0.35 * b);
}

mediump vec3 asphalt(mediump vec3 c, vec2 w, float f, out float height) {
	mediump vec4 fine = texture(detail_tex, w * 0.5);
	mediump float big = texture(noise_tex, w * 0.03).r;
	c *= 0.82 + 0.3 * big + 0.22 * (fine.g - 0.5) * shown(f, 0.2) + 0.2 * (fine.a - 0.5);
	// Cracks filled with tar, patches of newer asphalt.
	mediump float crack = smoothstep(0.62, 0.9, texture(water_tex, w * 0.045).b) * smoothstep(0.5, 0.7, texture(noise_tex, w * 0.017 + 0.4).r);
	c *= 1.0 - 0.38 * crack * shown(f, 0.6);
	height = (fine.g - 0.5) * 0.006;
	return c;
}

// Two tracks in every lane of the town's streets, where tyres clear the snow; `lane` 1 between the kerbs' parking strips.
float tyre_tracks(vec2 w, float ragged, out float lane) {
	float tracks = 0.0;
	lane = 0.0;
	for (int i = 0; i < 16; i++) {
		vec4 s = streets[i];
		if (s.w < 0.5) {
			break;
		}
		float d = abs((s.y < 0.5 ? w.x : w.y) - s.x) - s.z;
		if (d > 0.0 && d < s.w * 3.5) {
			lane = 1.0;
			tracks = max(tracks, 1.0 - smoothstep(0.14, 0.62, abs(abs(fract(d / 3.5) - 0.5) * 3.5 - 0.8) + ragged));
		}
	}
	return tracks;
}

mediump vec3 gravel(mediump vec3 c, vec2 w, out float height) {
	mediump float a = texture(detail_tex, w * 0.62).g;
	mediump float b = texture(detail_tex, w.yx * 0.27 + 0.4).g;
	mediump float big = texture(noise_tex, w * 0.09).r;
	height = (a - 0.5) * 0.03;
	return c * (0.5 + 0.72 * a + 0.3 * b) * (0.86 + 0.26 * big);
}

mediump vec3 earth(mediump vec3 c, vec2 w, float across, out float height) {
	mediump vec4 a = texture(detail_tex, w * 0.5);
	mediump float b = texture(detail_tex, w.yx * 0.23 + 0.7).b;
	c *= (0.45 + 0.7 * a.b + 0.4 * b) * (1.0 + 0.1 * (1.0 - smoothstep(0.15, 0.6, abs(across))));   // trodden middle
	mediump float stone = smoothstep(0.62, 0.8, a.g) * smoothstep(0.5, 0.65, texture(noise_tex, w * 0.4).r);
	height = (a.b - 0.5) * 0.025 + stone * 0.02;
	return mix(c, vec3(0.3, 0.29, 0.27) * (0.5 + a.g), stone * 0.75);
}

mediump vec3 planks(mediump vec3 c, vec3 l, float f, out float height) {
	float along = l.z * 0.7 + l.y * 0.7;
	mediump float grain = texture(noise_tex, vec2(l.x * 2.3, along * 0.09)).r * 0.55 + texture(noise_tex, vec2(l.x * 5.1, along * 0.21)).g * 0.45;
	mediump float near = shown(f, 0.25);
	c *= mix(1.0, 0.62 + 0.76 * grain, near);
	c *= 0.86 + 0.3 * texture(noise_tex, vec2(l.x * 0.9, along * 0.02)).r;
	float s;
	mediump float knot = pebbles(vec2(l.x * 3.0, l.z * 0.8), 2.0, 0.08, s);
	height = grain * 0.008 * near;
	return c * (1.0 - 0.5 * knot * near);
}

void fragment() {
	mediump vec3 c = COLOR.rgb;
	vec2 w = v_world.xz;
	float f = footprint(w);
	float height = 0.0;
	mediump float gap = 0.0;
	mediump float across = 1.0;      // metres from the middle of a way, where feet go
	mediump float moss = 1.0;        // how readily moss settles
	bool way = false;
	if (pattern == 0) {
		c = paved(c, UV, vec2(0.42, 0.28), 0.014, 0.5, 0.18, 0.012, f, height, gap);
		across = abs(UV.y);
		way = true;
	} else if (pattern == 1) {
		c = gravel(c, w, height);
		across = abs(UV.y);
		moss = 0.0;
		way = true;
	} else if (pattern == 2) {
		c = earth(c, w, UV.y, height);
		across = abs(UV.y);
		moss = 0.0;
		way = true;
	} else if (pattern == 3) {
		float q = UV.x / 0.9;            // one stone after the other: joints along the curb
		mediump vec2 t = textureLod(stones_tex, vec2(floor(q) + 0.5, 0.5) / ROWS, 0.0).rg;
		c = shade_stones(c, vec2(UV.x, 0.5), t, (0.5 - abs(fract(q) - 0.5)) * 0.9, 0.012, 0.5, 0.12, 0.9, 0.01, f, height, gap);
	} else if (pattern == 4) {
		c = planks(c, v_local, footprint(v_local.xz), height);
		moss = 0.3;
	} else if (pattern == 5) {
		c = paved(c, vec2(v_local.z, v_local.x), vec2(0.26, 0.2), 0.022, 0.45, 0.3, 0.03, f, height, gap);
	} else if (pattern == 6) {
		mediump vec3 a = abs(normalize(cross(dFdx(v_local), dFdy(v_local))));
		vec2 p = a.y > 0.7 ? v_local.xz : (a.x > a.z ? v_local.zy : v_local.xy);
		c = paved(c, p, vec2(0.7, 0.32), 0.022, 0.5, 0.34, 0.02, footprint(p), height, gap);
	} else if (pattern == 7) {
		c = rings(c, UV, f, height, gap);
		way = true;
	} else if (pattern == 8) {
		c = bark(c, v_local, height);
	} else {
		c = asphalt(c, w, f, height);
		moss = 0.0;
		way = true;
	}
	mediump float up = v_n.y;
	mediump vec4 rough = texture(noise_tex, w * 0.23);
	mediump vec4 land = land_at(w);
	// Moss and grass in the joints and where nobody walks; none in winter.
	if (moss > 0.0) {
		mediump float green = moss * smoothstep(0.5, 0.75, texture(noise_tex, (up > 0.5 ? w : v_world.xy + v_world.zz) * 0.11 + 0.6).r + 0.18 * gap);
		c = mix(c, vec3(0.09, 0.15, 0.035) * (0.7 + 0.6 * rough.g), green * (0.12 + 0.6 * gap) * shown(f, 0.5));
	}

	// Leaves and petals lying on the ways under the trees.
	if (up > 0.6 && pattern != 8) {
		c = fallen_on(c, w, land, rough, 0.75, 0.0);
	}

	mediump float lying = 0.0;
	if (snow_amount > 0.01) {
		// Snow: swept from the middle of the ways and trodden grey there.
		float snow = snow_amount * 1.3 - (rough.r - 0.5) * 0.7 - (1.0 - gap) * 0.12;
		float trodden = 0.0;
		if (way) {
			// Ways are trodden in the middle, plazas here and there, streets are cleared but for some slush.
			float middle = pattern == 7 ? 0.55 : 1.0 - smoothstep(0.35, 1.5, across + (rough.g - 0.5) * 0.9);
			if (pattern == 9) {
				float ragged = (texture(noise_tex, w * 0.9).g - 0.5) * 0.5;
				float lane;
				middle = tyre_tracks(w, ragged, lane) * 1.6;
				snow += lane > 0.5 ? ragged * 0.8 - 0.12 : ragged * 1.2;   // ragged slush, not soft drifts
			}
			trodden = middle * 0.85 * (1.0 - 0.45 * smoothstep(0.75, 1.0, snow_amount));
		}
		lying = smoothstep(0.25, 0.6, snow - trodden * 0.75) * smoothstep(0.45, 0.7, up + (rough.g - 0.5) * 0.3) * step(0.02, snow_amount);
		c = mix(c, mix(c * 0.8 + 0.1, SNOW * 0.8, 0.45), trodden * smoothstep(0.1, 0.5, snow_amount) * (1.0 - lying) * 0.55);
		c = mix(c, SNOW * (0.92 + 0.12 * rough.g), lying);
	}

	// Rain: darker stone, puddles that mirror the sky and catch the drops.
	c = apply_wet(c);
	mediump float pool = 0.0;
	mediump vec3 glow = vec3(0.0);
	if (wetness > 0.05) {
		pool = up > 0.95 ? puddle(w, wetness) * (pattern == 2 ? 0.75 : 1.0) * (1.0 - lying) : 0.0;
		vec2 ripple = (texture(water_tex, w * 0.9 + vec2(TIME * 0.31, TIME * 0.23)).rg - 0.5) * 0.12 * pool;
		vec3 nn = normalize(v_n + vec3(ripple.x, 0.0, ripple.y));
		vec3 eye = normalize(CAMERA_POSITION_WORLD - v_world);
		float fresnel = 0.04 + 0.96 * pow(1.0 - max(dot(nn, eye), 0.0), 5.0);
		glow = sky_env(reflect(-eye, nn)) * fresnel * max(pool, 0.35 * wetness * max(up, 0.0));
		c *= 1.0 - 0.45 * pool;
	}
	mediump vec3 n = v_n;
	float near = 1.0 - smoothstep(12.0, 26.0, length(VERTEX));
	if (near > 0.0 && grade.w > 0.5) {
		n = relief_world(v_n, v_world, height * near * (1.0 - pool) * (1.0 - lying * 0.8));
		LAMPS_SEE(n)
	}
	mediump float shade = (1.0 - 0.3 * smoothstep(0.1, 1.0, land.g)) * (1.0 - 0.3 * land.b * step(0.5, up)) * (1.0 - 0.35 * gap);
	LIGHT_UP(c, n, v_world, shade, glow, vec4(0.08, mix(24.0, 160.0, max(pool, wetness * 0.6)), mix(0.04, 1.6, max(pool, wetness * 0.35)), 0.0))
}
