// Windows with rooms behind them, without any geometry: the view ray is followed into a box
// behind the pane (walls, floor, ceiling with a lamp, a picture or shelves), curtains hang in
// front, the glass mirrors the sky. At dusk the lights go on, one window after the other.
// Panes come from MeshKit.pane: UV metres from the pane's middle, colour r, g its size / 10,
// b kind (0 home, 0.5 shop, 1 a hall's or an office's), a a random number.
// With `facade` the surface is a whole wall (UV metres along it and up, vertex colour the wall's):
// rows of windows for the houses on the horizon.
shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/light.gdshaderinc"

uniform bool facade = false;

varying vec3 v_world;
varying vec3 v_n;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	AIR(v_world)
}

vec3 paint(float h) {
	if (h < 0.2) {
		return vec3(0.75, 0.6, 0.42);
	} else if (h < 0.4) {
		return vec3(0.5, 0.62, 0.6);
	} else if (h < 0.6) {
		return vec3(0.78, 0.7, 0.58);
	} else if (h < 0.8) {
		return vec3(0.66, 0.42, 0.36);
	}
	return vec3(0.55, 0.58, 0.7);
}

// The room behind the pane at `q` (metres from the pane's middle), looking along `d` (right, up,
// into the room): what is seen, lit by the lamp and by the daylight from the window.
vec3 room(vec2 q, vec3 d, vec2 pane, float kind, float seed, float lamp, float daylight) {
	vec3 size = kind > 0.25 && kind < 0.75 ? vec3(pane.x + 1.0, 2.9, 3.5) : vec3(max(pane.x + 1.4, 2.6), 2.6, 3.4);
	float sill = kind > 0.25 && kind < 0.75 ? -pane.y * 0.5 - 0.35 : -pane.y * 0.5 - 0.75;   // the floor below the pane
	vec3 lo = vec3(-size.x * 0.5 + (seed - 0.5) * 0.8, sill, 0.0);
	vec3 hi = lo + size;
	vec3 inv = 1.0 / (d + vec3(1e-5));
	vec3 t3 = max((lo - vec3(q, 0.0)) * inv, (hi - vec3(q, 0.0)) * inv);
	float t = min(t3.x, min(t3.y, t3.z));
	vec3 hit = vec3(q, 0.0) + d * t;
	vec3 r = (hit - lo) / size;
	vec3 wall = paint(fract(seed * 7.7));
	vec3 c;
	if (t == t3.y) {
		c = d.y > 0.0 ? vec3(0.8) : vec3(0.32, 0.2, 0.11) * (0.8 + 0.3 * step(0.5, fract(hit.x * 3.0)));
	} else if (t == t3.z) {
		c = wall;
		if (kind > 0.25 && kind < 0.75) {   // a shop: shelves full of things
			vec2 cell = vec2(floor(r.x * 9.0), floor(r.y * 5.0));
			vec2 f = fract(r.xy * vec2(9.0, 5.0));
			float h = hash_cell(cell + seed * 31.0);
			vec3 goods = mix(vec3(0.62, 0.5, 0.36), 0.5 + 0.5 * cos(6.28 * (h + vec3(0.0, 0.33, 0.67))), 0.45);
			c = mix(vec3(0.4, 0.27, 0.16), goods * 0.8, step(0.12, f.y) * step(f.y, 0.45 + 0.4 * h) * step(0.1, f.x) * step(f.x, 0.9));
		} else {
			vec2 p = abs(r.xy - vec2(0.3 + 0.4 * fract(seed * 3.3), 0.62));   // a picture, a wardrobe
			c = mix(c, paint(fract(seed * 17.0)) * 0.6, step(p.x, 0.13) * step(p.y, 0.1));
			c = mix(c, vec3(0.2, 0.12, 0.07), step(abs(r.x - fract(seed * 5.1)), 0.14) * step(r.y, 0.55) * step(0.4, fract(seed * 11.0)));
		}
	} else {
		c = wall * 0.82;
	}
	vec3 bulb = vec3(lo.x + size.x * 0.5, hi.y - 0.35, 1.7);
	float near = 1.0 / (0.5 + dot(hit - bulb, hit - bulb) * 0.55);
	vec3 seen = c * (vec3(1.0, 0.72, 0.42) * lamp * (0.45 + 1.5 * near) + daylight * exp(-hit.z * 0.55) * sky_light.rgb * 1.5);
	// The lamp itself.
	float to_bulb = length(cross(bulb - vec3(q, 0.0), d));
	return seen + vec3(1.0, 0.8, 0.5) * lamp * smoothstep(0.17, 0.1, to_bulb) * 2.0;
}

void fragment() {
	vec3 n = normalize(v_n);
	vec3 v = normalize(v_world - CAMERA_POSITION_WORLD);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), n));
	vec3 d = vec3(dot(v, right), v.y, max(-dot(v, n), 0.02));
	vec2 q = UV;
	vec2 pane = COLOR.rg * 10.0;
	float kind = COLOR.b;
	float seed = COLOR.a;
	float glass = 1.0;
	vec3 c = vec3(0.0);
	float ao = 1.0;
	if (facade) {
		vec2 grid = vec2(2.6, 3.2);
		vec2 cell = floor(UV / grid);
		q = UV - (cell + vec2(0.5, 0.52)) * grid;
		pane = vec2(1.2, 1.6);
		seed = hash_cell(cell + floor(v_world.xz * 0.02) * 7.0);
		kind = 1.0;
		vec2 in_pane = step(abs(q), pane * 0.5);
		glass = in_pane.x * in_pane.y * step(4.2, UV.y);
		float mullion = max(step(abs(q.x), 0.03), step(abs(q.y - 0.2), 0.03));
		vec2 in_frame = step(abs(q), pane * 0.5 + 0.09);
		float frame = in_frame.x * in_frame.y * step(4.2, UV.y) * (1.0 - glass);
		vec3 wall = COLOR.rgb * (0.78 + 0.44 * texture(detail_tex, UV * 0.23).a);
		wall *= 1.0 - 0.18 * smoothstep(0.12, 0.0, abs(q.y - pane.y * 0.5 - 0.55) - 0.05);   // a ledge per floor
		wall *= mix(0.72, 1.0, smoothstep(0.0, 6.0, UV.y));
		c = mix(wall, vec3(0.78, 0.76, 0.7), frame);
		c = mix(c, vec3(0.7, 0.68, 0.63), glass * mullion);
		glass *= 1.0 - mullion;
	} else {
		// Frame and bars.
		vec2 rim = pane * 0.5 - abs(q);
		float bar = kind < 0.25 ? max(step(abs(q.x), 0.025), step(abs(q.y - pane.y * 0.17), 0.025)) : 0.0;
		float frame = max(step(min(rim.x, rim.y), kind < 0.25 ? 0.035 : 0.05), bar);
		glass = 1.0 - frame;
		c = vec3(0.84, 0.82, 0.77) * frame * (kind < 0.25 ? 1.0 : 0.35);
		ao = 0.85;
	}
	vec3 glow = vec3(0.0);
	if (glass > 0.5) {
		bool shop = kind > 0.25 && kind < 0.75;
		float lamp = shop ? 0.35 + 0.65 * night_amount : step(fract(seed * 9.1), night_amount * 0.7);
		float warm = 0.8 + 0.4 * fract(seed * 23.0);
		vec3 seen = room(q, d, pane, kind, seed, lamp * warm, 1.0);
		if (!shop) {
			// Curtains to the sides or drawn, a blind half way down.
			float open = fract(seed * 13.0);
			float edge = pane.x * 0.5 * (open < 0.15 ? 0.0 : 0.5 + 0.35 * open);
			float drape = smoothstep(edge - 0.02, edge + 0.02, abs(q.x) + 0.05 * (0.5 - q.y / pane.y));
			float blind = step(0.72, fract(seed * 29.0)) * step(pane.y * (0.5 - 0.55 * fract(seed * 3.7)), q.y);
			vec3 cloth = mix(vec3(0.82, 0.78, 0.7), paint(fract(seed * 41.0)), 0.45) * (0.72 + 0.28 * sin(q.x * 62.0 + sin(q.y * 3.0)));
			cloth = mix(cloth, vec3(0.7, 0.68, 0.62) * (0.75 + 0.25 * step(0.3, fract(q.y * 14.0))), blind);
			vec3 cloth_light = cloth * (sky_light.rgb * 0.75 + vec3(1.0, 0.7, 0.4) * lamp * warm * 0.85);
			seen = mix(seen, cloth_light, max(drape, blind));
		}
		float fresnel = 0.05 + 0.95 * pow(1.0 - max(dot(-v, n), 0.0), 4.0);
		// Old glass is never quite even.
		vec3 wavy = normalize(n + (texture(noise_tex, q * 0.4 + seed).rgb - 0.5) * 0.05);
		vec3 mirror = sky_env(reflect(v, wavy));
		glow = mix(seen * 0.92, mirror, clamp(fresnel * (1.0 - 0.6 * lamp * night_amount) + 0.03, 0.0, 1.0));
		glow *= mix(vec3(1.0), vec3(1.15, 0.9, 0.62), night_amount * lamp);
	}
	c = apply_wet(c);
	LIGHT_UP(c, n, v_world, ao, glow, vec4(0.1, 220.0, 1.4 * glass, 0.0))
}
