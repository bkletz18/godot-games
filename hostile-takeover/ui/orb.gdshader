shader_type canvas_item;
// A glass ball with something alive in it: health on the left of the console, mana on the right.
uniform float level = 1.0;       // how full, 0 to 1
uniform float ghost = 1.0;       // how full it was a moment ago: shown in bone
uniform vec3 col : source_color = vec3(0.65, 0.13, 0.18);
uniform float hurt = 0.0;        // 1 just after a blow: it flashes and slops
uniform float beat = 0.0;        // 0 to 1: nearly empty, it throbs
uniform float now = 0.0;
uniform float cells = 270.0;     // how fine it is drawn

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	vec2 uv = (floor(UV * cells) + 0.5) / cells;
	vec2 p = uv * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) { discard; }
	float z = sqrt(1.0 - r * r);
	float wave = (sin(p.x * 5.0 + now * 2.2) + sin(p.x * 9.0 - now * 3.1) * 0.5) * (0.016 + 0.05 * hurt);
	float h = 1.0 - uv.y + wave * step(0.02, level) * step(level, 0.985);
	vec2 q = p / (0.55 + 0.45 * z) * 2.1;      // bends round the ball
	float n = noise(q + vec2(now * 0.13, now * 0.3) + 2.0 * noise(q * 1.3 - vec2(now * 0.17, -now * 0.1)));
	n = n * 0.6 + 0.27 * noise(q * 3.1 + vec2(-now * 0.2, now * 0.45)) + 0.13 * noise(q * 9.0 + vec2(now * 0.3, now * 0.8));
	vec3 c = vec3(0.045, 0.034, 0.04) + 0.05 * z * vec3(0.7, 0.6, 0.65);
	if (h < ghost) { c = vec3(0.89, 0.8, 0.65) * (0.55 + 0.35 * z); }
	if (h < level) {
		float k = 0.35 + 0.75 * n * (0.5 + 0.7 * z) + 0.25 * smoothstep(0.35, 1.0, n);
		c = col * k * 1.45;
		c += col * 0.9 * smoothstep(0.05, 0.0, level - h);      // the surface glows
		c += vec3(0.5, 0.25, 0.2) * hurt * 0.6 + col * beat * 0.7;
	}
	c *= mix(0.4, 1.0, smoothstep(0.0, 0.55, z));
	vec2 s = p - vec2(-0.36, -0.5);
	c += vec3(0.95, 0.88, 0.78) * 0.5 * smoothstep(0.24, 0.0, length(s * mat2(vec2(0.8, 0.6), vec2(-1.3, 1.7))));      // the window in the glass
	c += vec3(0.5, 0.42, 0.45) * 0.28 * smoothstep(0.82, 0.97, r) * max(dot(normalize(p), vec2(0.6, 0.8)), 0.0);
	COLOR = vec4(c, 1.0) * COLOR;
}
