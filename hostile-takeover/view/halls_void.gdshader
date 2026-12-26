shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
// What the rooms of the ore depot hang in: stars and a dim cloud in the colour of the room you are in
uniform vec3 tone : source_color = vec3(0.9, 0.2, 0.3);
varying vec3 at;

float rnd(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(rnd(i), rnd(i + vec2(1, 0)), f.x), mix(rnd(i + vec2(0, 1)), rnd(i + vec2(1, 1)), f.x), f.y);
}

float stars(vec2 p, float many) {
	vec2 i = floor(p);
	vec2 o = vec2(rnd(i), rnd(i + 7.0)) * 0.7 + 0.15;
	float d = length(fract(p) - o);
	float big = rnd(i + 3.0);
	return step(1.0 - many, rnd(i + 11.0)) * smoothstep(0.10 * big + 0.03, 0.0, d) * (0.6 + 0.4 * sin(TIME * (0.5 + big) + big * 40.0));
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = at.xz;
	float cloud = noise(p * 0.035) * 0.55 + noise(p * 0.09 + 5.0) * 0.3 + noise(p * 0.24 + 9.0) * 0.15;
	cloud = smoothstep(0.48, 0.85, cloud);
	vec3 c = mix(vec3(0.006, 0.006, 0.014), mix(tone, vec3(0.35, 0.12, 0.6), 0.5) * 0.22, cloud);
	c += vec3(0.75, 0.8, 1.0) * stars(p * 0.55, 0.45) + mix(tone, vec3(1.0), 0.4) * stars(p * 1.3 + 40.0, 0.25) * 0.7;
	ALBEDO = c;
}
