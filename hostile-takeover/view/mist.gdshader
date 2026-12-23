shader_type spatial;
// The wall of dark mist over closed regions: a few wide sheets, one above the other, that only show where the map is closed.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords, fog_disabled;
#include "height.gdshaderinc"
uniform sampler2D closed : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec2 map_cells = vec2(96.0, 72.0);
uniform vec3 dark : source_color = vec3(0.030, 0.034, 0.060);
uniform vec3 light : source_color = vec3(0.30, 0.36, 0.55);
varying vec3 wp;
varying float high;

void vertex() {
	high = MODEL_MATRIX[3].y;
	VERTEX.y += land_h(VERTEX.xz);
	wp = VERTEX;
}

void fragment() {
	float c = texture(closed, (wp.xz / 16.0 + 1.0) / vec2(textureSize(closed, 0))).r;
	if (c < 0.3) discard;
	vec2 p = (floor(wp.xz * 8.0) + 0.5) / 8.0;
	float n = texture(noise_tex, p * 0.011 + vec2(TIME * 0.0035, high * 0.13)).r * 0.6 + texture(noise_tex, p * 0.031 - vec2(TIME * 0.006, high * 0.21)).b * 0.4;
	float k = smoothstep(0.50, 0.98, c + (n - 0.5) * 0.9 - high * 0.012);
	ALBEDO = mix(dark, light, smoothstep(0.42, 0.72, n) * smoothstep(1.0, 0.3, k) * (0.45 + high * 0.09));
	ALPHA = k * 0.62;
}
