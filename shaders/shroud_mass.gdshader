// SOMBRA — the Extractor's body of darkness. A dense, smoke-like mass: its surface boils (vertex
// displacement by moving noise), its edges thin out toward the silhouette (fresnel) and holes open
// and close in it, so it never reads as a solid object. Used by scenes/library/Enemy/soul_shroud.tscn.
shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, blend_mix, shadows_disabled;

uniform vec4 color : source_color = vec4(0.01, 0.01, 0.014, 1.0);
// Faint cold glow deep inside the mass (the souls it holds).
uniform vec4 inner_glow : source_color = vec4(0.18, 0.26, 0.32, 1.0);
uniform float inner_glow_strength = 0.35;
uniform float boil = 0.85;          // how far the surface heaves (local units)
uniform float noise_scale = 1.05;
uniform float flow_speed = 0.35;
uniform float edge_softness = 0.8;  // higher = thinner, wispier silhouette
uniform float tatter = 0.3;         // how much of the mass is eaten by holes

varying vec3 local_pos;

float hash(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float noise(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1,0,0)), f.x), mix(hash(i + vec3(0,1,0)), hash(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(hash(i + vec3(0,0,1)), hash(i + vec3(1,0,1)), f.x), mix(hash(i + vec3(0,1,1)), hash(i + vec3(1,1,1)), f.x), f.y), f.z);
}
float fbm(vec3 p) { return noise(p) * 0.55 + noise(p * 2.1 + 3.7) * 0.3 + noise(p * 4.3 + 9.1) * 0.15; }

void vertex() {
	local_pos = VERTEX;
	vec3 q = VERTEX * noise_scale + vec3(0.0, TIME * flow_speed, TIME * flow_speed * 0.4);
	VERTEX += NORMAL * (fbm(q) - 0.45) * boil;
}

void fragment() {
	float facing = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float edge = pow(facing, edge_softness);
	float holes = smoothstep(tatter - 0.12, tatter + 0.12, fbm(local_pos * noise_scale * 1.7 + vec3(0.0, -TIME * flow_speed * 1.4, 0.0)));
	float a = color.a * edge * holes;
	float glow = smoothstep(0.55, 0.95, fbm(local_pos * 2.3 + TIME * 0.2)) * inner_glow_strength * facing;
	ALBEDO = color.rgb + inner_glow.rgb * glow;
	ALPHA = clamp(a, 0.0, 1.0);
}
