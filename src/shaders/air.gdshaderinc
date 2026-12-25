// The air of the world: the light of the sky and the ground, the haze at the horizon and the
// tone curve, for everything that is drawn (lit surfaces through light.gdshaderinc, the sky,
// foam and beams on their own). Include after common.gdshaderinc. All colours are linear.
// EnvironmentController sets the global values.
global uniform vec4 sky_light;       // rgb light from above
global uniform vec4 bounce_light;    // rgb light from below
global uniform vec4 haze;            // rgb colour of the air at the horizon, a density
global uniform vec4 haze_sun;        // rgb added looking towards the sun, a ground mist (density at height 0)
global uniform vec4 sun_dir;         // xyz to the sun, w 1: it casts shadows

vec3 to_srgb(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(1.055 * pow(c, vec3(0.41667)) - 0.055, 12.92 * c, vec3(lessThan(c, vec3(0.0031308))));
}

vec3 to_linear(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, vec3(lessThan(c, vec3(0.04045))));
}

// Exposure, saturation and a soft shoulder: true colours up to the middle, highlights roll off.
// What shines (lamps, glints) stays above 1 for the glow of the high quality level.
mediump vec3 tone(mediump vec3 c) {
	mediump vec2 k = vec2(grade.x * grade.y, grade.x * (1.0 - grade.y));
	c = max(c * k.x + dot(c, vec3(0.2126, 0.7152, 0.0722)) * k.y, vec3(0.0));
	mediump vec3 x = max(c - 0.45, vec3(0.0));
	return min(c, vec3(0.45)) + x / (1.0 + x * 1.8) + max(c - 2.5, vec3(0.0)) * 0.2;
}

vec3 finish(vec3 c, vec4 air) {
	return tone(mix(c, air.rgb, air.a));
}

// How thick the haze is between the camera and a point `v` away from it at height `y`, and how far
// one looks towards the sun there.
vec2 air_between(vec3 v, float y) {
	float d = length(v);
	float x = d * haze.a;
	float mist = haze_sun.a * exp(-max(y, 0.0) * 0.35) * min(d, 160.0);
	float t = max(dot(v, sun_dir.xyz) / max(d, 0.001), 0.0);
	t *= t;
	return vec2(x * x * 0.5 + x * 0.35 + mist, t * t * t);
}

// Haze between the camera and a point `v` away from it, at height `y`.
vec4 haze_at(vec3 v, float y) {
	vec2 a = air_between(v, y);
	return vec4(haze.rgb + haze_sun.rgb * a.y, 1.0 - exp(-a.x));
}

mediump vec3 sky_dome(mediump float up) {
	return mix(bounce_light.rgb, sky_light.rgb, up * 0.5 + 0.5);
}

// Shadows of the clouds drifting over the land.
float cloud_shadow(vec2 p) {
	float n = textureLod(noise_tex, p * 0.0032 + vec2(TIME * 0.0042, TIME * 0.0014), 0.0).r;
	return 1.0 - grade.z * smoothstep(0.42, 0.66, n);
}

// Sky and land as seen in a mirror direction (world space), for shiny finishes: car paint,
// lacquer, glass, wet ground (the web renderer has no reflection probes to spare).
vec3 sky_env(vec3 r) {
	float t = max(dot(r, sun_dir.xyz), 0.0);
	t *= t;
	vec3 air = haze.rgb + haze_sun.rgb * (t * t * t);
	vec3 sky = mix(air, sky_light.rgb * vec3(0.75, 0.95, 1.25), smoothstep(0.0, 0.6, r.y));
	vec3 land = mix(air * 0.5, bounce_light.rgb * vec3(0.55, 0.7, 0.4), smoothstep(0.0, -0.35, r.y));
	return r.y > 0.0 ? sky : land;
}

global uniform sampler2D lamp_map : filter_linear, repeat_disable;   // LandMaps: brightness, height of the lamp

// The warm light of the lamps and fires near a point at night (all of them, drawn into a map).
vec3 lamp_light(vec3 p) {
	vec2 l = textureLod(lamp_map, (p.xz + vec2(390.0, 270.0)) / vec2(1040.0, 540.0), 0.0).rg;
	float over = p.y + 1.0 - l.g * 32.0;       // above the lamp it gets dark soon
	return vec3(1.55, 1.02, 0.54) * (l.r * smoothstep(0.1, 0.75, night_amount) * (1.0 - smoothstep(-0.6, 3.5, over)));
}
