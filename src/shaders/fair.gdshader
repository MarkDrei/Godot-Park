// Painted fair surfaces, no textures: vertex colour with a procedural finish chosen by `pattern`
// (index in Materials.FAIR_FINISHES): 0 painted boards, 1 canvas, 2 lacquer. Lacquer whose
// vertex alpha is below 0.5 is metal (gold or steel by its colour), so a model needs one
// surface for both (FairModels.METAL).
// Patterns use the model's local coordinates (metres), so they stay put on moving rides.
// The web renderer has no reflection probes: shiny finishes add a cheap sky reflection instead.
// Canvas whose vertex alpha is below 1 flutters in the wind (0 = free edge, 1 = fixed).
shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/light.gdshaderinc"

global uniform float wind_strength;

uniform int pattern = 0;

varying vec3 v_local;
varying vec3 v_local_n;
varying vec3 v_n;
varying vec3 v_world;

void vertex() {
	v_local = VERTEX;
	v_local_n = NORMAL;
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	if (pattern == 1 && COLOR.a < 0.99) {
		vec3 wp = MODEL_MATRIX[3].xyz;
		float w = 1.0 - COLOR.a;
		float s = sin(TIME * 2.4 + VERTEX.x * 1.9 + wp.x * 0.4) + 0.5 * sin(TIME * 5.3 + VERTEX.x * 4.1 + wp.z);
		VERTEX.z += w * s * (0.025 + wind_strength * 0.06);
		VERTEX.y += w * abs(s) * 0.01;
	}
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Vertical boards on walls, boards along x on floors and counters; grooves, tone per board,
// a faint grain under the paint, darker and worn near the ground.
vec3 boards(vec3 c, vec3 l, vec3 n) {
	vec3 a = abs(n);
	bool flat_face = a.y > 0.7;
	float across = flat_face ? l.z : (a.x > a.z ? l.z : l.x);
	float along = flat_face ? l.x : l.y;
	float w = 0.17;
	float id = floor(across / w);
	float f = across - id * w;
	float edge = min(f, w - f);
	float near = detail(vec2(across, along), 0.06);
	float aa = max(fwidth(edge), 1e-4);
	float groove = 1.0 - smoothstep(0.006 - aa, 0.006 + aa, edge);
	c *= 1.0 + (hash_cell(vec2(id, 3.0)) - 0.5) * 0.12 * detail(vec2(across, along), 0.25);
	float grain = value_noise(vec2(across * 46.0, along * 1.3 + id * 7.0)) * 0.6 + value_noise(vec2(across * 90.0, along * 3.0)) * 0.4;
	c *= 1.0 + (grain - 0.5) * 0.12 * near;
	c *= 1.0 - (1.0 - smoothstep(0.0, 0.018, edge)) * 0.1 * near;
	c = mix(c, c * 0.45, groove * near);
	if (!flat_face) {
		c *= mix(0.8, 1.0, smoothstep(0.0, 0.45, l.y));
	}
	return c;
}

// Woven cotton with a soft mottle.
vec3 canvas(vec3 c, vec3 l, vec3 n) {
	vec3 a = abs(n);
	vec2 p = a.y > 0.7 ? l.xz : (a.x > a.z ? l.zy : l.xy);
	float fine = detail(p, 0.012);
	float weave = sin(p.x * 520.0) * sin(p.y * 520.0);
	c *= 1.0 + weave * 0.05 * fine;
	c *= 1.0 + (value_noise(p * 3.0) - 0.5) * 0.08 * detail(p, 0.3);
	return c;
}

void fragment() {
	vec3 c = COLOR.rgb;
	vec3 n_world = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 r = normalize((INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float gloss = 20.0;
	float shine = 0.03;
	vec3 glint = vec3(0.0);
	if (pattern == 0) {
		c = boards(c, v_local, v_local_n);
	} else if (pattern == 1) {
		c = canvas(c, v_local, v_local_n);
		shine = 0.0;
	} else if (COLOR.a > 0.5) {
		gloss = 90.0;
		shine = 0.5;
		glint = sky_env(r) * mix(0.04, 0.5, fres);
	} else {
		gloss = 60.0;
		shine = 0.9;
		glint = sky_env(r) * c * mix(0.45, 0.9, fres) + c * 0.06;
		c *= 0.65;
	}
	c = apply_snow(c, v_n.y, 1.0, v_world.xz);
	c = apply_wet(c);
	glint *= 1.0 - smoothstep(0.45, 0.85, n_world.y) * snow_amount;
	LIGHT_UP(c, v_n, v_world, 1.0, glint, vec4(0.15, gloss, shine, pattern == 1 ? 0.25 : 0.0))
}
