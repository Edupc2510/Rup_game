// SOMBRA — every shadow in the game (the controllable figure, crate and lever silhouettes,
// shadow-tutorial platforms). One color for all of them, and they only exist where light falls:
// each fragment is revealed by the lit areas passed in `zones`, with a soft edge, so a shadow
// never shows as a black stain on a dark wall and fades in as light reaches it.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec4 shadow_color : source_color = vec4(0.035, 0.04, 0.065, 0.9);
// 0: a single plane facing +Z (shadow tutorial): u = world x.
// 1: the three receiver walls of a SombraRoom (LEFT/BACK/RIGHT, room centered on x = 0).
uniform int wall_mode = 1;
uniform float back_z = 0.0;
// Lit areas as (u_min, u_max, y_min, y_max).
uniform vec4 zones[16];
uniform int zone_count = 0;
// How much light each area receives right now (0..1): follows the real light as it fades in/out.
uniform float zone_strength[16];
uniform float feather = 0.22;
// Fades the whole shadow in/out (recall, death).
uniform float fade : hint_range(0.0, 1.0) = 1.0;
// Quads only: irregular, torn-paper edges (0 = clean rectangle).
instance uniform vec2 size_m = vec2(1.0);
instance uniform float edge_noise = 0.0;
// Per silhouette: grows from 0 to 1 as the object enters the light path (and back), never pops.
instance uniform float presence = 1.0;
// Spikes drawn on the wall (a shadow-world hazard): the quad becomes a row of this many teeth.
instance uniform float teeth = 0.0;
// 2D protagonist (SombraCharacterVisual in SPRITES mode): the figure's outline comes from the
// alpha of the current animation frame, updated by the visual on every frame change.
uniform bool use_sprite_texture = false;
uniform sampler2D sprite_texture : source_color, filter_linear_mipmap;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float wall_u(vec3 p) {
	if (wall_mode == 0) return p.x;
	// The wall a fragment lies on is the nearest receiver plane (iteration 8). The old fixed 0.5 m
	// band classified a strip of the BACK wall next to each corner as LEFT/RIGHT, so light (and
	// shadows) of a side wall leaked around the corner onto the back wall.
	float d_left = p.x + 10.0;
	float d_right = 10.0 - p.x;
	float d_back = p.z - back_z;
	if (d_left < d_back && d_left <= d_right) return back_z + 20.0 - p.z;
	if (d_right < d_back) return 40.0 + p.z - back_z;
	return 30.0 + p.x;
}

float light_at(vec3 p) {
	float u = wall_u(p);
	float best = 0.0;
	for (int i = 0; i < zone_count; i++) {
		vec4 z = zones[i];
		// The bottom of a lit area is where the wall meets the floor (or a ledge): a hard edge, so
		// feet and crate silhouettes touch the ground. Sides and top keep the soft light falloff
		// (final iteration: no pale band between the figure's feet and the floor).
		float inside = min(min(u - z.x, z.y - u), z.w - p.y);
		float floor_edge = step(z.z - 0.04, p.y);
		best = max(best, smoothstep(-0.02, feather, inside) * floor_edge * zone_strength[i]);
	}
	return best;
}

void fragment() {
	if (use_sprite_texture && texture(sprite_texture, UV).a < 0.5) discard;
	if (teeth > 0.0) {
		float tri = 1.0 - abs(fract(UV.x * teeth) * 2.0 - 1.0);
		if (1.0 - UV.y > 0.15 + 0.85 * tri) discard;
	}
	float alpha = shadow_color.a * light_at(world_pos) * fade * presence;
	if (edge_noise > 0.0) {
		vec2 to_edge = min(UV, vec2(1.0) - UV) * size_m;
		float d = min(to_edge.x, to_edge.y);
		float wobble = noise(UV * size_m * 3.0) * edge_noise;
		alpha *= smoothstep(wobble, wobble + 0.03, d);
	}
	ALBEDO = shadow_color.rgb;
	ALPHA = alpha;
}
