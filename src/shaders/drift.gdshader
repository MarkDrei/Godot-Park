// Everything that falls or flies round the camera (Drift): rain and its splashes, snow, leaves,
// petals, pollen, fireflies, butterflies, birds. Each instance stands for one of them; its place
// comes from its seed (the instance's origin, 0..1) and the time alone, wrapped into a box round
// the camera, so nothing is computed on the CPU.
shader_type spatial;
render_mode ambient_light_disabled, fog_disabled, cull_disabled, world_vertex_coords, shadows_disabled;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/air.gdshaderinc"
#include "res://src/shaders/land.gdshaderinc"

global uniform float wind_strength;
global uniform sampler2D litter_tex : repeat_enable, filter_linear_mipmap;

const int RAIN = 0;
const int SPLASH = 1;
const int SNOW_FLAKES = 2;
const int LEAVES = 3;
const int PETALS = 4;
const int POLLEN = 5;
const int FIREFLIES = 6;
const int BUTTERFLIES = 7;
const int BIRDS = 8;

uniform int kind = 0;
uniform vec3 box = vec3(24.0, 12.0, 24.0);
uniform float amount = 1.0;

varying vec4 v_colour;
varying vec2 v_uv;
varying float v_seed;
varying vec3 v_world;

mat3 turned(vec3 axis, float a) {
	float s = sin(a);
	float c = cos(a);
	float k = 1.0 - c;
	return mat3(vec3(axis.x * axis.x * k + c, axis.x * axis.y * k + axis.z * s, axis.x * axis.z * k - axis.y * s),
			vec3(axis.x * axis.y * k - axis.z * s, axis.y * axis.y * k + c, axis.y * axis.z * k + axis.x * s),
			vec3(axis.x * axis.z * k + axis.y * s, axis.y * axis.z * k - axis.x * s, axis.z * axis.z * k + c));
}

void vertex() {
	vec3 seed = MODEL_MATRIX[3].xyz;
	vec2 q = VERTEX.xy - seed.xy;          // the quad's corner, -0.5..0.5
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 ahead = -CAMERA_DIRECTION_WORLD;
	vec3 right = normalize(cross(ahead, vec3(0.0, 1.0, 0.001)));
	vec3 up = cross(right, ahead);
	vec3 wind = vec3(0.8, 0.0, 0.5) * wind_strength;
	float t = TIME;
	float r = fract(seed.x * 7.13 + seed.z * 3.71);
	bool shown = r < amount;
	vec3 p;
	vec3 corner = vec3(0.0);
	v_uv = q + 0.5;
	v_seed = r;
	v_colour = vec4(1.0);
	vec3 centre = cam + ahead * box.x * 0.3;
	if (kind == RAIN) {
		vec3 v = vec3(wind.x * 3.0, -15.0 - 4.0 * r, wind.z * 3.0);
		p = centre + mod(seed * box + v * t - centre, box) - box * 0.5;
		vec3 along = normalize(v);
		vec3 side = normalize(cross(along, p - cam));
		float near = length(p - cam);
		corner = along * q.y * (0.5 + 0.35 * r) + side * q.x * (0.008 + 0.0011 * near);
		v_colour = vec4(haze.rgb * 0.75 + sky_light.rgb * 0.45, 0.42 * smoothstep(0.6, 2.0, near));
		shown = shown && p.y > land_height(p.xz);
	} else if (kind == SPLASH) {
		float clock = t * (1.6 + r) + seed.y * 9.0;
		float n = floor(clock);
		vec2 h = vec2(hash_cell(vec2(n, seed.x * 371.0)), hash_cell(vec2(n + 0.5, seed.z * 523.0)));
		p = vec3(h.x * box.x, 0.0, h.y * box.z);
		p.xz = centre.xz + mod(p.xz - centre.xz, box.xz) - box.xz * 0.5;
		p.y = max(land_height(p.xz), -0.35) + 0.075;
		float age = fract(clock);
		corner = vec3(q.x, 0.0, q.y) * (0.05 + 0.2 * age);
		v_colour = vec4(haze.rgb + 0.1, 0.55 * (1.0 - age));
	} else if (kind == SNOW_FLAKES) {
		vec3 v = vec3(wind.x * 1.4, -0.85 - 0.5 * r, wind.z * 1.4);
		p = seed * box + v * t + vec3(sin(t * 0.9 + r * 40.0), 0.0, cos(t * 0.7 + r * 60.0)) * 0.35;
		p = centre + mod(p - centre, box) - box * 0.5;
		corner = (right * q.x + up * q.y) * (0.035 + 0.05 * fract(r * 13.0));
		v_colour = vec4((sky_light.rgb + haze.rgb) * 0.75 + 0.05, 0.92);
		shown = shown && p.y > land_height(p.xz);
	} else if (kind == LEAVES || kind == PETALS) {
		float slow = kind == PETALS ? 0.75 : 1.0;
		vec3 v = vec3(wind.x * 1.5 + 0.12, (-0.75 - 0.5 * r) * slow, wind.z * 1.5);
		p = seed * box + v * t + vec3(sin(t * 1.3 + r * 40.0), 0.25 * sin(t * 2.6 + r * 40.0), cos(t * 1.1 + r * 60.0)) * 0.5;
		p = centre + mod(p - centre, box) - box * 0.5;
		vec4 land = land_at(p.xz - v.xz * 2.0);
		mat3 spin = turned(normalize(vec3(r - 0.5, 0.6, fract(r * 9.0) - 0.5)), t * (1.5 + 2.0 * r) + r * 30.0);
		corner = spin * vec3(q.x, sin(t * 2.0 + r * 20.0) * q.x * 0.3, q.y) * (kind == PETALS ? 0.075 : 0.17 + 0.07 * r);
		if (kind == PETALS) {
			shown = shown && land.g > 0.05 && land.a > 0.85;
			v_colour.rgb = mix(season_colour(year, ROW_PETALS, 0.0).rgb, season_colour(year, ROW_PETALS, 1.0).rgb, r);
		} else {
			shown = shown && land.g > 0.03 && land.a > 0.02;
			float row = land.a < 0.2 ? 3.0 : (land.a < 0.45 ? 2.0 : (land.a < 0.6 ? 0.0 : (land.a < 0.85 ? 1.0 : 4.0)));
			v_colour.rgb = mix(season_colour(year, row, 0.0).rgb, season_colour(year, row, 1.0).rgb, fract(r * 5.0));
		}
		v_colour.rgb *= sky_light.rgb * 1.6 + haze.rgb * 0.55 * (1.0 - night_amount);
		float ground = land_height(p.xz);
		shown = shown && p.y > ground + 0.02 && p.y < ground + 9.0;
	} else if (kind == POLLEN) {
		p = seed * box + vec3(sin(t * 0.31 + r * 40.0), 0.6 * sin(t * 0.23 + r * 70.0), cos(t * 0.27 + r * 20.0)) * 0.9 + wind * t * 0.25;
		p = centre + mod(p - centre, box) - box * 0.5;
		corner = (right * q.x + up * q.y) * (0.018 + 0.02 * fract(r * 17.0));
		vec3 v = normalize(p - cam);
		// Seen against the sun it lights up, elsewhere it is hardly there (never darker than what is behind).
		float lit = 0.12 + 0.88 * pow(max(dot(v, sun_dir.xyz), 0.0), 3.0);
		v_colour = vec4(vec3(1.0, 0.95, 0.8) * 1.7, 0.75 * lit * (0.6 + 0.4 * sin(t * 1.3 + r * 50.0)));
	} else if (kind == FIREFLIES) {
		p = seed * box;
		p.xz = centre.xz + mod(p.xz - centre.xz, box.xz) - box.xz * 0.5;
		p += vec3(sin(t * 0.7 + r * 40.0), 0.0, cos(t * 0.6 + r * 90.0)) * 1.1;
		p.y = land_height(p.xz) + 0.35 + 1.5 * seed.y + 0.3 * sin(t * 1.1 + r * 30.0);
		float blink = smoothstep(0.15, 0.9, sin(t * (1.2 + r) + r * 80.0));
		corner = (right * q.x + up * q.y) * 0.34;
		v_colour = vec4(vec3(1.0, 1.0, 0.35) * 2.4, blink);
		shown = shown && land_at(p.xz).r > 0.3;
	} else if (kind == BUTTERFLIES) {
		// Over the flowers, in little hops; the wings beat round the body (x = 0).
		p = seed * box;
		p.xz = centre.xz + mod(p.xz - centre.xz, box.xz) - box.xz * 0.5;
		vec2 way = vec2(sin(t * 0.43 + r * 40.0) + 0.5 * sin(t * 1.17 + r * 9.0), cos(t * 0.37 + r * 70.0) + 0.5 * cos(t * 0.93 + r * 5.0)) * 1.7;
		vec2 next = vec2(sin((t + 0.1) * 0.43 + r * 40.0) + 0.5 * sin((t + 0.1) * 1.17 + r * 9.0),
				cos((t + 0.1) * 0.37 + r * 70.0) + 0.5 * cos((t + 0.1) * 0.93 + r * 5.0)) * 1.7;
		p.xz += way;
		p.y = land_height(p.xz) + 0.55 + 0.35 * sin(t * 2.3 + r * 20.0) + 0.35 * seed.y;
		vec2 dir = normalize(next - way + vec2(0.0001));
		float beat = 0.25 + 1.15 * abs(sin(t * 9.0 + r * 60.0));
		vec3 side = vec3(-dir.y, 0.0, dir.x);
		corner = (side * cos(beat) * sign(q.x) + vec3(0.0, sin(beat), 0.0)) * abs(q.x) * 0.2 + vec3(dir.x, 0.0, dir.y) * q.y * 0.15;
		vec3 wing = r < 0.3 ? vec3(0.95, 0.75, 0.1) : (r < 0.55 ? vec3(0.95, 0.35, 0.08) : (r < 0.8 ? vec3(0.35, 0.55, 0.95) : vec3(0.95, 0.95, 0.9)));
		v_colour = vec4(wing * (sky_light.rgb * 1.5 + 0.45), 1.0);
		shown = shown && land_at(p.xz).r > 0.45 && texture(noise_tex, p.xz * 0.021 + 0.55).r > 0.5;
	} else {
		// Birds: a few flocks circling high up.
		float flock = floor(seed.y * 3.0);
		float turn = t * (0.055 + 0.012 * flock) + flock * 2.1 + r * 0.22;
		float radius = 55.0 + 22.0 * flock + 7.0 * seed.x;
		p = vec3(cam.x + sin(turn) * radius, 34.0 + 9.0 * flock + 5.0 * seed.z + sin(t * 0.6 + r * 30.0), cam.z - 30.0 + cos(turn) * radius * 0.7);
		vec3 dir = normalize(vec3(cos(turn), 0.0, -sin(turn) * 0.7));
		float beat = sin(t * (5.0 + r) + r * 50.0) * 0.55 * smoothstep(-0.3, 0.4, sin(t * 0.7 + r * 9.0));
		vec3 side = vec3(-dir.z, 0.0, dir.x);
		corner = (side * cos(beat) * sign(q.x) + vec3(0.0, sin(beat), 0.0)) * abs(q.x) * 1.7 + dir * (q.y * 0.42 - abs(q.x) * 0.35);
		v_colour = vec4(mix(vec3(0.05, 0.055, 0.07), haze.rgb, 0.3), 1.0);
	}
	VERTEX = shown ? p + corner : vec3(0.0, -500.0, 0.0);
	v_world = VERTEX;
}

void fragment() {
	vec4 c = v_colour;
	vec2 q = v_uv - 0.5;
	float d = length(q) * 2.0;
	if (kind == RAIN) {
		c.a *= (1.0 - abs(q.x) * 2.0) * smoothstep(0.0, 0.5, v_uv.y) * smoothstep(1.0, 0.8, v_uv.y);
	} else if (kind == SPLASH) {
		c.a *= smoothstep(0.55, 0.85, d) * smoothstep(1.0, 0.9, d);
	} else if (kind == SNOW_FLAKES || kind == POLLEN) {
		c.a *= smoothstep(1.0, 0.45, d);
	} else if (kind == FIREFLIES) {
		c.a *= pow(max(1.0 - d, 0.0), 2.0) + smoothstep(0.2, 0.08, d);
	} else if (kind == LEAVES || kind == PETALS) {
		// A pointed oval with a rib.
		float shape = abs(q.x) * 2.0 - (1.0 - pow(abs(q.y * 2.0), 1.7)) * (kind == PETALS ? 0.8 : 0.62);
		if (shape > 0.0) {
			discard;
		}
		c.rgb *= 0.8 + 0.3 * step(0.0, q.x);
	} else if (kind == BUTTERFLIES) {
		float wing = abs(q.x) * 2.0;
		float edge = 0.55 + 0.45 * abs(sin(wing * 2.2 + 0.6)) - 0.25 * step(q.y, -0.05);
		if (wing < 0.03 && abs(q.y) > 0.3 || abs(q.y) * 2.0 > edge * sqrt(max(1.0 - wing * wing * 0.8, 0.0))) {
			discard;
		}
		c.rgb = mix(c.rgb, vec3(0.04), step(edge * 0.72, abs(q.y) * 2.0) + smoothstep(0.06, 0.02, wing));
	} else if (kind == BIRDS) {
		if (abs(q.y) * 2.0 > 1.0 - abs(q.x) * 1.7 && abs(q.x) > 0.07) {
			discard;
		}
	}
	vec4 air = haze_at(v_world - CAMERA_POSITION_WORLD, v_world.y);
	ALBEDO = vec3(0.0);
	EMISSION = to_srgb(tone(mix(c.rgb, air.rgb, kind == BIRDS ? air.a * 0.6 : air.a)));
	ALPHA = clamp(c.a, 0.0, 1.0);
}

void light() {
}
