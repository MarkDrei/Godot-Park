// Fallen leaves and petals on the ground and the ways. Include after land.gdshaderinc; put
// FALLEN_VERTEX into vertex() and call fallen_on() in fragment().
global uniform sampler2D litter_tex : repeat_enable, filter_linear_mipmap;
global uniform sampler2D water_tex : repeat_enable, filter_linear_mipmap;

varying vec4 v_leaf_dark;       // alpha: how many leaves lie about this time of the year
varying vec3 v_leaf_light;
varying vec4 v_petal;           // alpha: how many petals

#define FALLEN_VERTEX \
	v_leaf_dark = season_colour(year, ROW_LITTER, 0.0); \
	v_leaf_light = season_colour(year, ROW_LITTER, 1.0).rgb; \
	v_petal = vec4(season_colour(year, ROW_PETALS, 1.0).rgb, season_colour(year, ROW_PETALS, 0.0).a);

// `under`: how far they reach out from the crowns, `strewn`: how many lie everywhere.
vec3 fallen_on(vec3 c, vec2 p, vec4 land, vec4 rough, float under, float strewn) {
	if (v_leaf_dark.a < 0.01 && v_petal.a < 0.01) {
		return c;
	}
	float cover = clamp(land.g * under + (rough.r - 0.45) * 0.5, 0.0, 1.0);
	float amount = v_leaf_dark.a * max(step(0.02, land.a) * cover, strewn * rough.g * step(p.x, 131.0) * step(p.y, 95.0));
	if (amount > 0.01) {
		vec4 t = texture(litter_tex, p * 0.36);
		vec3 tint = mix(v_leaf_light, v_leaf_dark.rgb, clamp(t.g * 0.7 + land.a * 0.6 - 0.15, 0.0, 1.0));
		tint = mix(tint, tint * vec3(1.25, 0.5, 0.35), smoothstep(0.6, 0.9, land.a) * t.g);
		c = mix(c, tint * (0.4 + 0.75 * t.r), smoothstep(0.3, 0.6, t.a) * (1.0 - smoothstep(amount - 0.04, amount + 0.04, t.b)));
	}
	float petals = v_petal.a * smoothstep(0.8, 0.95, land.a) * cover;
	if (petals > 0.01) {
		vec4 t = texture(litter_tex, p * 1.7 + 0.3);
		c = mix(c, v_petal.rgb * (0.68 + 0.37 * t.r), smoothstep(0.25, 0.6, t.a) * (1.0 - smoothstep(petals - 0.05, petals + 0.05, t.b * 0.95)));
	}
	return c;
}
