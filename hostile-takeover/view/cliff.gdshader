shader_type spatial;
// Boulders and rock faces: the mesh holds metres above the ground, the land's height is added here.
render_mode world_vertex_coords, cull_disabled;
#include "height.gdshaderinc"
#include "peek.gdshaderinc"
#include "chrome.gdshaderinc"
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float tile = 8.0;
uniform float anger = 0.0;
uniform vec3 tint = vec3(1.0);
uniform float stone = 1.0;                // 0 the blue stone of 5.2, 1 charcoal
uniform sampler2D pads : filter_nearest, repeat_disable;
uniform sampler2D rock_h : filter_linear_mipmap, repeat_enable;       // how high the stone lies, as on the ground (ground.gdshader)
uniform sampler2D plate_h : filter_linear_mipmap, repeat_enable;
uniform float deep = 0.42;                 // metres from the top of a slab to the bottom of a crack
varying vec3 wp;
varying vec3 wn;
varying vec3 corner;                       // which of the three corners of its face: the lines between faces are drawn from it. The mesh shares no corners

void vertex() {
	if (COLOR.g < 0.75 && texelFetch(pads, clamp(ivec2(floor(VERTEX.xz * 0.5)), ivec2(0), textureSize(pads, 0) - 1), 0).a > 0.25) VERTEX.y -= 6.0;      // loose things vanish under a floor
	VERTEX.y += land_h(VERTEX.xz);
	wp = VERTEX;
	wn = NORMAL;
	int nr = VERTEX_ID % 3;
	corner = vec3(nr == 0 ? 1.0 : 0.0, nr == 1 ? 1.0 : 0.0, nr == 2 ? 1.0 : 0.0);
}

float broken(vec2 q, float lod) {
	return textureLod(plate_h, vec2(q.x * 0.82 - q.y * 0.57, q.x * 0.57 + q.y * 0.82) / 15.0 + 0.4, lod).r * 0.62 + textureLod(rock_h, q / tile, lod).r * 0.38;
}

void fragment() {
	if (!IN_SHADOW_PASS && hides_player(SCREEN_UV, VIEWPORT_SIZE, FRAGCOORD.xy, wp.z - 0.05)) discard;
	if (peek_n > 0 && !IN_SHADOW_PASS && peeked(wp, 0.35, SCREEN_UV, VIEWPORT_SIZE, FRAGCOORD.xy)) discard;
	vec3 w = pow(abs(wn), vec3(6.0));
	w /= w.x + w.y + w.z;
	vec2 uv = w.y > max(w.x, w.z) ? wp.xz : (w.x > w.z ? wp.zy : wp.xy);
	float loose = COLOR.g < 0.75 ? 0.0 : 1.0;                 // a small stone or a root is not cut like a cliff
	vec3 look = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	// the face of a cliff is broken like the ground: slabs and deep cracks, whatever way the big triangles below run
	vec3 au = w.y > max(w.x, w.z) ? vec3(1.0, 0.0, 0.0) : (w.x > w.z ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0));
	vec3 av = w.y > max(w.x, w.z) ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	float foot = max(length(dFdx(uv)), length(dFdy(uv)));
	float lod = max(0.0, log2(foot * 1024.0 / tile));
	float h = 0.6;
	vec2 tilt = vec2(0.0);
	if (loose > 0.5) {
		vec2 slide = vec2(dot(look, au), dot(look, av)) / max(dot(look, wn), 0.35) * deep;
		h = broken(uv, lod);
		uv += slide * (h - 0.6);                              // near stands out, far lies back: two steps along the line of sight
		h = broken(uv, lod);
		float e = max(0.02, foot);
		tilt = vec2(broken(uv + vec2(e, 0.0), lod) - h, broken(uv + vec2(0.0, e), lod) - h) * deep / e;
	}
	vec3 c = texture(rock_tex, uv / tile * 1.3).rgb;
	vec3 grain = texture(rock_tex, uv.yx / tile * 4.7 + 0.31).rgb;
	c = mix(c, c * (0.35 + grain * 2.6), COLOR.g < 0.75 ? 0.0 : 0.8);      // the same stone again, much smaller: what is drawn on it is as fine as what is worn by whoever stands beside it
	c = mix(c, dot(c, vec3(0.30, 0.45, 0.25)) * vec3(1.10, 1.0, 0.86), stone);
	if (COLOR.g < 0.25) c = mix(vec3(0.030, 0.021, 0.016), vec3(0.15, 0.105, 0.075), smoothstep(0.03, 0.25, texture(rock_tex, uv * 0.9).r)) * 0.8;      // a root
	else if (COLOR.g < 0.75) c *= 0.62;
	float top = clamp(wn.y, 0.0, 1.0);
	vec3 big = texture(noise_tex, uv * 0.11).rgb;
	vec3 fine = texture(noise_tex, uv * 0.42 + big.rg * 0.12).rgb;
	float px = fwidth(uv.x) + fwidth(uv.y);
	float near = smoothstep(0.09, 0.03, px) * loose;
	float d = abs(fine.r - 0.5);
	float groove = (1.0 - smoothstep(0.010, 0.026 + px * 0.25, d)) * near;      // a crack, and the silver lip beside it
	float lip = smoothstep(0.020, 0.030, d) * (1.0 - smoothstep(0.036, 0.055 + px * 0.25, d)) * near;
	vec3 far = corner / max(fwidth(corner), vec3(0.00001));     // pixels to each side of the face
	float side = min(far.x, min(far.y, far.z));
	float chip = (1.0 - smoothstep(0.4, 1.7, side)) * smoothstep(0.50, 0.60, big.g + (fine.b - 0.5) * 0.9) * loose * smoothstep(0.06, 0.02, px);      // where two faces meet the stone is chipped bright, here and there
	float band = 0.82 + 0.18 * smoothstep(-0.2, 0.3, sin(wp.y * 5.5 + sin(wp.x * 0.7 + wp.z * 0.5) * 1.6));      // layers in the stone
	c *= mix(1.0, mix(0.62, 1.30, smoothstep(0.35, 0.65, fine.g)), loose) * (1.0 - groove * 0.7);
	c *= mix(1.0, mix(0.34, 2.0, smoothstep(0.12, 0.62, h)), loose);
	vec3 bent = normalize(wn + (c - 0.3) * 0.6 * (1.0 - loose) + (vec3(fine.r, big.g, fine.b) - 0.5) * 0.6 * loose + (big - 0.5) * 1.1 * loose - (au * tilt.x + av * tilt.y) * 1.2);
	ALBEDO = c * mix(0.85 * band, mix(1.7, 1.05, loose), smoothstep(0.3, 0.9, top)) * COLOR.r * vec3(0.94, 0.98, 1.08) * (OUTPUT_IS_SRGB ? pow(tint, vec3(0.4)) : tint);      // the simple renderer mixes light darker
	ALBEDO *= 1.0 + lip * 1.3 + chip * 0.5;
	EMISSION = vec3(0.30, 0.42, 0.7) * COLOR.b * 0.035;
	EMISSION += ALBEDO * mix(vec3(0.55, 0.66, 0.95), vec3(0.72, 0.72, 0.78), stone) * (0.16 + 0.10 * wn.y);      // night sky: a face no light reaches is dark, never black
	EMISSION += vec3(0.60, 0.63, 0.70) * (night_sky(reflect(-look, bent)) * 0.10 * (1.0 - groove) + chip * 0.02) * COLOR.r * loose;      // wet black stone holds a little of the sky
	ROUGHNESS = 0.5;
	SPECULAR = 0.45;
	NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);
}
