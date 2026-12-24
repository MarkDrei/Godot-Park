// Over the picture of an arcade machine (ArcadeGame): the lines of its tube, darker corners, a reflection in the glass.
shader_type canvas_item;

uniform float lines = 180.0;      // rows of pixels on the screen
uniform float corner = 0.05;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float row = 0.5 + 0.5 * cos(UV.y * lines * 6.28318);
	float dark = 0.1 * row;                                                  // scan lines
	float edge = smoothstep(0.8, 1.45, length(p * vec2(0.95, 1.0)));
	dark = 1.0 - (1.0 - dark) * (1.0 - 0.5 * edge);
	float roll = smoothstep(0.0, 0.06, fract(UV.y - TIME * 0.11)) * smoothstep(0.16, 0.08, fract(UV.y - TIME * 0.11));
	float glass = smoothstep(0.10, 0.0, abs(UV.x * 0.8 + UV.y * 0.45 - 0.24)) * 0.05 + roll * 0.025;
	// Rounded corners.
	vec2 q = abs(p) - (1.0 - corner);
	float outside = smoothstep(corner * 0.9, corner, length(max(q, vec2(0.0))));
	vec4 c = vec4(vec3(0.0), dark);
	c = mix(c, vec4(0.85, 0.95, 1.0, 1.0), glass);
	COLOR = mix(c, vec4(0.045, 0.045, 0.06, 1.0), outside);
}
