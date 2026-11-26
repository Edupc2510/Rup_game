// SOMBRA 2D — every shadow on the 2D wall of the shadow tutorial (the controllable figure, crate,
// girder and lever silhouettes, the ground mass). One flat ink color, and they only exist where
// light falls: each fragment is revealed by the lit areas passed in `zones` (canvas pixels), with
// a soft edge. The shape comes from the alpha of what is drawn (a rectangle, a polygon, a sprite
// frame), so any drawing can become a shadow.
shader_type canvas_item;
render_mode unshaded, blend_mix;

// Fully opaque, so overlapping silhouettes (ground masses, stacked crates) never show seams.
uniform vec4 shadow_color : source_color = vec4(0.13, 0.18, 0.2, 1.0);
// Watercolor pigment: the ink is a little uneven, darker in pools, lighter where it thins.
uniform float pigment_variation : hint_range(0.0, 1.0) = 0.35;
// Lit areas as (x_min, x_max, y_top, y_bottom) in canvas pixels (y grows downwards).
uniform vec4 zones[16];
uniform int zone_count = 0;
// How much light each area receives right now (0..1).
uniform float zone_strength[16];
// Soft edge of the light, in pixels.
uniform float feather = 14.0;
// Fades the whole shadow in/out (waking up, death).
uniform float fade : hint_range(0.0, 1.0) = 1.0;
// Keep the image's own soft alpha (pencil strokes, painted edges) instead of a crisp cut-out.
uniform bool soft_alpha = false;
// Painted part erased from this layer (x_min, x_max, y_top, y_bottom in canvas pixels; zero = none):
// a drawn piece that is also a moving object (the collapsing bridge), so it does not stay behind.
uniform vec4 hide_rect = vec4(0.0);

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

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
// Gradient noise: smooth like a wash of water, without the square plateaus of value noise.
vec2 grad(vec2 i) { float a = hash(i) * 6.2831853; return vec2(cos(a), sin(a)); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = dot(grad(i), f);
	float b = dot(grad(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float c = dot(grad(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float d = dot(grad(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	return clamp(0.5 + 0.7 * mix(mix(a, b, u.x), mix(c, d, u.x), u.y), 0.0, 1.0);
}

void fragment() {
	float shape = texture(TEXTURE, UV).a * COLOR.a;
	vec2 q = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * world_pos;
	float pool = noise(q * 0.006) * 0.6 + noise(world_pos * 0.021 + 5.0) * 0.3 + noise(q * 0.13) * 0.1;
	vec3 ink = shadow_color.rgb * (1.0 + (pool - 0.5) * pigment_variation);
	float cut = soft_alpha ? shape : smoothstep(0.35, 0.65, shape);
	if (world_pos.x > hide_rect.x && world_pos.x < hide_rect.y && world_pos.y > hide_rect.z && world_pos.y < hide_rect.w) cut = 0.0;
	COLOR = vec4(ink, shadow_color.a * cut * light_at(world_pos) * fade);
}
