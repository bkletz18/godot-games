shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// Thin mist over the floor of a room of the ore depot, in the colour of its glass
uniform vec3 tone : source_color = vec3(0.9, 0.3, 0.3);
uniform sampler2D grain : filter_linear, repeat_enable;
uniform float lit = 1.0;
uniform vec2 me = vec2(0.0);
varying vec2 at;

float rnd(vec2 p) {
	return fract(sin(dot(p, vec2(12.99, 78.23))) * 43758.5);
}

float noise(vec2 p) {                 // one look into a table of random numbers (ViewHalls.grain), many times cheaper than working them out
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return textureLod(grain, (i + f + 0.5) / 256.0, 0.0).r;
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float n = noise(at * 0.16 + vec2(TIME * 0.06, 0.0)) * 0.65 + noise(at * 0.45 - vec2(TIME * 0.10, TIME * 0.04)) * 0.35;
	float thick = smoothstep(0.42, 0.85, n);
	thick = floor(thick * 5.0 + rnd(floor(FRAGCOORD.xy)) * 0.8) / 5.0;      // in steps, like a wash of ink
	thick *= smoothstep(1.5, 5.0, distance(at, me));          // it parts around you
	ALBEDO = mix(tone, vec3(0.5, 0.5, 0.65), 0.45) * thick * 0.13 * lit;
}
