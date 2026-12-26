// What polished metal and black glass out on the land mirror: a night sky with one pale band low in the west, the moon above it, and black below. 0..1
float night_sky(vec3 back) {
	return smoothstep(0.02, 0.10, back.y) * (1.0 - smoothstep(0.26, 0.34, back.y)) * smoothstep(0.35, -0.55, back.x) * 0.55
		+ smoothstep(0.90, 0.955, dot(back, normalize(vec3(-0.74, 0.62, 0.26))))
		+ smoothstep(0.62, 0.90, back.y) * 0.16;
}
