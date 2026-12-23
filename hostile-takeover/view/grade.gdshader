shader_type canvas_item;
// Dark corners, the red flash when hurt, and the drained look when you are down.
uniform float hurt = 0.0;
uniform float low = 0.0;
uniform float boss = 0.0;
uniform float down = 0.0;
uniform float ult = 0.0;                  // everything but the duel goes dark
uniform vec2 duel = vec2(0.5);
uniform float ratio = 1.78;
uniform float white = 0.0;
uniform vec3 tone : source_color = vec3(1.0);
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float v = dot(q, q) * 0.5;
	float dark = smoothstep(0.3, 1.1, v) * 0.7;
	vec3 c = mix(vec3(0.0, 0.0, 0.015), vec3(0.06, 0.0, 0.08), boss);
	float redness = smoothstep(0.15, 1.0, v) * (hurt * 0.8 + low * (0.28 + 0.14 * sin(TIME * 5.0)));
	c = mix(c, vec3(0.75, 0.02, 0.05), clamp(redness / max(dark + redness, 0.001), 0.0, 1.0));
	float a = clamp(dark + redness + down * 0.2, 0.0, 0.95);
	c = mix(c, vec3(0.0), down);
	float away = length((UV - duel) * vec2(ratio, 1.0));
	float veil = ult * smoothstep(0.16, 0.62, away) * 0.35;
	float bars = ult * step(0.5 - 0.075 * ult, abs(UV.y - 0.5));
	c = mix(c, tone * 0.03, veil);
	a = 1.0 - (1.0 - a) * (1.0 - veil);
	c = mix(c, vec3(1.0, 0.97, 0.92), white);
	a = max(a, white * 0.75);
	COLOR = mix(vec4(c, a), vec4(0.0, 0.0, 0.0, 1.0), bars);
}
