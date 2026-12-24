// Relief without textures: a normal bent by the slope of a height given per pixel (metres).

// `n` and `pos` in view space.
vec3 relief(vec3 n, vec3 pos, float height) {
	vec3 px = dFdx(pos);
	vec3 py = dFdy(pos);
	vec3 r1 = cross(py, n);
	vec3 r2 = cross(n, px);
	float det = dot(px, r1);
	vec3 slope = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
	return normalize(abs(det) * n - slope);
}

// How much of a puddle stands at p (world metres) while it is wet: 0 dry .. 1 water.
float puddle(vec2 p, float wet) {
	float n = texture(noise_tex, p * 0.047 + 0.23).r * 0.75 + texture(noise_tex, p * 0.21).r * 0.25;
	return smoothstep(0.6, 0.68, n + wet * 0.2 - 0.1) * smoothstep(0.25, 0.8, wet);
}
