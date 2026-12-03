// SOMBRA — main menu v2: one layer of the shadow tutorial's "Detalles" drawings (a ceiling or a
// ground strip, art/menu/), recoloured. Only the drawing's shape (alpha) is kept; its colour is a
// vertical gradient (far layers pale and misty, near layers almost black), the lantern warms the
// edges that are close to it, and a band of fog can swallow one side of the layer.
shader_type canvas_item;

uniform vec4 color_top : source_color = vec4(0.1, 0.12, 0.17, 1.0);
uniform vec4 color_bottom : source_color = vec4(0.05, 0.06, 0.09, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 1.0;
// Fog over the layer: 0 = none; `fog_from_top` picks which side dissolves into the mist.
uniform vec4 fog_color : source_color = vec4(0.3, 0.34, 0.45, 1.0);
uniform float fog_amount : hint_range(0.0, 1.0) = 0.0;
uniform bool fog_from_top = false;
// The lantern's warm light on this layer (screen position 0..1, reach in screen heights).
uniform vec4 glow_color : source_color = vec4(1.0, 0.6, 0.28, 1.0);
uniform vec2 glow_screen_pos = vec2(0.5, 0.92);
uniform float glow_reach = 0.25;
uniform float glow_strength : hint_range(0.0, 2.0) = 0.0;
uniform float aspect = 1.7778;

void fragment() {
	float a = texture(TEXTURE, UV).a;
	vec3 col = mix(color_top.rgb, color_bottom.rgb, UV.y);
	float f = fog_from_top ? (1.0 - UV.y) : UV.y;
	col = mix(col, fog_color.rgb, clamp(f * fog_amount, 0.0, 1.0));
	vec2 d = (SCREEN_UV - glow_screen_pos) * vec2(aspect, 1.0);
	float g = exp(-dot(d, d) / max(0.0001, glow_reach * glow_reach)) * glow_strength;
	col += glow_color.rgb * g;
	COLOR = vec4(col, a * opacity);
}
