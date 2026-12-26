shader_type spatial;
// The clouds under the town. One picture (tools/town_tiles.py): r how high, g and b which way it faces, a the drawn lines. Two planes of it, one deep down and closed, one nearer with holes.
render_mode unshaded, shadows_disabled;

uniform sampler2D cloud_tex : filter_nearest_mipmap, repeat_enable;
uniform vec2 mid;
uniform bool whole = true;
uniform vec3 lit : source_color = vec3(0.52, 0.47, 0.48);
uniform vec3 dark : source_color = vec3(0.022, 0.024, 0.032);
uniform vec3 deep : source_color = vec3(0.16, 0.006, 0.012);
varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = (wp.xz - mid) / (whole ? 120.0 : 74.0) + (whole ? vec2(TIME * 0.0011, 0.0) : vec2(0.31 + TIME * 0.0030, 0.17));
	vec4 c = texture(cloud_tex, p);
	vec2 g = (c.gb - 0.5) * 2.0;
	float up = c.r;
	if (!whole) {
		// a ring round the island stays open, so its walls are in the moon
		float near = smoothstep(26.0, 50.0, length((wp.xz - mid) * vec2(0.85, 1.05)));
		if (up < mix(1.1, 0.52, near)) discard;
	}
	float l = clamp(0.52 + g.x * 0.42 - g.y * 0.30, 0.0, 1.0);          // the moon stands to the left and in front
	l = pow(smoothstep(0.30, 1.0, l), 1.8) * mix(0.35, 1.0, smoothstep(0.05, 0.65, up));
	vec3 col = mix(dark, lit, l);
	col *= mix(0.55, 1.0, c.a);
	col = mix(deep, col, smoothstep(0.03, 0.08, up));
	ALBEDO = col * 0.80;
}
