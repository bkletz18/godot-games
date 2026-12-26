shader_type canvas_item;
// Foil: light that slides over the wrapper with the mouse, and by itself
uniform vec2 lamp = vec2(0.5);
uniform float hot = 0.0;               // how far it is torn: the light inside shows
uniform vec3 glow = vec3(1.0, 0.8, 0.4);
vec3 rainbow(float x) { return clamp(abs(mod(x * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0); }
void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float d = UV.x + UV.y * 0.45 - lamp.x * 1.5 + 0.1 - 0.10 * sin(TIME * 0.7);
	float a = exp(-pow(d / 0.09, 2.0)) * 0.42 + exp(-pow((d - 0.32) / 0.03, 2.0)) * 0.30;
	c.rgb += a * mix(vec3(1.0), rainbow(UV.x * 1.3 + UV.y * 0.8 + lamp.y), 0.45) * (0.35 + 0.65 * max(c.r, max(c.g, c.b)));
	c.rgb += glow * hot * exp(-max(UV.y - 0.08, 0.0) * 14.0) * 0.8;
	COLOR = c * COLOR;
}
