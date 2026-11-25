// SOMBRA 2D — light and darkness on the wall. Drawn once over the background (any painted art)
// with multiply blending: inside the lit areas the background keeps its color (slightly warmed),
// outside it sinks into `dark_color`. Same zones as shadow_silhouette_2d.gdshader.
shader_type canvas_item;
render_mode unshaded, blend_mul;

uniform vec4 dark_color : source_color = vec4(0.3, 0.28, 0.29, 1.0);
uniform vec4 light_tint : source_color = vec4(1.0, 0.985, 0.95, 1.0);
uniform vec4 zones[16];
uniform int zone_count = 0;
uniform float zone_strength[16];
// The light's edge is softer than the shadows', like a lamp's penumbra (pixels).
uniform float feather = 34.0;
// Light grows slightly dimmer towards the edges of each area (0 = flat).
uniform float falloff : hint_range(0.0, 1.0) = 0.12;
// Paper grain over the whole wall (0 = none).
uniform float grain : hint_range(0.0, 0.2) = 0.025;

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float best = 0.0;
	for (int i = 0; i < zone_count; i++) {
		vec4 z = zones[i];
		float inside = min(min(world_pos.x - z.x, z.y - world_pos.x), min(world_pos.y - z.z, z.w - world_pos.y));
		float edge = smoothstep(-feather * 0.5, feather, inside);
		// Gentle centre-bright falloff across the area's width.
		float u = clamp((world_pos.x - z.x) / max(z.y - z.x, 1.0), 0.0, 1.0);
		float centre = 1.0 - falloff * pow(abs(u - 0.5) * 2.0, 2.0);
		best = max(best, edge * centre * zone_strength[i]);
	}
	vec3 c = mix(dark_color.rgb, light_tint.rgb, best);
	float g = (noise(world_pos * 0.35) - 0.5) * grain + (noise(world_pos * 0.04) - 0.5) * grain * 1.5;
	COLOR = vec4(clamp(c + g, 0.0, 1.0), 1.0);
}
