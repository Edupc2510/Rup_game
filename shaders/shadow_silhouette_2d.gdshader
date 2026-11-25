// SOMBRA 2D — every shadow on the 2D wall of the shadow tutorial (the controllable figure, crate,
// girder and lever silhouettes, the ground mass). One flat ink color, and they only exist where
// light falls: each fragment is revealed by the lit areas passed in `zones` (canvas pixels), with
// a soft edge. The shape comes from the alpha of what is drawn (a rectangle, a polygon, a sprite
// frame), so any drawing can become a shadow.
shader_type canvas_item;
render_mode unshaded, blend_mix;

// Fully opaque, so overlapping silhouettes (ground masses, stacked crates) never show seams.
uniform vec4 shadow_color : source_color = vec4(0.055, 0.05, 0.058, 1.0);
// Lit areas as (x_min, x_max, y_top, y_bottom) in canvas pixels (y grows downwards).
uniform vec4 zones[16];
uniform int zone_count = 0;
// How much light each area receives right now (0..1).
uniform float zone_strength[16];
// Soft edge of the light, in pixels.
uniform float feather = 14.0;
// Fades the whole shadow in/out (waking up, death).
uniform float fade : hint_range(0.0, 1.0) = 1.0;

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float light_at(vec2 p) {
	float best = 0.0;
	for (int i = 0; i < zone_count; i++) {
		vec4 z = zones[i];
		float inside = min(min(p.x - z.x, z.y - p.x), min(p.y - z.z, z.w - p.y));
		best = max(best, smoothstep(-1.5, feather, inside) * zone_strength[i]);
	}
	return best;
}

void fragment() {
	float shape = texture(TEXTURE, UV).a * COLOR.a;
	COLOR = vec4(shadow_color.rgb, shadow_color.a * smoothstep(0.35, 0.65, shape) * light_at(world_pos) * fade);
}
