// A ring that spreads and fades: a drum's beat, a stone on the water, a landing (GameFx.ripple), and the
// still ring that marks a place on the ground (GameFx.spot). With `star` the sun's flash on glass (GameFx.glint).
shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, shadows_disabled, cull_disabled;
#include "res://src/shaders/common.gdshaderinc"
#include "res://src/shaders/air.gdshaderinc"

uniform vec4 colour = vec4(1.0);   // sRGB (this renderer never converts uniforms)
uniform float life = 0.0;          // 0..1: from the middle to the edge; below 0: a still ring
uniform float width = 0.16;        // of the ring, as a part of the radius
uniform float fill = 0.0;          // a soft disc inside the ring
uniform float star = 0.0;          // 1: four points of light that flare up and go out

void fragment() {
	float d = length(UV - 0.5) * 2.0;
	float at = life < 0.0 ? 1.0 - width : mix(0.12, 1.0 - width, 1.0 - (1.0 - life) * (1.0 - life));
	float w = life < 0.0 ? width : width * (1.0 - 0.55 * life);
	float ring = smoothstep(w, w * 0.45, abs(d - at));
	float a = max(ring, fill * smoothstep(at, at * 0.2, d)) * (life < 0.0 ? 1.0 : 1.0 - life) * colour.a;
	if (star > 0.5) {
		float flash = sin(clamp(life, 0.0, 1.0) * PI);
		vec2 q = abs(UV - 0.5) * 2.0 / (0.35 + 0.65 * flash);
		float rays = max(exp(-q.x * 5.0 - q.y * 34.0), exp(-q.y * 5.0 - q.x * 34.0));
		a = (rays * 1.5 + 0.9 * exp(-dot(q, q) * 60.0)) * flash * colour.a;
	}
	ALBEDO = colour.rgb;
	ALPHA = clamp(a * smoothstep(1.0, star > 0.5 ? 0.7 : 0.97, d), 0.0, 1.0);
}
