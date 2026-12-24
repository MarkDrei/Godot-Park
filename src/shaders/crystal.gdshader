// Morwen's crystal ball (BurgCrystal): glass with a mist inside that turns slowly and lights up in a colour.
shader_type spatial;
render_mode unshaded, fog_disabled;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/air.gdshaderinc"

uniform vec4 colour = vec4(0.45, 0.35, 0.75, 1.0);   // sRGB (this renderer never converts uniforms)
uniform float glow = 0.0;       // 0 only mist … 1 bright

varying vec3 v_n;
varying vec3 v_world;
varying vec3 v_local;

void vertex() {
	v_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_local = NORMAL;
}

void fragment() {
	vec3 n = normalize(v_n);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - v_world);
	float front = max(dot(n, eye), 0.0);
	// The mist lies behind the glass: looked up a little further in than the surface.
	vec3 q = v_local - eye * 0.55 * front;
	float t = TIME * 0.05;
	float mist = texture(noise_tex, q.xy * 0.42 + vec2(t, -t * 0.7)).g * 0.6 + texture(noise_tex, q.yz * 0.9 - vec2(t * 1.6, t)).r * 0.4;
	float swirl = smoothstep(0.3, 0.75, mist);
	float core = pow(front, 1.6);
	vec3 c = to_linear(colour.rgb);
	// The colour stays a colour: brighter towards the middle, never white.
	vec3 inside = c * mix(mix(0.12, 0.4, swirl), mix(0.75, 1.5, swirl) * (0.6 + 0.8 * core), glow);
	inside += c * 0.35 * glow * pow(1.0 - front, 2.0);
	vec3 mirror = sky_env(reflect(-eye, n)) * (0.03 + 0.5 * pow(1.0 - front, 4.0)) * (1.0 - 0.6 * glow);
	float glint = pow(max(dot(reflect(-eye, n), normalize(vec3(-0.35, 0.8, 0.45))), 0.0), 60.0) * 0.9;
	ALBEDO = to_srgb(tone(inside + mirror * 0.7 + vec3(glint)));
}
