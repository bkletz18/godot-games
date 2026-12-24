shader_type spatial;
// The trail behind a blade, drawn along the path it really took. UV.x: age, 0 at the blade .. 1 gone. UV.y: 0 near the hand, 1 at the tip, more: the air it pushes away.
// UV2.x: metres travelled, for streaks that stay where they were drawn. COLOR: its colour, a = strength
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, world_vertex_coords, fog_disabled;
#include "height.gdshaderinc"
uniform float stretch = 1.555;

void vertex() {
	float ground = land_h(VERTEX.xz);
	VERTEX.y = VERTEX.y * stretch + ground;
	if (VERTEX.y < ground + 0.05) {
		vec3 ray = VERTEX - INV_VIEW_MATRIX[3].xyz;
		VERTEX -= ray * ((VERTEX.y - ground - 0.05) / ray.y);
	}
}

float noise(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	float row = floor(UV.y * 30.0) / 30.0;                 // chunky, like the pictures
	float age = floor(UV.x * 14.0) / 14.0;
	float left = 1.0 - age;
	vec3 rgb = vec3(0.0);
	float a = 0.0;
	if (UV.y <= 1.0) {
		float long = pow(row, 1.6) * (0.55 + 0.6 * noise(vec2(row * 91.0, 3.0)));      // each streak has its own length, longest at the tip
		float on = step(age, long);
		float edge = smoothstep(0.80, 0.93, row) * step(age, 0.92);
		float body = on * (0.18 + 0.55 * row * row) * left;
		body *= 0.75 + 0.45 * step(0.45, noise(vec2(row * 57.0, floor(UV2.x * 2.5))));
		rgb = COLOR.rgb * body + mix(COLOR.rgb, vec3(1.0), 0.85 * left * left) * edge * (0.2 + 0.85 * left);
		a = clamp(body * 0.55 + edge * left * 0.8, 0.0, 1.0);
	} else {                                                // two thin lines of wind outside it
		float n = floor((UV.y - 1.0) * 60.0);
		float k = (n == 4.0 ? 0.16 : (n == 9.0 ? 0.07 : 0.0)) * left;
		rgb = mix(COLOR.rgb, vec3(1.0), 0.3) * k;
		a = k * 0.3;
	}
	ALBEDO = rgb * COLOR.a;
	ALPHA = a * COLOR.a;
}
