// SOMBRA — the escape portal's heart: a slow vortex of warm light (spiral arms, rings drifting
// outward, sparks), brightest at its centre, fading at its rim. Unlit and additive: it is the light
// of the place. Used by scenes/library/World/escape_portal.tscn on a quad facing the camera axis.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec4 core_color : source_color = vec4(1.0, 0.95, 0.82, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.62, 0.28, 1.0);
uniform vec4 deep_color : source_color = vec4(0.45, 0.75, 1.0, 1.0);
uniform float intensity = 1.25;
uniform float swirl = 2.6;
uniform float speed = 0.25;
uniform float opening : hint_range(0.0, 1.0) = 1.0;

float hash(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r = length(c);
	float a = atan(c.y, c.x);
	float t = TIME * speed;
	// Spiral arms: the angle twists with the radius and turns over time.
	float arms = 0.5 + 0.5 * sin(a * 5.0 + r * swirl * 6.0 - t * 6.0);
	arms *= 0.6 + 0.4 * noise(vec2(a * 3.0 + t, r * 6.0 - t * 3.0));
	// Rings travelling outward.
	float rings = smoothstep(0.65, 1.0, 0.5 + 0.5 * sin(r * 26.0 - t * 14.0)) * 0.5;
	// Sparks.
	vec2 sp = vec2(a * 8.0, r * 30.0 - t * 20.0);
	float sparks = smoothstep(0.93, 1.0, noise(floor(sp) + 0.5)) * smoothstep(1.0, 0.2, r);
	float core = smoothstep(0.55, 0.0, r);
	float rim = smoothstep(1.0, 0.82, r) * smoothstep(0.6, 0.86, r);
	float mask = smoothstep(1.0, 0.9, r / max(opening, 0.001));
	vec3 col = mix(deep_color.rgb, rim_color.rgb, smoothstep(0.2, 0.9, r)) * (arms * 0.8 + rings) + core_color.rgb * (core * 1.6 + sparks) + rim_color.rgb * rim * 1.4;
	ALBEDO = col * intensity * mask;
	ALPHA = 1.0;
}
