// Shared by every shader that draws something in the world. The land's height is added here, on the graphics card; scripts go on using y = 0 as "on the ground".
//   sprites and models: VERTEX.y += land_h(MODEL_MATRIX[3].xz)     ground, marks and decals: at every vertex
//   hides_player(...)  in fragment(): discard when true, so tall things turn see-through where they stand in front of you
global uniform sampler2D height_map : filter_nearest, repeat_disable;   // metres, one point in the middle of each cell. One black point while you are in the Rift
global uniform vec2 height_size;                                         // metres the map covers
global uniform vec4 see_player;                                          // your place on the screen (0..1), your z on the map, radius in screen heights (0 or less: off)

// Long names on purpose: a uniform called "p" in the shader that includes this would quietly take the place of a local "p" here.
float land_h(vec2 xz) {
	ivec2 lh_n = textureSize(height_map, 0);
	vec2 lh_p = clamp(xz / height_size, vec2(0.0), vec2(1.0)) * vec2(lh_n) - 0.5;
	ivec2 lh_i = ivec2(floor(lh_p));
	vec2 lh_f = lh_p - vec2(lh_i);
	ivec2 lh_a = clamp(lh_i, ivec2(0), lh_n - 1);
	ivec2 lh_b = clamp(lh_i + 1, ivec2(0), lh_n - 1);
	float lh_top = mix(texelFetch(height_map, lh_a, 0).x, texelFetch(height_map, ivec2(lh_b.x, lh_a.y), 0).x, lh_f.x);
	float lh_low = mix(texelFetch(height_map, ivec2(lh_a.x, lh_b.y), 0).x, texelFetch(height_map, lh_b, 0).x, lh_f.x);
	return mix(lh_top, lh_low, lh_f.y);
}

// Which way the ground looks here, from the heights a metre around
vec3 land_n(vec2 xz) {
	float ln_x = land_h(xz + vec2(1.0, 0.0)) - land_h(xz - vec2(1.0, 0.0));
	float ln_z = land_h(xz + vec2(0.0, 1.0)) - land_h(xz - vec2(0.0, 1.0));
	return normalize(vec3(-ln_x, 2.0, -ln_z));
}

float dither4(vec2 pixel) {
	ivec2 d4_q = ivec2(mod(pixel, 4.0));
	int d4_i = d4_q.x + d4_q.y * 4;
	const float d4_m[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (d4_m[d4_i] + 0.5) / 16.0;
}

// foot_z: where the thing stands on the map (its front edge). Not for shadow passes.
bool hides_player(vec2 screen_uv, vec2 screen_size, vec2 pixel, float foot_z) {
	if (see_player.w <= 0.0 || foot_z <= see_player.z + 0.25) return false;
	float hp_k = smoothstep(see_player.w, see_player.w * 0.5, length((screen_uv - see_player.xy) * vec2(screen_size.x / screen_size.y, 1.0)));
	return hp_k * 0.8 > dither4(pixel);
}
