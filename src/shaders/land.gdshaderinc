// The land under everything: heights, where grass grows, shade of the crowns, and the colours of
// the season. Shared by the ground and the grass, so blades and lawn have the same colour.
// Include after common.gdshaderinc.
global uniform sampler2D height_map : filter_linear, repeat_disable;   // LandMaps
global uniform sampler2D land_map : filter_linear, repeat_disable;     // LandMaps: grass, crowns, corners, leaf hue
global uniform sampler2D palette : filter_linear, repeat_enable;       // SeasonPalette

const vec2 GRID_ORIGIN = vec2(-390.0, -270.0);   // ParkMap.ORIGIN
const vec2 GRID_SIZE = vec2(1040.0, 540.0);      // ParkMap.W, H
const float PALETTE_ROWS = 64.0;                 // SeasonPalette.ROWS * 2
// Rows of SeasonPalette.KINDS used here.
const float ROW_GRASS = 13.0;
const float ROW_LITTER = 15.0;
const float ROW_PETALS = 16.0;

float land_height(vec2 p) {
	return textureLod(height_map, (p - GRID_ORIGIN + 0.5) / (GRID_SIZE + 1.0), 0.0).r;
}

vec4 land_at(vec2 p) {
	return textureLod(land_map, (p - GRID_ORIGIN) / GRID_SIZE, 0.0);
}

// The darker (0) or lighter (1) colour of a kind of plant at a time of the year; alpha: SeasonPalette.
vec4 season_colour(float when, float row, float light) {
	return textureLod(palette, vec2(when * 0.25, (row * 2.0 + light + 0.5) / PALETTE_ROWS), 0.0);
}

// The lawn's colour at p: patches of younger and older grass between the season's two colours,
// darker and mossy in the Nordwald.
vec3 grass_mix(vec2 p, vec3 dark, vec3 light) {
	float big = texture(noise_tex, p * 0.013).r;
	float small = texture(noise_tex, p * 0.071 + 0.4).r;
	vec3 c = mix(dark, light, clamp(big * 0.75 + small * 0.5 - 0.3, 0.0, 1.0) * 0.75);
	float wood = smoothstep(-88.0, -100.0, p.y) * step(-131.0, p.x) * step(p.x, 131.0);
	return mix(c, c * vec3(0.66, 0.8, 0.74), wood);
}

vec3 grass_colour(vec2 p) {
	return grass_mix(p, season_colour(year, ROW_GRASS, 0.0).rgb, season_colour(year, ROW_GRASS, 1.0).rgb);
}
