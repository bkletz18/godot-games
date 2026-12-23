shader_type spatial;
// Flat marks on the ground, one draw for all: 0 soft shadow, 1 light pool, 4 company ring, 5 flickering glow, 6 wet reflection running towards the camera
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled;
varying flat vec4 cu;
varying flat vec4 co;
varying vec3 wp;
void vertex() { cu = INSTANCE_CUSTOM; co = COLOR; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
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
		float r = smoothstep(0.76, 0.8, d) * smoothstep(1.0, 0.96, d);
		rgb = co.rgb * r * co.a;
		a = r * co.a * 0.8;
	} else {
		vec2 g = floor(wp.xz * 32.0) / 32.0;
		float rip = fract(sin(dot(vec2(floor(g.y * 11.0), floor(g.x * 2.0 + g.y * 0.7)), vec2(12.99, 78.23))) * 43758.5);
		float wob = q.x + sin(g.y * 9.0 + TIME * 0.8) * 0.18;
		float k = smoothstep(1.0, 0.0, abs(wob)) * smoothstep(1.0, -0.2, UV.y) * smoothstep(0.0, 0.08, UV.y);
		rgb = co.rgb * k * co.a * smoothstep(0.1, 0.7, rip) * 1.1;
	}
	ALBEDO = rgb;
	ALPHA = a;
}
