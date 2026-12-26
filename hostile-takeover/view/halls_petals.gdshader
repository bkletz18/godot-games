shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Petals coming down in a room of the ore depot. Each starts where its instance stands and turns as it falls
uniform vec3 tone : source_color = vec3(0.9, 0.2, 0.3);
uniform float lit = 1.0;
varying float shade;

void vertex() {
	float seed = INSTANCE_CUSTOM.x;
	float t = TIME * (0.45 + 0.35 * seed) + seed * 40.0;
	float y = 6.0 - mod(t, 6.0);
	float a = t * (1.6 + seed) + seed * 6.0;
	vec3 v = VERTEX * 0.17;
	v.xy = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * v.xy;
	v.yz = mat2(vec2(cos(a * 0.7), sin(a * 0.7)), vec2(-sin(a * 0.7), cos(a * 0.7))) * v.yz;
	VERTEX = v + vec3(sin(t * 1.3 + seed * 9.0) * 0.8, y, cos(t * 0.9) * 0.5);
	shade = 0.35 + 0.4 * abs(cos(a));
}

void fragment() {
	vec2 u = UV * 2.0 - 1.0;
	if (length(u * vec2(1.0, 1.5)) + 0.25 * u.x > 1.0) discard;
	ALBEDO = tone * shade * lit;
}
