shader_type spatial;
// Embers of magic that drift around wherever the camera is.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform, fog_disabled;
#include "height.gdshaderinc"
uniform vec3 mid = vec3(0.0);
uniform float anger = 0.0;
uniform vec3 tint = vec3(1.0, 0.45, 0.12);
varying vec3 c;
void vertex() {
	vec3 s = MODEL_MATRIX[3].xyz;                  // 0..1 seeds
	vec3 box = vec3(56.0, 13.0, 50.0);
	float t = TIME * (0.5 + anger);
	vec3 at = s * box + vec3(TIME * (0.4 + s.y) + sin(TIME * 0.4 + s.z * 30.0), TIME * (0.2 + 0.4 * s.x), sin(TIME * 0.3 + s.x * 40.0));
	at.xz -= mid.xz - box.xz * 0.5;
	at = mod(at, box);
	float life = sin(at.y / box.y * PI);
	at.xz += mid.xz - box.xz * 0.5;
	at.y += land_h(mid.xz) - 0.5;
	vec3 vp = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	vp.xy += (UV - 0.5) * (0.04 + 0.05 * s.y);
	c = tint * life * (0.55 + 0.45 * sin(TIME * 3.0 + s.z * 60.0));
	VERTEX = vp;
	NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() { ALBEDO = c; }
