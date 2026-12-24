shader_type spatial;
// Flat marks on the ground, one draw for all: 0 soft shadow, 1 light pool, 4 company ring, 5 flickering glow, 6 wet reflection running towards the camera, 7 headlights running along x
// They follow the land, and are pulled a little towards the camera so no bump swallows them.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords;
#include "height.gdshaderinc"
uniform float dim = 1.0;                  // what is left of the light (not of the shadows) when a boss has woken
varying flat vec4 cu;
varying flat vec4 co;
varying vec3 wp;
void vertex() {
	cu = INSTANCE_CUSTOM;
	co = COLOR;
	VERTEX.y += land_h(VERTEX.xz);
	wp = VERTEX;
	VERTEX += normalize(CAMERA_POSITION_WORLD - VERTEX) * 0.28;
}
void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = length(q);
	int kind = int(cu.x + 0.5);
	vec3 rgb = vec3(0.0);
	float a = 0.0;
	if (kind == 0) {
		a = smoothstep(1.0, 0.3, d) * co.a;
	} else if (kind == 1) {
		float k = max(0.0, 1.0 - d);
		rgb = co.rgb * k * k * co.a;
	} else if (kind == 5) {
		float k = max(0.0, 1.0 - d);
		rgb = co.rgb * k * k * co.a * (0.85 + 0.15 * sin(TIME * 5.0 + cu.w * 9.0));
	} else if (kind == 4) {
		float w = fwidth(d);
		float r = smoothstep(0.80 - w, 0.80, d) * smoothstep(0.98, 0.98 - w * 1.5, d);
		rgb = co.rgb * r * co.a;
		a = r * co.a * 0.8;
	} else if (kind == 7) {
		float x = UV.x;
		float wide = mix(0.16, 1.0, x);
		float k = smoothstep(wide, wide * 0.15, abs(q.y)) * smoothstep(0.0, 0.06, x) * pow(max(1.0 - x, 0.0), 1.4);
		k += smoothstep(0.35, 0.0, length(vec2((x - 0.08) * 7.0, abs(q.y) - 0.18) * vec2(0.5, 2.4))) * 0.7;
		rgb = co.rgb * k * co.a;
	} else {
		vec2 g = floor(wp.xz * 32.0) / 32.0;
		float rip = fract(sin(dot(vec2(floor(g.y * 11.0), floor(g.x * 2.0 + g.y * 0.7)), vec2(12.99, 78.23))) * 43758.5);
		float wob = q.x + sin(g.y * 9.0 + TIME * 0.8) * 0.18;
		float k = smoothstep(1.0, 0.0, abs(wob)) * smoothstep(1.0, -0.2, UV.y) * smoothstep(0.0, 0.08, UV.y);
		rgb = co.rgb * k * co.a * smoothstep(0.1, 0.7, rip) * 1.1;
	}
	ALBEDO = rgb * dim;
	ALPHA = a;
}
