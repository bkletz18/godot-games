shader_type spatial;
// What a flash leaves behind: the body as it was a moment ago, only light. Brighter along its edges, so the pose reads. See Body.ghost_material
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled, skip_vertex_transform, fog_disabled;
#include "body.gdshaderinc"

void vertex() {
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	float foot_z;
	float high;
	rest = v;
	place(v, n, CUSTOM0, CUSTOM1, MODEL_MATRIX, VIEW_MATRIX, 0.0, foot_z, high);
	base_z = foot_z;
	above = high;
	VERTEX = v;
	NORMAL = n;
}

void fragment() {
	float edge = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 1.6);
	ALBEDO = i_tint.rgb * (0.16 + 1.1 * edge);
	ALPHA = i_tint.a;
}
