// The drive-in's screen (Cinema): the film's picture (CinemaFilm) as an old projector throws it: it trembles and
// flickers, has scratches, dust and grain, and the corners are darker.
shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D film : filter_linear, repeat_disable;
uniform float t = 0.0;
uniform float old = 1.0;           // 0: a still poster
uniform vec4 beams = vec4(0.0);    // headlights that flash up at the screen: four cars of the audience …
uniform float own = 0.0;           // … and the player's

// The two round patches of a car's headlights at the foot of the screen.
float patches(vec2 uv, float x) {
	vec2 q = (uv - vec2(x, 0.86)) * vec2(2.2, 1.0);
	return exp(-dot(q - vec2(0.13, 0.0), q - vec2(0.13, 0.0)) * 26.0) + exp(-dot(q + vec2(0.13, 0.0), q + vec2(0.13, 0.0)) * 26.0);
}

float hash(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void fragment() {
	float pic = mod(floor(t * 16.0), 977.0);
	vec2 uv = UV + old * vec2(hash(pic) - 0.5, hash(pic + 7.0) - 0.5) * vec2(0.001, 0.003);
	vec3 col = texture(film, uv).rgb;
	vec2 cell = floor(UV * vec2(440.0, 198.0));
	col += old * (hash(dot(cell, vec2(0.7391, 0.3177)) + pic * 0.37) - 0.5) * 0.06;
	for (int i = 0; i < 2; i++) {
		float run = floor(pic / 5.0) + float(i) * 31.0;
		float x = hash(run * 3.1) + 0.002 * sin(UV.y * 9.0 + pic);
		col += old * step(0.6, hash(run)) * 0.2 * smoothstep(0.0013, 0.0, abs(UV.x - x));
	}
	vec2 speck = vec2(hash(pic * 1.3), hash(pic * 2.7));
	col *= 1.0 - old * 0.7 * step(0.6, hash(pic + 3.0)) * smoothstep(0.007, 0.003, length((UV - speck) * vec2(2.2, 1.0)));
	col *= 1.0 - old * (0.03 + 0.06 * hash(pic + 11.0));
	vec2 e = UV - 0.5;
	col *= 1.0 - old * 0.6 * smoothstep(0.35, 1.0, dot(e, e) * 2.0);
	float light = own * patches(UV, 0.5) + beams.x * patches(UV, 0.13) + beams.y * patches(UV, 0.33) + beams.z * patches(UV, 0.68) + beams.w * patches(UV, 0.88);
	col += light * vec3(0.62, 0.56, 0.4);
	ALBEDO = col;
}
