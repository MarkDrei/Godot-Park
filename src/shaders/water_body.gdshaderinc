// The body of all water shaders (water, sea; each with a plain and a mirroring version). The
// depth comes from the land's height map: shallow water is clear, deep water keeps its colour;
// foam laps at the shore. The surface mirrors the sky and a line of trees; with MIRROR defined
// (high quality) it mirrors what stands around it (a march through the picture's depth).
// In winter it freezes over, rain draws rings. With SEA defined: swells from the south, whitecaps.
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/light.gdshaderinc"
#include "res://src/shaders/land.gdshaderinc"

global uniform sampler2D water_tex : repeat_enable, filter_linear_mipmap;   // RG waves, B foam lace, A height
global uniform float ice_amount;
#ifdef SEA
#define ICE 0.0              // the sea does not freeze: boats go out all the year
#else
#define ICE ice_amount
#endif
global uniform float wind_strength;

#ifdef MIRROR
uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
#endif

const vec3 POND_SHALLOW = vec3(0.075, 0.2, 0.15);
const vec3 POND_DEEP = vec3(0.012, 0.062, 0.066);
const vec3 SEA_SHALLOW = vec3(0.05, 0.33, 0.36);
const vec3 SEA_FAR = vec3(0.008, 0.075, 0.15);
const float SHORE_Z = 176.0;

varying vec3 v_world;

float swells(vec2 p, float t) {
	return sin(p.y * 0.42 + t * 1.25 + sin(p.x * 0.05) * 1.5) * 0.6 + sin(p.y * 0.23 - p.x * 0.11 + t * 0.8) * 0.4;
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#ifdef SEA
	VERTEX.y += swells(v_world.xz, TIME) * 0.13 * (0.7 + 0.5 * wind_strength) * smoothstep(SHORE_Z - 6.0, SHORE_Z + 25.0, v_world.z);
#else
	VERTEX.y += sin(v_world.x * 0.8 + TIME * 1.1) * sin(v_world.z * 0.7 - TIME * 0.9) * 0.008 * (1.0 - ICE);
#endif
	AIR(v_world)
}

// Rings of raindrops: slope of the surface (xz) at p.
vec2 rain_rings(vec2 p, float t) {
	vec2 sum = vec2(0.0);
	for (int k = 0; k < 2; k++) {
		vec2 q = p * (1.6 + float(k)) + float(k) * 7.3;
		vec2 cell = floor(q);
		float r = hash_cell(cell);
		float age = fract(t * 0.9 + r * 7.0);
		vec2 c = vec2(hash_cell(cell + floor(t * 0.9 + r * 7.0)), hash_cell(cell + 3.7 + floor(t * 0.9 + r * 7.0))) * 0.5 + 0.25;
		vec2 v = fract(q) - c;
		float d = length(v);
		float wave = sin((d - age * 0.45) * 42.0) * smoothstep(0.07, 0.0, abs(d - age * 0.45)) * (1.0 - age);
		sum += v / max(d, 0.01) * wave;
	}
	return sum;
}

#ifdef MIRROR
// What the ray `dir` from `from` (view space) hits in the picture: colour and certainty.
vec4 march(vec3 from, vec3 dir, mat4 proj, mat4 inv_proj, float jitter) {
	float len = 0.25 + 0.1 * jitter;
	float walked = len;
	vec3 last = from;
	for (int k = 0; k < 20; k++) {
		vec3 q = from + dir * walked;
		vec4 clip = proj * vec4(q, 1.0);
		vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
		if (clip.w < 0.05 || uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
			return vec4(0.0);
		}
		vec4 seen = inv_proj * vec4(vec3(uv, textureLod(depth_tex, uv, 0.0).r) * 2.0 - 1.0, 1.0);
		float ahead = seen.z / seen.w - q.z;    // > 0: something is in front of the ray here
		if (ahead > 0.0 && ahead < len * 1.5 + 0.35) {
			for (int j = 0; j < 4; j++) {       // closer to where it went in
				vec3 m = (last + q) * 0.5;
				vec4 mc = proj * vec4(m, 1.0);
				vec2 mu = mc.xy / mc.w * 0.5 + 0.5;
				vec4 ms = inv_proj * vec4(vec3(mu, textureLod(depth_tex, mu, 0.0).r) * 2.0 - 1.0, 1.0);
				if (ms.z / ms.w > m.z) {
					q = m;
					uv = mu;
				} else {
					last = m;
				}
			}
			float rim = smoothstep(0.0, 0.08, uv.x) * smoothstep(1.0, 0.92, uv.x) * smoothstep(1.0, 0.86, uv.y);
			return vec4(to_linear(textureLod(screen_tex, uv, 0.0).rgb), rim * smoothstep(90.0, 45.0, walked));
		}
		last = q;
		len *= 1.27;
		walked += len;
	}
	return vec4(0.0);
}
#endif

void fragment() {
	vec2 p = v_world.xz;
	vec3 eye = CAMERA_POSITION_WORLD - v_world;
	float dist = length(eye);
	eye /= max(dist, 0.001);
	float t = TIME;
	float ground = land_height(p);
	float depth = max(v_world.y - ground, 0.0);

	// Ripples: two layers drifting across each other, calmer far away and in still air.
	vec2 wave = (texture(water_tex, p * 0.083 + vec2(0.021, 0.009) * t).rg + texture(water_tex, p.yx * 0.21 - vec2(0.013, 0.029) * t).rg) - 1.0;
	float rough = (0.1 + 0.12 * wind_strength) * (1.0 - ICE) / (1.0 + dist * 0.03);
#ifdef SEA
	bool open_sea = abs(ground) < 0.0001 || abs(v_world.x) > 129.9;   // no ground here: beyond the bay, or it is not loaded
	float outside = max(v_world.z - SHORE_Z, 0.0) * 0.06 + 0.15;
	depth = open_sea ? outside : depth;
	// East of the mole lies the harbour's basin, deep from quay to quay; it goes over into the open sea.
	float basin = smoothstep(112.0, 126.0, v_world.x) * step(100.0, v_world.z);
	depth = mix(depth, max(outside, 2.4), basin);
	float e = 0.4;
	vec2 slope = vec2(swells(p + vec2(e, 0.0), t) - swells(p - vec2(e, 0.0), t), swells(p + vec2(0.0, e), t) - swells(p - vec2(0.0, e), t));
	wave = wave * 1.5 + slope * 1.4;
	rough *= 1.25;
#endif
	if (wetness > 0.3 && dist < 40.0) {
		wave += rain_rings(p, t) * wetness * 1.6 * (1.0 - ICE);
	}
	vec3 n = normalize(vec3(wave.x * rough, 1.0, wave.y * rough));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fresnel = 0.03 + 0.97 * pow(1.0 - max(dot(n, eye), 0.0), 5.0);

	// What it mirrors: the sky, trees on the horizon, or what is really there.
	vec3 r = reflect(-eye, n);
	r.y = abs(r.y);
	vec3 mirror = sky_env(r);
#ifndef SEA
	float line = 0.07 + 0.2 * texture(noise_tex, vec2(atan(r.x, r.z) * 0.55, 0.3)).r;
	vec3 woods = mix(season_colour(year, 0.0, 0.0).rgb * (sky_light.rgb + bounce_light.rgb) * 0.7, haze.rgb, 0.22);
	mirror = mix(woods, mirror, smoothstep(line - 0.05, line + 0.05, r.y));
#endif
#ifdef MIRROR
	vec3 rv = normalize((VIEW_MATRIX * vec4(r, 0.0)).xyz);
	vec4 hit = march(VERTEX, rv, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))));
	mirror = mix(mirror, hit.rgb, hit.a);
#endif

	// The water itself: clear at the shore, its own colour in the deep.
#ifdef SEA
	float far_out = smoothstep(SHORE_Z, SHORE_Z + 80.0, v_world.z);
	vec3 body = mix(SEA_SHALLOW, SEA_FAR, clamp(max(depth * 0.3, far_out), 0.0, 1.0));
	float murk = 1.0 - exp(-depth * 1.15);
	murk = open_sea ? 1.0 : max(max(murk, far_out), basin);   // nothing lies under the open sea
#else
	vec3 body = mix(POND_SHALLOW, POND_DEEP, smoothstep(0.0, 0.75, depth));
	float murk = 1.0 - exp(-depth * 3.2);
#endif
	float lace = texture(water_tex, p * 0.31 + wave * 0.03 + vec2(t * 0.012, -t * 0.02)).b;
	float foam = smoothstep(0.1, 0.0, depth + (lace - 0.35) * 0.07 + sin(t * 1.1 + (p.x + p.y) * 0.6) * 0.012) * step(0.002, depth);
	foam = foam * 0.55 + smoothstep(0.62, 0.95, lace) * smoothstep(0.35, 0.0, depth) * 0.35;
#ifdef SEA
	float crest = smoothstep(0.72, 1.0, swells(p, t)) * smoothstep(SHORE_Z + 5.0, SHORE_Z + 30.0, v_world.z);
	foam = max(foam * 0.6, crest * smoothstep(0.35, 0.8, lace) * (0.25 + 0.5 * wind_strength));
#endif
	foam *= 1.0 - ICE;
	float cover = 1.0 - (1.0 - murk) * (1.0 - fresnel);
	vec3 colour = body * murk * (1.0 - fresnel) / max(cover, 0.01);
	vec3 glow = mirror * fresnel / max(cover, 0.01);
	colour = mix(colour, vec3(0.86, 0.92, 0.92), foam);
	glow *= 1.0 - foam;
	cover = max(cover, foam);
	float shine = 5.0 * (1.0 - foam);
	float gloss = 420.0;

	if (ICE > 0.01) {
		// Ice: milky blue with white cracks and bubbles, snow blown over it.
		float cracks = smoothstep(0.45, 0.9, texture(water_tex, p * 0.09).b) * 0.6 + smoothstep(0.6, 0.95, texture(water_tex, p * 0.27 + 0.4).b) * 0.3;
		vec3 ice = mix(vec3(0.3, 0.5, 0.6), vec3(0.62, 0.78, 0.84), texture(noise_tex, p * 0.06).r) + cracks * 0.3;
		float drift = smoothstep(0.42, 0.62, texture(noise_tex, p * 0.037 + 0.7).r + 0.12 * snow_amount) * snow_amount;
		ice = mix(ice, SNOW, drift);
		float frozen = smoothstep(0.0, 0.5, ICE);
		colour = mix(colour, ice, frozen);
		glow = mix(glow, mirror * (0.06 + 0.5 * fresnel) * (1.0 - drift), frozen);
		cover = mix(cover, 0.97, frozen);
		shine = mix(shine, 0.5 * (1.0 - drift), frozen);
		gloss = mix(gloss, 90.0, frozen);
	}
	LIGHT_UP(colour, n, v_world, 1.0, glow, vec4(0.35, gloss, shine, 0.0))
	ALPHA = clamp(cover, 0.0, 1.0);
}
