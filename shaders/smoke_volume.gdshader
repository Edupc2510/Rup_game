// SOMBRA — soft, rising smoke for vent columns and pipe jets (cylinder meshes).
// Thick at the core, transparent at the silhouette edges and both ends, always moving.
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 smoke_color : source_color = vec4(0.42, 0.4, 0.37, 0.55);
uniform float speed = 1.1;
uniform float scale = 2.2;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * noise(p); p *= 2.1; a *= 0.5; }
	return v;
}

void fragment() {
	float n = fbm(vec2(UV.x * scale * 6.0, UV.y * scale * 2.0 - TIME * speed));
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float ends = smoothstep(0.0, 0.18, UV.y) * smoothstep(1.0, 0.7, UV.y);
	ALBEDO = smoke_color.rgb * (0.75 + 0.5 * n);
	ALPHA = clamp(smoke_color.a * smoothstep(0.25, 0.75, n) * pow(facing, 1.5) * ends * 1.6, 0.0, 1.0);
}
