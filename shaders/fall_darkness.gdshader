// SOMBRA — the end of the 2D tutorial: while the shadow falls, the darkness of the thing that
// chased it closes in on the screen, ragged like spilled ink, until only black is left.
// `progress` 0 = nothing, 1 = the whole screen.
shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform vec2 focus = vec2(0.5, 0.45);
uniform vec4 ink : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float aspect = 1.7778;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 d = (UV - focus) * vec2(aspect, 1.0);
	float r = length(d);
	float a = atan(d.y, d.x);
	// Ragged, slowly crawling edge.
	float edge = noise(vec2(a * 3.0, TIME * 0.6)) * 0.18 + noise(vec2(a * 9.0, TIME * 1.3)) * 0.07;
	float radius = mix(1.25, -0.25, progress) + edge * (1.0 - progress * 0.5);
	float k = smoothstep(radius - 0.05, radius + 0.03, r);
	COLOR = vec4(ink.rgb, k * ink.a);
}
