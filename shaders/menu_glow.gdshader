// SOMBRA — main menu v2: the lantern standing on the rubble (additive warm glow, flickering).
shader_type canvas_item;
render_mode blend_add;
uniform vec4 glow_color : source_color = vec4(1.0, 0.62, 0.3, 1.0);
uniform vec2 position = vec2(0.73, 0.83);
uniform float halo = 0.1;
uniform float strength = 0.6;
uniform float aspect = 1.7778;
float hash(float x) { return fract(sin(x * 91.7) * 43758.5453); }
void fragment() {
	vec2 d = (UV - position) * vec2(aspect, 1.0);
	float r2 = dot(d, d);
	float t = TIME * 7.0;
	float flicker = 0.9 + 0.1 * mix(hash(floor(t)), hash(floor(t) + 1.0), fract(t));
	float g = exp(-r2 / (halo * halo)) * strength + exp(-r2 * 2600.0) * 1.6;
	COLOR = vec4(glow_color.rgb * g * flicker, 1.0);
}
