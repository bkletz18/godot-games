shader_type canvas_item;
// One trading card held in the hand: a flat picture turned in space, printed foil that follows the light, and the halo behind the rare ones.
// The control is larger than the card by MARGIN on every side, so the card can lean out and the halo has room.
uniform sampler2D face : source_color, hint_default_black, filter_linear_mipmap, repeat_disable;
uniform sampler2D back : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D dust : filter_linear_mipmap, repeat_enable;
uniform vec2 lean = vec2(0.0);        // radians: over the x and the y axis
uniform vec2 lamp = vec2(0.5, 0.35);  // where the light falls on the card, 0..1
uniform float on = 0.0;               // 1: the mouse is over it
uniform int tier = 0;
uniform vec3 col = vec3(1.0);         // the colour of its rarity
uniform float halo = 1.0;
uniform float dim = 0.0;              // 1: grey, not to be used now
uniform float picked = 0.0;
uniform float seed = 0.0;
const float MARGIN = 0.16;
const float FAR = 3.4;                // how far the eye is away, in card widths

vec3 rainbow(float x) { return clamp(abs(mod(x * 6.0 + vec3(0.0, 4.0, 2.0), 6.0) - 3.0) - 1.0, 0.0, 1.0); }
vec3 dodge(vec3 a, vec3 b) { return min(vec3(1.0), a / max(vec3(0.06), 1.0 - b)); }
float box(vec2 p, vec2 h, float r) { vec2 q = abs(p) - h + r; return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r; }

void fragment() {
	vec2 p = (UV - 0.5) * (1.0 + 2.0 * MARGIN) * vec2(1.0, 1.4);
	float cx = cos(lean.x), sx = sin(lean.x), cy = cos(lean.y), sy = sin(lean.y);
	vec3 ax = vec3(cy, 0.0, -sy);
	vec3 ay = vec3(sx * sy, cx, sx * cy);
	vec3 n = cross(ax, ay);
	vec3 d = vec3(p, FAR);
	float k = FAR * n.z / (abs(dot(n, d)) < 0.0001 ? 0.0001 : dot(n, d));
	vec3 q = vec3(0.0, 0.0, -FAR) + d * k;
	vec2 c = vec2(dot(q, ax), dot(q, ay));
	float edge = box(c, vec2(0.5, 0.7), 0.045);
	float px = max(fwidth(edge), 0.0005);
	float inside = k > 0.0 ? 1.0 - smoothstep(-px, 0.0, edge) : 0.0;
	vec2 uv = vec2(c.x + 0.5, c.y / 1.4 + 0.5);
	bool behind = dot(n, vec3(0.0, 0.0, 1.0)) < 0.0;
	vec4 o = vec4(0.0);
	// what is behind the card: its shadow, the halo, the line of the chosen one
	float flat_edge = box(p - vec2(0.0, 0.0), vec2(0.5 * abs(cy), 0.7 * abs(cx)), 0.045);
	float dark = (1.0 - smoothstep(-0.02, 0.10, box(p - vec2(0.0, 0.035), vec2(0.5 * abs(cy), 0.7 * abs(cx)), 0.045))) * 0.75;
	o = vec4(vec3(0.0), dark);
	if (tier >= 2 && !behind) {
		float a = atan(p.y, p.x) / TAU;
		float rays = 0.72 + 0.28 * sin(a * TAU * 9.0 + TIME * 0.9 + seed) * sin(a * TAU * 5.0 - TIME * 0.6);
		float out_ = max(flat_edge, 0.0);
		float g = (tier == 3 ? exp(-out_ * 17.0) : exp(-out_ * 26.0) * 0.75) * rays * halo * (0.8 + 0.35 * on) * (1.0 - smoothstep(0.10, 0.155, out_));
		vec3 hc = tier == 3 ? mix(vec3(1.0, 0.66, 0.16), rainbow(a * 2.0 + TIME * 0.06 + seed), 0.28 + 0.15 * sin(TIME)) : col;
		o = vec4(mix(o.rgb * o.a, hc, g), 0.0);
		o.a = 1.0 - (1.0 - dark) * (1.0 - g);
		o.rgb /= max(o.a, 0.001);
	}
	if (picked > 0.0) {
		float l = 1.0 - smoothstep(0.008, 0.008 + px * 1.5, abs(flat_edge - 0.016));
		o = mix(o, vec4(1.0, 0.92, 0.72, 1.0), l * picked);
	}
	if (inside > 0.0) {
		vec3 b;
		vec2 idle = vec2(0.5 + 0.38 * sin(TIME * 0.45 + seed), 0.45 + 0.35 * sin(TIME * 0.33 + seed * 1.7));
		vec2 at = mix(idle, lamp, on);
		float near = length((uv - at) * vec2(1.0, 1.4));
		if (behind) {
			b = textureLod(back, vec2(1.0 - uv.x, uv.y), log2(max(1.0, 700.0 * fwidth(uv.y)))).rgb;
			b += vec3(0.9, 0.7, 0.55) * 0.22 * exp(-near * near * 9.0);
		} else {
			b = textureLod(face, uv, log2(max(1.0, 700.0 * fwidth(c.y) / 1.4)) - 0.35).rgb;
			float t = float(tier);
			// the picture and the metal of the frame carry the foil, the words stay readable
			float art = smoothstep(0.10, 0.12, uv.y) * (1.0 - smoothstep(0.62, 0.64, uv.y)) * smoothstep(0.035, 0.05, uv.x) * (1.0 - smoothstep(0.95, 0.965, uv.x));
			float text = smoothstep(0.69, 0.70, uv.y) * (1.0 - smoothstep(0.955, 0.965, uv.y)) * smoothstep(0.045, 0.055, uv.x) * (1.0 - smoothstep(0.945, 0.955, uv.x));
			float metal = (1.0 - art) * (1.0 - text) * smoothstep(0.18, 0.6, max(b.r, max(b.g, b.b)));
			float power = tier == 0 ? 0.10 * on : tier == 1 ? 0.13 + 0.12 * on : tier == 2 ? 0.24 + 0.16 * on : 0.32 + 0.18 * on;
			float band = uv.x * 0.9 + uv.y * 0.55 + at.x * 1.1 + at.y * 0.6;
			vec3 rb = rainbow(band * 1.7);
			float sweep = 0.35 + 0.65 * smoothstep(0.75, 0.0, near);
			float grain = 0.75 + 0.25 * sin((uv.x * 1.0 + uv.y * 1.4) * 260.0);
			b = dodge(b, rb * power * sweep * grain * (art * 0.85 + metal));
			if (tier >= 1) {
				float s = texture(dust, uv * vec2(1.7, 2.4)).r;
				float blink = 0.55 + 0.45 * sin(TIME * 2.3 + s * 40.0 + uv.x * 21.0 + uv.y * 13.0);
				b = dodge(b, vec3(s) * blink * (0.25 + 0.25 * t) * smoothstep(0.75, 0.05, near) * (1.0 - text));
			}
			if (tier >= 2) {
				float rim = smoothstep(-0.036, -0.030, edge);
				vec2 w = uv - at;
				b = mix(b, dodge(b, rainbow(atan(w.y, w.x) / TAU + TIME * 0.05)), rim * (tier == 3 ? 0.65 : 0.4));
			}
			float g = exp(-near * near * 7.0) * (0.10 + 0.22 * on) * (1.0 - text * 0.6);
			b = 1.0 - (1.0 - b) * (1.0 - vec3(1.0, 0.95, 0.86) * g);
			b *= 1.0 + dot(lean, vec2(0.35, -0.25)) * on;
		}
		b = mix(b, vec3(dot(b, vec3(0.3, 0.55, 0.15))) * 0.42, dim);
		o.rgb = mix(o.rgb * o.a, b, inside);
		o.a = mix(o.a, 1.0, inside);
		o.rgb = inside < 1.0 ? o.rgb / max(o.a, 0.001) : b;
	}
	COLOR = vec4(o.rgb, o.a * COLOR.a);
}
