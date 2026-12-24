// The look of rock from three sides (no UV): layers, cracks, stains and grain, with a height for
// relief. Include after common.gdshaderinc; needs water_tex.
vec4 from_three_sides(sampler2D tex, vec3 p, vec3 w) {
	return texture(tex, p.zy) * w.x + texture(tex, p.xz) * w.y + texture(tex, p.xy) * w.z;
}

vec3 rock_look(vec3 c, vec3 p, vec3 n, sampler2D cracks, out float height) {
	vec3 w = n * n;
	w *= w;
	w /= w.x + w.y + w.z;
	vec4 big = from_three_sides(noise_tex, p * 0.031, w);
	vec4 mid = from_three_sides(noise_tex, p * 0.13, w);
	float fine = from_three_sides(detail_tex, p * 0.42, w).a;
	float layer = texture(noise_tex, vec2(p.y * 0.16 + big.r * 0.5, 0.37)).r;
	float crack = smoothstep(0.45, 0.95, from_three_sides(cracks, p * 0.085, w).b);
	c *= 0.5 + 0.45 * big.r + 0.4 * mid.g + 0.35 * (fine - 0.5);
	c *= mix(vec3(0.9, 0.95, 1.04), vec3(1.12, 1.0, 0.84), smoothstep(0.35, 0.65, layer));
	c *= 1.0 - 0.5 * crack;
	height = mid.g * 0.22 + smoothstep(0.35, 0.65, layer) * 0.12 - crack * 0.14 + fine * 0.03;
	return c;
}
