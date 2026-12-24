// Paths, curbs, plazas, sidewalks, streets, bridges and bark: vertex colour with a procedural
// pattern in relief. Paths and curbs carry UV (u along the path, v across from the middle, in
// metres); plazas carry the offset from their centre; bridges and trunks use their local
// coordinates (x along the bridge). Moss grows in the joints, leaves gather in autumn, snow is
// trodden down in the middle of the ways, puddles mirror the sky in the rain. Detail fades out
// with distance.
shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/light.gdshaderinc"
#include "res://src/shaders/land.gdshaderinc"
#include "res://src/shaders/relief.gdshaderinc"

#include "res://src/shaders/fallen.gdshaderinc"

uniform int pattern = 0;   // index in Materials.PATTERNS
uniform vec4 streets[16];  // asphalt: x or z of a street's axis, 0 along z / 1 along x, half its median, lanes each way

varying vec3 v_local;
varying vec3 v_local_n;
varying vec3 v_world;
varying vec3 v_n;

void vertex() {
	v_local = VERTEX;
	v_local_n = NORMAL;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	FALLEN_VERTEX
}

// Per-stone tone and hue, grain, rounded edges and joints for any stone layout; `height` gets the
// relief in metres, `gap` 1 in the joints.
vec3 shade_stones(vec3 c, vec2 p, vec2 id, float edge, float joint, float joint_dark, float tone, float size, float bulge,
		out float height, out float gap) {
	float aa = max(fwidth(edge), 1e-4);
	float near = detail(p, 0.09);
	float mid = detail(p, size);
	float r = hash_cell(id);
	float r2 = hash_cell(id + 31.7);
	gap = (1.0 - smoothstep(joint - aa, joint + aa, edge)) * near;
	c *= 1.0 + (r - 0.5) * tone * 1.5 * mid;
	c *= mix(vec3(1.0), mix(vec3(1.05, 0.99, 0.92), vec3(0.94, 1.0, 1.07), r2), mid);
	vec4 grain = texture(detail_tex, p * 0.6 + r * 3.0);
	c *= 0.8 + 0.4 * grain.a;
	height = smoothstep(joint * 0.6, joint + 0.022, edge) * bulge + (r2 - 0.5) * bulge * 0.35 + (grain.a - 0.5) * 0.004;
	return mix(c, c * joint_dark, gap);
}

vec3 paved(vec3 c, vec2 p, vec2 size, float joint, float joint_dark, float tone, float bulge, out float height, out float gap) {
	vec2 id;
	float edge;
	stones(p, size, joint, id, edge);
	return shade_stones(c, p, id, edge, joint, joint_dark, tone, size.x, bulge, height, gap);
}

// Stones laid in rings around a plaza's centre (p = offset from the centre, metres);
// every sixth ring is darker.
vec3 rings(vec3 c, vec2 p, out float height, out float gap) {
	float w = 0.42;
	float r = length(p);
	float row = floor(r / w);
	float rc = (row + 0.5) * w;
	float n = max(3.0, floor(TAU * rc / 0.5));
	float a = (atan(p.y, p.x) / TAU + 0.5) * n + mod(row, 2.0) * 0.5;
	float fa = fract(a);
	float fr = r - row * w;
	float edge = min(min(fa, 1.0 - fa) * TAU * rc / n, min(fr, w - fr));
	if (mod(row, 6.0) == 5.0) {
		c *= vec3(0.74, 0.7, 0.68);
	}
	return shade_stones(c, p, vec2(floor(a), row), edge, 0.018, 0.55, 0.16, 0.5, 0.012, height, gap);
}

vec3 bark(vec3 c, vec3 l, out float height) {
	float f = texture(noise_tex, vec2((l.x + l.z) * 0.9, l.y * 0.16)).r;
	float g = texture(noise_tex, vec2((l.x - l.z) * 2.1, l.y * 0.35)).g;
	height = (f * 0.7 + g * 0.3) * 0.05;
	return c * (0.5 + 0.7 * f + 0.35 * g);
}

vec3 asphalt(vec3 c, vec2 w, out float height) {
	vec4 fine = texture(detail_tex, w * 0.5);
	float big = texture(noise_tex, w * 0.03).r;
	c *= 0.82 + 0.3 * big + 0.22 * (fine.g - 0.5) * detail(w, 0.2) + 0.2 * (fine.a - 0.5);
	// Cracks filled with tar, patches of newer asphalt.
	float crack = smoothstep(0.62, 0.9, texture(water_tex, w * 0.045).b) * smoothstep(0.5, 0.7, texture(noise_tex, w * 0.017 + 0.4).r);
	c *= 1.0 - 0.38 * crack * detail(w, 0.6);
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

vec3 gravel(vec3 c, vec2 w, out float height) {
	vec4 a = texture(detail_tex, w * 0.62);
	vec4 b = texture(detail_tex, w.yx * 0.27 + 0.4);
	float big = texture(noise_tex, w * 0.09).r;
	height = (a.g - 0.5) * 0.03;
	return c * (0.5 + 0.72 * a.g + 0.3 * b.g) * (0.86 + 0.26 * big);
}

vec3 earth(vec3 c, vec2 w, float across, out float height) {
	vec4 a = texture(detail_tex, w * 0.5);
	vec4 b = texture(detail_tex, w.yx * 0.23 + 0.7);
	c *= (0.45 + 0.7 * a.b + 0.4 * b.b) * (1.0 + 0.1 * (1.0 - smoothstep(0.15, 0.6, abs(across))));   // trodden middle
	float stone = smoothstep(0.62, 0.8, a.g) * smoothstep(0.5, 0.65, texture(noise_tex, w * 0.4).r);
	height = (a.b - 0.5) * 0.025 + stone * 0.02;
	return mix(c, vec3(0.3, 0.29, 0.27) * (0.5 + a.g), stone * 0.75);
}

vec3 planks(vec3 c, vec3 l, out float height) {
	float along = l.z * 0.7 + l.y * 0.7;
	float grain = texture(noise_tex, vec2(l.x * 2.3, along * 0.09)).r * 0.55 + texture(noise_tex, vec2(l.x * 5.1, along * 0.21)).g * 0.45;
	float near = detail(l.xz, 0.25);
	c *= mix(1.0, 0.62 + 0.76 * grain, near);
	c *= 0.86 + 0.3 * texture(noise_tex, vec2(l.x * 0.9, along * 0.02)).r;
	float s;
	float knot = pebbles(vec2(l.x * 3.0, l.z * 0.8), 2.0, 0.08, s);
	height = grain * 0.008 * near;
	return mix(c, c * 0.5, knot * near);
}

vec3 masonry(vec3 c, vec3 l, vec3 n, out float height, out float gap) {
	vec3 a = abs(n);
	vec2 p = a.y > 0.7 ? l.xz : (a.x > a.z ? vec2(l.z, l.y) : vec2(l.x, l.y));
	return paved(c, p, vec2(0.7, 0.32), 0.022, 0.5, 0.34, 0.02, height, gap);
}

void fragment() {
	vec3 c = COLOR.rgb;
	vec2 w = v_world.xz;
	float height = 0.0;
	float gap = 0.0;
	float across = 1.0;      // metres from the middle of a way, where feet go
	float half_width = 1.0;
	float moss = 1.0;        // how readily moss settles
	bool way = false;
	if (pattern == 0) {
		c = paved(c, UV, vec2(0.42, 0.28), 0.014, 0.5, 0.18, 0.012, height, gap);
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
		c = paved(c, vec2(UV.x, 0.5), vec2(0.9, 1000.0), 0.012, 0.5, 0.12, 0.01, height, gap);   // joints along the curb
	} else if (pattern == 4) {
		c = planks(c, v_local, height);
		moss = 0.3;
	} else if (pattern == 5) {
		c = paved(c, vec2(v_local.z, v_local.x), vec2(0.26, 0.2), 0.022, 0.45, 0.3, 0.03, height, gap);
	} else if (pattern == 6) {
		c = masonry(c, v_local, v_local_n, height, gap);
	} else if (pattern == 7) {
		c = rings(c, UV, height, gap);
		way = true;
	} else if (pattern == 8) {
		c = bark(c, v_local, height);
	} else {
		c = asphalt(c, w, height);
		moss = 0.0;
		way = true;
	}
	float up = v_n.y;
	vec4 rough = texture(noise_tex, w * 0.23);
	vec4 land = land_at(w);
	// Moss and grass in the joints and where nobody walks; none in winter.
	float green = moss * smoothstep(0.5, 0.75, texture(noise_tex, (up > 0.5 ? w : v_world.xy + v_world.zz) * 0.11 + 0.6).r + 0.18 * gap);
	c = mix(c, vec3(0.09, 0.15, 0.035) * (0.7 + 0.6 * rough.g), green * (0.12 + 0.6 * gap) * detail(w, 0.5));

	// Leaves and petals lying on the ways under the trees.
	if (up > 0.6 && pattern != 8) {
		c = fallen_on(c, w, land, rough, 0.75, 0.0);
	}

	// Snow: swept from the middle of the ways and trodden grey there.
	float snow = snow_amount * 1.3 - (rough.r - 0.5) * 0.7 - (1.0 - gap) * 0.12;
	float trodden = 0.0;
	if (way && snow_amount > 0.01) {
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
	float lying = smoothstep(0.25, 0.6, snow - trodden * 0.75) * smoothstep(0.45, 0.7, up + (rough.g - 0.5) * 0.3) * step(0.02, snow_amount);
	c = mix(c, mix(c * 0.8 + 0.1, SNOW * 0.8, 0.45), trodden * smoothstep(0.1, 0.5, snow_amount) * (1.0 - lying) * 0.55);
	c = mix(c, SNOW * (0.92 + 0.12 * rough.g), lying);

	// Rain: darker stone, puddles that mirror the sky and catch the drops.
	c = apply_wet(c);
	float pool = up > 0.95 ? puddle(w, wetness) * (pattern == 2 ? 0.75 : 1.0) * (1.0 - lying) : 0.0;
	vec3 n = NORMAL;
	float near = 1.0 - smoothstep(12.0, 26.0, length(VERTEX));
	if (near > 0.0 && grade.w > 0.5) {
		n = relief(NORMAL, VERTEX, height * near * (1.0 - pool) * (1.0 - lying * 0.8));
	}
	vec3 glow = vec3(0.0);
	if (wetness > 0.05) {
		vec2 ripple = (texture(water_tex, w * 0.9 + vec2(TIME * 0.31, TIME * 0.23)).rg - 0.5) * 0.12 * pool;
		vec3 nn = normalize(v_n + vec3(ripple.x, 0.0, ripple.y));
		vec3 eye = normalize(CAMERA_POSITION_WORLD - v_world);
		float fresnel = 0.04 + 0.96 * pow(1.0 - max(dot(nn, eye), 0.0), 5.0);
		glow = sky_env(reflect(-eye, nn)) * fresnel * max(pool, 0.35 * wetness * max(up, 0.0));
		c *= 1.0 - 0.45 * pool;
	}
	NORMAL = n;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float shade = (1.0 - 0.3 * smoothstep(0.1, 1.0, land.g)) * (1.0 - 0.3 * land.b * step(0.5, up)) * (1.0 - 0.35 * gap);
	LIGHT_UP(c, wn, v_world, shade, glow, vec4(0.08, mix(24.0, 160.0, max(pool, wetness * 0.6)), mix(0.04, 1.6, max(pool, wetness * 0.35)), 0.0))
}
