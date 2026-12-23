// Holes of dots in whatever stands or rises between the camera and somebody who matters: you, and the creatures nearest to you.
uniform int peek_n = 0;
uniform vec4 peeks[8];                          // screen place, z on the map, height of the ground there
uniform float peek_r = 0.09;                    // in screen heights

bool peeked(vec3 pk_at, float pk_over, vec2 pk_uv, vec2 pk_size, vec2 pk_pixel) {
	for (int pk_i = 0; pk_i < peek_n; pk_i++) {
		if (pk_at.z > peeks[pk_i].z + 0.4 && pk_at.y > peeks[pk_i].w + pk_over) {
			float pk_k = smoothstep(peek_r, peek_r * 0.5, length((pk_uv - peeks[pk_i].xy) * vec2(pk_size.x / pk_size.y, 1.0)));
			if (pk_k * 0.8 > dither4(pk_pixel)) return true;
		}
	}
	return false;
}
