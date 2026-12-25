// Plants of the GrassField: every tuft of the repeating square finds its place next to the camera.
// Include after land.gdshaderinc.
global uniform vec4 now;         // x the time of the year, y wind, w snow (all in one: every global value a corner asks for costs)
global uniform vec4 walker;      // xyz where the player walks, w their height

uniform float square = 30.0;     // side of the repeating square of tufts

// The ground point of a tuft standing at `home` in the square, and how close to the rim of the
// drawn circle it is (1 inside, 0 at the rim). The circle lies ahead of the camera.
vec3 place(vec2 home, vec3 cam, vec3 look, out float inside) {
	vec2 ahead = look.xz / max(length(look.xz), 0.05);
	vec2 centre = cam.xz + ahead * square * 0.3 * min(length(look.xz) * 1.3, 1.0);
	vec2 p = home + floor((centre - home) / square + 0.5) * square;
	inside = 1.0 - smoothstep(square * 0.36, square * 0.49, length(p - centre));
	return vec3(p.x, 0.0, p.y);
}

// How high plants may stand at p without hiding a small animal the player controls: 1 everywhere
// else, less round it and between it and the camera; right before the lens nothing stands.
float clearing(vec2 p, vec3 cam) {
	vec2 way = walker.xz - cam.xz;
	float len2 = max(dot(way, way), 0.01);
	float along = clamp(dot(p - cam.xz, way) / len2, 0.0, 1.0);
	float off = length(p - cam.xz - way * along);
	float small = 1.0 - smoothstep(0.5, 1.5, walker.w);
	float open = mix(1.0, mix(0.3, 1.0, smoothstep(0.35, 1.6, off)), small * step(len2, 400.0));
	float close = smoothstep(0.5, 1.8, length(p - cam.xz)) * 0.8 + 0.2;
	return open * mix(close, 1.0, smoothstep(1.2, 2.4, cam.y - land_height(p)));
}

// How far the wind and passing feet push a plant at p sideways, per metre of height.
vec3 bend(vec3 p, float phase) {
	float gust = textureLod(noise_tex, p.xz * 0.022 - vec2(TIME * 0.07, TIME * 0.03) * (0.6 + now.y), 0.0).r;
	vec2 b = vec2(0.85, 0.5) * (gust * gust * 1.7 - 0.1) * (0.35 + now.y * 0.9);
	b += vec2(sin(TIME * 3.1 + phase * 6.3), cos(TIME * 2.7 + phase * 9.1)) * 0.05 * (0.5 + now.y);
	vec2 away = p.xz - walker.xz;
	float d = length(away);
	b += away / max(d, 0.05) * (1.0 - smoothstep(0.12, 0.3 + 0.28 * min(walker.w, 1.8), d)) * 1.5 * step(abs(p.y - walker.y), 1.0);
	return vec3(b.x, -0.35 * dot(b, b), b.y);
}
