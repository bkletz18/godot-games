shader_type spatial;
// The thin glowing outline round what it holds: the same thing a little bigger, seen from the inside
#define HELD
render_mode cull_front, unshaded, shadows_disabled, skip_vertex_transform, fog_disabled;
#include "body.gdshaderinc"

void vertex() {
	float far = -(VIEW_MATRIX * MODEL_MATRIX[3]).z;
	float thick = far * 1.4 / PROJECTION_MATRIX[1][1] / 720.0;      // as thick on any screen
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	float foot_z;
	float high;
	rest = v;
	place(v, n, CUSTOM0, CUSTOM1, MODEL_MATRIX, VIEW_MATRIX, i_edge.a <= 0.01 || i_fx.z > 0.0 || IN_SHADOW_PASS ? 0.0 : thick * 2.0, foot_z, high);
	base_z = foot_z;
	above = high;
	VERTEX = v * (1.0 + 0.35 / length(v));                    // a step behind the body on the same line of sight, so it only shows where the body ends
	NORMAL = n;
	if (i_edge.a <= 0.01 || i_fx.z > 0.0) VERTEX = vec3(0.0);
}

void fragment() {
	if (IN_SHADOW_PASS || i_edge.a <= 0.01) discard;
	ALBEDO = i_edge.rgb * i_edge.a;
}
