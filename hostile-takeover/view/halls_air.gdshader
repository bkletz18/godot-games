shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Light falling in through a window of the ore depot's inside. UV.y: 0 at the glass, 1 on the floor
uniform vec3 tone : source_color = vec3(0.9, 0.2, 0.3);
uniform float lit = 1.0;
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float side = smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.88, UV.x);
	float bars = 0.75 + 0.25 * smoothstep(-0.3, 0.3, sin(UV.x * 25.0));
	vec2 q = floor(at.xy * vec2(7.0) + vec2(0.0, -TIME * 0.7));
	float dust = step(0.993, fract(sin(dot(q, vec2(12.9898, 78.233))) * 43758.5453));
	ALBEDO = tone * lit;
	ALPHA = side * bars * mix(0.16, 0.03, UV.y) + dust * side * 0.35 * (1.0 - UV.y);
}
