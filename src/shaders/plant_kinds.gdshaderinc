// What the plant shaders share: the kinds, their bark and flowers, and which twig a card shows at
// this time of the year.
global uniform sampler2D plants_tex : filter_linear_mipmap, repeat_disable;

// Rows of SeasonPalette.KINDS.
const float CHESTNUT = 2.0;
const float BIRCH = 3.0;
const float CHERRY = 4.0;
const float WILLOW = 5.0;
const float FIR = 6.0;
const float PINE = 7.0;
const float FLOWER_BUSH = 9.0;
const float APPLE = 14.0;

vec3 bark_colour(float row) {
	if (row == BIRCH) {
		return vec3(0.74, 0.72, 0.67);
	} else if (row == PINE) {
		return vec3(0.33, 0.15, 0.075);
	} else if (row == CHERRY || row == APPLE) {
		return vec3(0.17, 0.085, 0.062);
	} else if (row == 1.0) {
		return vec3(0.2, 0.17, 0.145);
	} else if (row == FIR || row == CHESTNUT) {
		return vec3(0.12, 0.078, 0.052);
	}
	return vec3(0.17, 0.105, 0.064);
}

// The flowers of a bush: each bush one of five colours.
vec3 bush_flower(float h) {
	if (h < 0.25) {
		return vec3(0.95, 0.68, 0.08);
	} else if (h < 0.5) {
		return vec3(0.78, 0.12, 0.38);
	} else if (h < 0.68) {
		return vec3(0.92, 0.9, 0.86);
	} else if (h < 0.86) {
		return vec3(0.42, 0.2, 0.72);
	}
	return vec3(0.86, 0.16, 0.1);
}

// The twig a card shows: leaves, blossoms, a bare twig or nothing (`gone`); sets its cell in the
// atlas (`uv`) and returns the colour of what the atlas masks in blue. `leaves`, `blossom`: the
// season's shares (alpha of the palette), `pick`: the card's random number.
vec3 dress(float row, float turn, float pick, bool wood, float leaves, float blossom, inout vec2 uv, out float bare, inout bool gone) {
	bare = 0.0;
	if (wood) {
		return bark_colour(row);
	}
	vec2 cell = floor(uv * 4.0);
	vec2 q = uv * 4.0 - cell;
	if (pick > leaves) {
		bool woody = row < 5.5 || row == 8.0 || row == FLOWER_BUSH || row == APPLE;
		if (woody && pick < leaves + (1.0 - leaves) * 0.72) {
			uv = (vec2(3.0, 1.0) + q) * 0.25;   // a bare twig
			bare = 1.0;
			return row == BIRCH ? vec3(0.15, 0.09, 0.055) : bark_colour(row);
		}
		gone = true;
	} else if (fract(pick * 7.31) < blossom) {
		if (row == CHERRY || row == APPLE) {
			uv = ((cell.y > 2.5 ? vec2(1.0, 3.0) : vec2(1.0, 1.0)) + q) * 0.25;
			return row == CHERRY ? mix(vec3(0.95, 0.42, 0.6), vec3(1.0, 0.74, 0.82), turn) : vec3(1.0, 0.86, 0.88);
		}
		uv = (vec2(2.0, 3.0) + q) * 0.25;
		return row == CHESTNUT ? vec3(0.95, 0.88, 0.78) : bush_flower(turn);
	}
	return vec3(0.15, 0.09, 0.055);   // the twigs between leaves are brown on every tree
}
