// The air of the world: the light of the sky and the ground, the haze at the horizon and the
// tone curve, for everything that is drawn (lit surfaces through light.gdshaderinc, the sky,
// foam and beams on their own). Include after common.gdshaderinc. All colours are linear.
// EnvironmentController sets the global values.
global uniform vec4 sky_light;       // rgb light from above
global uniform vec4 bounce_light;    // rgb light from below
global uniform vec4 haze;            // rgb colour of the air at the horizon, a density
global uniform vec4 haze_sun;        // rgb added looking towards the sun, a ground mist (density at height 0)
global uniform vec4 sun_dir;         // xyz to the sun, w 1: drawn in a pass of its own (it casts shadows)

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
vec3 tone(vec3 c) {
	c *= grade.x;
	c = max(mix(vec3(dot(c, vec3(0.2126, 0.7152, 0.0722))), c, grade.y), vec3(0.0));
	vec3 x = max(c - 0.45, vec3(0.0));
	return min(c, vec3(0.45)) + x / (1.0 + x * 1.8) + max(c - 2.5, vec3(0.0)) * 0.2;
}

vec3 finish(vec3 c, vec4 air) {
	return tone(mix(c, air.rgb, air.a));
}

// Haze between the camera and a point `v` away from it, at height `y`.
vec4 haze_at(vec3 v, float y) {
	float d = length(v);
	float x = d * haze.a;
	float mist = haze_sun.a * exp(-max(y, 0.0) * 0.35) * min(d, 160.0);
	float towards = max(dot(v / max(d, 0.001), sun_dir.xyz), 0.0);
	return vec4(haze.rgb + haze_sun.rgb * pow(towards, 6.0), 1.0 - exp(-x * x * 0.5 - x * 0.35 - mist));
}

vec3 sky_dome(float up) {
	return mix(bounce_light.rgb, sky_light.rgb, up * 0.5 + 0.5);
}

// Shadows of the clouds drifting over the land.
float cloud_shadow(vec2 p) {
	float n = texture(noise_tex, p * 0.0032 + vec2(TIME * 0.0042, TIME * 0.0014)).r;
	return 1.0 - grade.z * smoothstep(0.42, 0.66, n);
}

// Sky and land as seen in a mirror direction (world space), for shiny finishes: car paint,
// lacquer, glass, wet ground (the web renderer has no reflection probes to spare).
vec3 sky_env(vec3 r) {
	vec3 air = haze.rgb + haze_sun.rgb * pow(max(dot(r, sun_dir.xyz), 0.0), 6.0);
	vec3 sky = mix(air, sky_light.rgb * vec3(0.75, 0.95, 1.25), smoothstep(0.0, 0.6, r.y));
	vec3 land = mix(air * 0.5, bounce_light.rgb * vec3(0.55, 0.7, 0.4), smoothstep(0.0, -0.35, r.y));
	return r.y > 0.0 ? sky : land;
}
