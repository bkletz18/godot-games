shader_type spatial;
// The light in the gate of the town: brightest at the foot, with threads of it going up.
render_mode unshaded, fog_disabled, shadows_disabled;
uniform vec3 color : source_color = vec3(1.0, 0.80, 0.46);

float hash(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

void fragment() {
	vec2 q = (floor(UV * vec2(120.0, 156.0)) + 0.5) / vec2(120.0, 156.0);
	float row = floor(q.x * 30.0);
	float t = fract(q.y * (0.5 + hash(row)) + TIME * (0.12 + 0.25 * hash(row + 9.0)) + hash(row + 3.0));
	float thread = smoothstep(0.6, 1.0, t) * step(0.35, hash(row + 5.0));
	float side = 1.0 - pow(abs(q.x - 0.5) * 2.0, 3.0);
	float foot = smoothstep(-0.1, 1.0, q.y);
	vec3 c = mix(color * vec3(0.9, 0.62, 0.42), color * 1.25, foot) * (0.30 + 0.50 * side);
	c += vec3(1.0, 0.95, 0.8) * (pow(foot, 3.0) * 0.35 * side + thread * 0.4);
	ALBEDO = c * (0.95 + 0.05 * sin(TIME * 2.2));
}
