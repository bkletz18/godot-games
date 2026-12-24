shader_type spatial;
// Boulders and rock faces: the mesh holds metres above the ground, the land's height is added here.
render_mode world_vertex_coords, cull_disabled;
#include "height.gdshaderinc"
#include "peek.gdshaderinc"
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float tile = 8.0;
uniform float anger = 0.0;
uniform float stone = 1.0;                // 0 the blue stone of 5.2, 1 charcoal
varying vec3 wp;
varying vec3 wn;

void vertex() {
	VERTEX.y += land_h(VERTEX.xz);
	wp = VERTEX;
	wn = NORMAL;
}

void fragment() {
	if (!IN_SHADOW_PASS && hides_player(SCREEN_UV, VIEWPORT_SIZE, FRAGCOORD.xy, wp.z - 0.05)) discard;
	if (peek_n > 0 && !IN_SHADOW_PASS && peeked(wp, 0.35, SCREEN_UV, VIEWPORT_SIZE, FRAGCOORD.xy)) discard;
	vec3 w = pow(abs(wn), vec3(6.0));
	w /= w.x + w.y + w.z;
	vec2 uv = w.y > max(w.x, w.z) ? wp.xz : (w.x > w.z ? wp.zy : wp.xy);
	vec3 c = texture(rock_tex, uv / tile * 1.3).rgb;
	c = mix(c, dot(c, vec3(0.30, 0.45, 0.25)) * vec3(1.10, 1.0, 0.86), stone);
	float top = clamp(wn.y, 0.0, 1.0);
	float band = 0.82 + 0.18 * smoothstep(-0.2, 0.3, sin(wp.y * 5.5 + sin(wp.x * 0.7 + wp.z * 0.5) * 1.6));      // layers in the stone
	ALBEDO = c * mix(0.85 * band, 1.7, smoothstep(0.3, 0.9, top)) * COLOR.r * vec3(0.94, 0.98, 1.08);
	EMISSION = vec3(0.30, 0.42, 0.7) * COLOR.b * 0.035;
	EMISSION += ALBEDO * mix(vec3(0.55, 0.66, 0.95), vec3(0.72, 0.72, 0.78), stone) * (0.16 + 0.10 * wn.y);      // night sky: a face no light reaches is dark, never black
	ROUGHNESS = 0.5;
	SPECULAR = 0.45;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn + (c - 0.3) * 0.6, 0.0)).xyz);
}
