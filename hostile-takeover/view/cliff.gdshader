shader_type spatial;
render_mode world_vertex_coords, shadows_disabled, cull_disabled;
uniform sampler2D rock_tex : source_color, filter_nearest_mipmap, repeat_enable;
uniform float tile = 8.0;
uniform float anger = 0.0;
uniform vec4 who = vec4(0.0, 0.0, 0.0, -1.0);
varying vec3 wp;
varying vec3 wn;

void vertex() { wp = VERTEX; wn = NORMAL; }

float bayer(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int i = q.x + q.y * 4;
	float m[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}

void fragment() {
	if (who.w > 0.0 && wp.z > who.z + 0.3) {
		float k = smoothstep(who.w, who.w * 0.5, length((SCREEN_UV - who.xy) * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0)));
		if (k * 0.8 > bayer(FRAGCOORD.xy)) discard;
	}
	vec2 uv = wn.y > 0.55 ? wp.xz : (abs(wn.x) > abs(wn.z) ? wp.zy : wp.xy);
	uv = (floor(uv * 64.0) + 0.5) / 64.0;
	vec3 c = texture(rock_tex, uv / tile * 1.3).rgb;
	ALBEDO = c * mix(0.5, 2.0, clamp(wn.y, 0.0, 1.0)) * COLOR.r * vec3(0.92, 0.98, 1.12);
	EMISSION = vec3(0.30, 0.42, 0.7) * COLOR.b * 0.05;
	ROUGHNESS = 0.38;
	SPECULAR = 0.5;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn + (c - 0.3) * 0.5, 0.0)).xyz);
}
