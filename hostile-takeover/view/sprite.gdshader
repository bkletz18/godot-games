shader_type spatial;
// Upright pixel sprites. y is stretched so a sprite looks full height from the tilted camera while depth sorting stays that of a standing card.
render_mode world_vertex_coords, cull_disabled, shadows_disabled, specular_disabled;

uniform sampler2D tex : source_color, filter_nearest_mipmap, repeat_disable;
uniform float stretch = 1.555;
uniform float sway = 0.0;
uniform float bob = 0.0;                       // metres it floats up and down
uniform vec4 tone = vec4(1.0, 1.0, 1.0, 0.0);  // recolours the whole picture by brightness, a = how much
uniform vec4 who = vec4(0.0, 0.0, 0.0, -1.0);   // the player's place on screen (0..1), ground z, and see-through radius in screen heights (below 0: off)
uniform vec3 rim_col : source_color = vec3(0.62, 0.76, 1.0);
uniform float lift = 0.0;                      // a little light of its own, so fighters never sink into the dark
uniform vec4 violet = vec4(1.0, 1.0, 1.0, 0.0);  // what the violet parts of the picture (a portal's light) turn into, a = how much
instance uniform vec4 i_fx = vec4(0.0, 1.0, 0.0, 0.25);   // white flash, glow of bright parts, dissolve, rim light
instance uniform vec4 i_tint = vec4(1.0, 1.0, 1.0, 0.0);  // colour and how much of it
instance uniform float i_flip = 1.0;
instance uniform vec4 i_edge = vec4(0.0);                 // a thin glowing outline: colour and strength
varying float base_z;

void vertex() {
	base_z = MODEL_MATRIX[3].z;
	VERTEX.x += sway * (1.0 - UV.y) * sin(TIME * 1.7 + base_z + MODEL_MATRIX[3].x * 0.7);
	VERTEX.y += bob * sin(TIME * 0.6 + base_z * 1.7 + MODEL_MATRIX[3].x);
	VERTEX.y *= stretch;
}

float bayer(vec2 p) {
	ivec2 q = ivec2(mod(p, 4.0));
	int i = q.x + q.y * 4;
	float m[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[i] + 0.5) / 16.0;
}

void fragment() {
	vec2 uv = vec2(i_flip < 0.0 ? 1.0 - UV.x : UV.x, UV.y);
	vec4 c = texture(tex, uv);
	vec2 px = 1.0 / vec2(textureSize(tex, 0));
	bool line = false;
	if (c.a < 0.5) {
		if (i_edge.a <= 0.01 || i_fx.z > 0.0) discard;
		vec2 o = max(px * 1.1, fwidth(UV) * 1.15);
		float near = max(max(texture(tex, uv + vec2(o.x, 0.0)).a, texture(tex, uv - vec2(o.x, 0.0)).a), max(texture(tex, uv + vec2(0.0, o.y)).a, texture(tex, uv - vec2(0.0, o.y)).a));
		if (near < 0.5) discard;
		line = true;
	}
	if (i_fx.z > 0.0) {
		vec2 b = floor(uv / px / 3.0);
		float h = fract(sin(dot(b, vec2(12.9898, 78.233))) * 43758.5453);
		if (h < i_fx.z) discard;
		c.rgb = mix(c.rgb, (i_edge.a > 0.0 ? i_edge.rgb : vec3(0.6, 0.25, 1.0)) * 1.3, smoothstep(0.18, 0.0, h - i_fx.z));
	}
	if (who.w > 0.0 && base_z > who.z + 0.25) {
		float k = smoothstep(who.w, who.w * 0.5, length((SCREEN_UV - who.xy) * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0)));
		if (k * 0.8 > bayer(FRAGCOORD.xy)) discard;
	}
	if (violet.a > 0.0 && c.b > c.g * 1.2 && c.r > c.g * 1.05) c.rgb = mix(c.rgb, c.b * 1.15 * mix(violet.rgb, vec3(1.0), smoothstep(0.55, 1.0, c.g)), violet.a);
	if (tone.a > 0.0) c.rgb = mix(c.rgb, max(c.r, max(c.g, c.b)) * mix(tone.rgb, vec3(1.0), smoothstep(0.75, 1.0, max(c.r, max(c.g, c.b))) * 0.5), tone.a);
	float rim = 1.0 - texture(tex, uv + vec2(-i_flip * px.x, -px.y) * 1.5).a;
	float hi = max(c.r, max(c.g, c.b));
	float lo = min(c.r, min(c.g, c.b));
	float hot = smoothstep(0.32, 0.6, hi - lo) * smoothstep(0.42, 0.8, hi) + smoothstep(0.62, 0.9, lo) * 0.8;
	ALBEDO = mix(c.rgb, c.rgb * i_tint.rgb * 1.6, i_tint.a);
	EMISSION = c.rgb * hot * 1.5 * i_fx.y + rim * mix(rim_col, i_tint.rgb, i_tint.a) * i_fx.w + c.rgb * lift + i_tint.rgb * i_tint.a * 0.12 + vec3(1.0, 0.97, 0.92) * i_fx.x;
	if (line) {
		ALBEDO = vec3(0.0);
		EMISSION = i_edge.rgb * i_edge.a;
	}
	ROUGHNESS = 1.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 0.6, 0.8, 0.0)).xyz);
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * (0.4 + 0.6 * clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0)) / PI;
}
