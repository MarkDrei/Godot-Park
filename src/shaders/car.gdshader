// Cars of the Oststadt (CarModels): paint, lamps, glass, chrome and rubber on one surface (one
// draw call per car), chosen by the vertex alpha (CarModels.PAINT 1, LAMP 0.83, GLASS 0.66,
// CHROME 0.33, MATTE 0). Paint is a glossy clear coat, lamps glow at night like glow.gdshader,
// glass is a dark tinted mirror, chrome mirrors the sky in its own tint (sky_env: the web
// renderer has no reflection probes).
shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/light.gdshaderinc"

varying vec3 v_n;
varying vec3 v_world;

void vertex() {
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	AIR(v_world)
}

void fragment() {
	vec3 c = COLOR.rgb;
	float a = COLOR.a;
	vec3 r = normalize((INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	float gloss = 20.0;
	float shine = 0.02;
	vec2 p = v_world.xz;
	vec3 glint = vec3(0.0);
	if (a > 0.9) {
		gloss = 140.0;
		shine = 0.9;
		glint = sky_env(r) * mix(0.05, 0.55, fres);
		c = apply_snow(c, v_n.y, 0.8, p);
	} else if (a > 0.75) {
		glint = c * (0.15 + night_amount * 2.5);
		c *= 0.6;
	} else if (a > 0.5) {
		gloss = 260.0;
		shine = 1.6;
		glint = sky_env(r) * mix(0.2, 0.85, fres);
		c = apply_snow(c, v_n.y, 0.6, p);
	} else if (a > 0.17) {
		gloss = 110.0;
		shine = 1.2;
		glint = sky_env(r) * c * mix(0.6, 1.0, fres) + c * 0.05;
		c *= 0.35;
	}
	c = apply_wet(c);
	glint *= 1.0 - smoothstep(0.45, 0.85, v_n.y) * snow_amount;
	LIGHT_UP(c, v_n, v_world, 1.0, glint, vec4(0.12, gloss, shine, 0.0))
}
