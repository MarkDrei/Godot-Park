// The sky by day and night: blue deepening towards the zenith, the horizon in the colour of the
// haze (so land and sky meet), a glow round the sun, heaped clouds lit from its side with high
// thin veils above them, moon, stars and the Milky Way.
shader_type sky;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/air.gdshaderinc"

uniform vec3 zenith = vec3(0.05, 0.2, 0.62);
uniform vec3 cloud_lit = vec3(1.0);
uniform vec3 cloud_dark = vec3(0.5, 0.56, 0.66);
uniform vec3 sun_disc = vec3(1.0, 0.95, 0.85);
uniform float cloud_amount = 0.35;
uniform float star_amount = 0.0;
uniform float moon_amount = 0.0;
uniform vec3 moon_dir = vec3(0.0, 1.0, 0.0);
uniform float time_offset = 0.0;
uniform float rainbow = 0.0;

float h21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// The noise texture enlarged smoothly (plain filtering would show its pixels as facets).
vec4 smooth_noise(vec2 uv) {
	vec2 q = uv * 256.0 + 0.5;
	vec2 i = floor(q);
	vec2 f = q - i;
	return texture(noise_tex, (i + f * f * f * (f * (f * 6.0 - 15.0) + 10.0) - 0.5) / 256.0);
}

// Heaped clouds on a flat layer: big shapes with billows eating into their edges.
float heap(vec2 p) {
	float big = smooth_noise(p * 0.1).r;
	vec4 mid = smooth_noise(p * 0.27 + 0.37);
	vec4 fine = smooth_noise(p * 0.81 + big * 0.08 + 0.11);
	float dust = texture(noise_tex, p * 2.6 + 0.7).g;
	return big * 0.56 + mid.g * 0.24 + mid.r * 0.08 + fine.g * 0.14 + dust * 0.05;
}

void sky() {
	vec3 d = EYEDIR;
	float h = max(d.y, 0.0);
	float towards = max(dot(d, sun_dir.xyz), 0.0);
	vec3 air = haze.rgb + haze_sun.rgb * pow(towards, 6.0);
	// Deep blue above, paler and warmer near the horizon.
	float k = pow(1.0 - h, 3.2);
	vec3 col = mix(zenith, air, clamp(k + 0.12 * (1.0 - h), 0.0, 1.0));
	col += haze_sun.rgb * pow(towards, 40.0) * 0.5;
	col += sun_disc * (smoothstep(0.99925, 0.9997, towards) * 14.0 + pow(towards, 900.0) * 1.2);
	// Night: stars that twinkle, a faint band of the Milky Way, the moon with its seas.
	if (star_amount > 0.01) {
		vec2 sp = d.xz / (h + 0.35) * 150.0;
		vec2 cell = floor(sp);
		float r = h21(cell);
		vec2 off = vec2(h21(cell + 7.7), h21(cell + 3.1)) * 0.6 - 0.3;
		float dist = length(fract(sp) - 0.5 - off);
		float twinkle = 0.7 + 0.3 * sin(TIME * (1.5 + r * 3.0) + r * 90.0);
		float star = smoothstep(0.93, 1.0, r) * smoothstep(0.16, 0.02, dist) * twinkle;
		float band = pow(max(1.0 - abs(dot(d, normalize(vec3(0.75, 0.35, -0.55)))) * 2.4, 0.0), 2.0);
		float dust = texture(noise_tex, d.xz / (h + 0.6) * 0.7).g;
		col += (vec3(1.6, 1.7, 2.0) * star * (0.6 + r) + vec3(0.05, 0.055, 0.085) * band * dust * dust * 2.0) * star_amount * smoothstep(0.0, 0.2, h);
	}
	if (moon_amount > 0.01) {
		float m = dot(d, moon_dir);
		vec3 side = normalize(cross(moon_dir, vec3(0.0, 1.0, 0.01)));
		vec2 q = vec2(dot(d, side), dot(d, cross(side, moon_dir))) / 0.042;
		float disc = smoothstep(1.0, 0.94, length(q)) * step(0.0, m);
		float seas = smoothstep(0.35, 0.7, texture(noise_tex, q * 0.13 + 0.2).r);
		col = mix(col, vec3(1.25, 1.22, 1.1) * mix(0.62, 1.0, seas) * (1.0 - 0.3 * dot(q, q)), disc * moon_amount);
		col += vec3(0.16, 0.19, 0.28) * pow(max(m, 0.0), 180.0) * moon_amount * (1.0 - disc);
	}
	if (d.y > 0.0) {
		float wind = TIME * 0.0045 + time_offset;
		// High veils, drawn out by the wind.
		vec2 v = d.xz / (h + 0.18);
		float veil = smooth_noise(vec2(v.x * 0.05 + v.y * 0.03 + wind * 0.3, v.y * 0.19 - v.x * 0.05)).r;
		veil = smoothstep(0.42, 0.9, veil) * smoothstep(0.05, 0.4, h) * (0.5 - 0.3 * abs(cloud_amount - 0.45));
		col = mix(col, cloud_lit, clamp(veil, 0.0, 1.0) * 0.55);
		// The heaps: where the sun's side is thinner they are bright, inside they are grey.
		vec2 p = d.xz / (h + 0.09) + vec2(wind * 2.0, wind * 0.6);
		float c = heap(p);
		float edge = mix(0.8, 0.32, cloud_amount);
		float cover = smoothstep(edge, edge + 0.13, c) * smoothstep(0.0, 0.09, h);
		if (cover > 0.001) {
			vec2 to_sun = normalize(sun_dir.xz + vec2(0.0001)) * 0.16 * (1.0 - 0.6 * sun_dir.y);
			float ahead = heap(p + to_sun);
			float thick = smoothstep(edge, edge + 0.34, c);
			float light = clamp(0.62 + (c - ahead) * 5.0 - thick * 0.42, 0.0, 1.0);
			vec3 cloud = mix(cloud_dark, cloud_lit, light);
			cloud += haze_sun.rgb * pow(towards, 10.0) * (1.0 - thick) * 1.1;
			col = mix(col, mix(cloud, air, pow(1.0 - h, 9.0) * 0.8), cover * 0.96);
		}
		if (rainbow > 0.01) {
			// A bow opposite the sun, 42 degrees wide, a faint second one with its colours turned round.
			float off = degrees(acos(clamp(dot(d, -sun_dir.xyz), -1.0, 1.0)));
			vec3 bow = vec3(smoothstep(1.3, 0.0, abs(off - 42.2)), smoothstep(1.2, 0.0, abs(off - 41.2)), smoothstep(1.3, 0.0, abs(off - 40.1)));
			vec3 second = vec3(smoothstep(1.8, 0.0, abs(off - 50.4)), smoothstep(1.7, 0.0, abs(off - 51.8)), smoothstep(1.8, 0.0, abs(off - 53.2)));
			col += (bow * 0.5 + second * 0.12 + vec3(0.03) * smoothstep(41.0, 36.0, off)) * rainbow * smoothstep(0.0, 0.12, d.y);
		}
	} else {
		col = mix(air, air * 0.8, smoothstep(0.0, -0.2, d.y));
	}
	// (As fog: the only linear way out. COLOR is read as sRGB, turned linear and back again.)
	if (AT_CUBEMAP_PASS) {
		COLOR = to_srgb(tone(col));
	} else {
		COLOR = vec3(0.0);
		FOG = vec4(tone(col), 1.0);
	}
}
