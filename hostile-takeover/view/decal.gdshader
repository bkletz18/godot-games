shader_type spatial;
// Flat marks on the ground, one draw for all: 0 soft shadow, 1 light pool, 4 company ring, 5 flickering glow, 6 wet reflection running towards the camera, 7 headlights running along x
// They follow the land, and are pulled a little towards the camera so no bump swallows them.
render_mode unshaded, fog_disabled, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords;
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
	} else if (kind == 8) {                 // broken ground: a dark hollow and cracks running out of it
		vec2 p = (floor(q * 90.0) + 0.5) / 90.0;
		float r = length(p);
		float s = cu.w;
		float n = 7.0;
		float bend = 0.030 * sin(r * 13.0 + s) + 0.016 * sin(r * 31.0 + s * 3.0);
		float g = (atan(p.y, p.x) / 6.28318 + 0.5 + bend) * n + s;
		float id = mod(floor(g), n);
		float len = 0.50 + 0.48 * fract(sin(id * 12.9 + s) * 437.5);
		float off = abs(fract(g) - 0.5) / n * 6.28318 * r;       // how far from the middle of the crack
		float line = step(off, 0.034 * (1.0 - r / len) + 0.004) * step(r, len);
		a = max(line, smoothstep(0.60, 0.20, r) * 0.6) * co.a;
	} else if (kind == 7) {
		float x = UV.x;
		float wide = mix(0.16, 1.0, x);
		float k = smoothstep(wide, wide * 0.15, abs(q.y)) * smoothstep(0.0, 0.06, x) * pow(max(1.0 - x, 0.0), 1.4);
		k += smoothstep(0.35, 0.0, length(vec2((x - 0.08) * 7.0, abs(q.y) - 0.18) * vec2(0.5, 2.4))) * 0.7;
		rgb = co.rgb * k * co.a;
	} else {
		vec2 g = wp.xz;                       // light lies on wet stone in soft patches that drift a little
		float rip = sin(g.y * 6.1 + sin(g.x * 2.3 + TIME * 0.5) * 1.4) * sin(g.x * 4.7 - g.y * 1.9 + sin(g.y * 3.1) * 1.7) + 0.5 * sin(g.y * 13.0 + g.x * 7.0 + sin(g.x * 9.0) * 1.2);
		float wob = q.x + sin(g.y * 4.0 + TIME * 0.8) * 0.12;
		float k = smoothstep(1.0, 0.0, abs(wob)) * smoothstep(1.0, -0.2, UV.y) * smoothstep(0.0, 0.08, UV.y);
		rgb = co.rgb * k * k * co.a * mix(0.35, 1.0, smoothstep(-0.7, 0.9, rip));
	}
	if (OUTPUT_IS_SRGB) rgb *= 2.2;           // the simple renderer adds light darker
	ALBEDO = rgb * dim;
	ALPHA = a;
}
