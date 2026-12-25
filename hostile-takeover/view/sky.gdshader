shader_type spatial;
// Haze that thickens away from the camera, one sheet over the whole screen
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform vec4 haze = vec4(0.0);
uniform float calm = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p); vec2 f = smoothstep(0.0, 1.0, fract(p)); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() { POSITION = vec4(VERTEX.xy, 1.0, 1.0); }
void fragment() {
	vec2 q = vec2(SCREEN_UV.x * 1.78, SCREEN_UV.y);
	float cloud = n(q * vec2(2.0, 5.0) + vec2(TIME * 0.05, 0.0)) * 0.6 + n(q * vec2(5.0, 11.0) - vec2(TIME * 0.08, 0.0)) * 0.4;
	ALBEDO = haze.rgb * haze.rgb;
	ALPHA = clamp(haze.a * (smoothstep(0.62, 0.0, SCREEN_UV.y) * 0.9 + 0.12) * (0.45 + cloud) * (1.0 - calm * 0.5), 0.0, 0.9);
}
