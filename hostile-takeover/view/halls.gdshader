shader_type spatial;
// Floors and walls inside the ore depot (view/halls.gd). Patterns are drawn from the place in the world, so nothing needs a picture.
// look: 0 plain, 1 the ballroom's floor with moonlight through its glass roof, 2 planks, 3 tiles, 4 a panelled wall, 5 bookshelves, 6 metal plates, 7 marble
uniform int look = 0;
uniform vec3 a : source_color = vec3(0.3);
uniform vec3 b : source_color = vec3(0.2);
uniform vec3 trim : source_color = vec3(0.8, 0.6, 0.25);
uniform float shine = 0.3;
uniform float glow = 0.0;
uniform vec4 mid = vec4(0.0);          // the middle of the ballroom and half its size
uniform float lit = 1.0;      // 0 = nobody has looked in yet
varying vec3 at;
varying vec3 out_;

float rnd(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float line(float x, float w) {         // 1 on the lines between whole numbers
	float d = abs(fract(x - 0.5) - 0.5);
	float s = fwidth(x) + 0.0001;
	return 1.0 - smoothstep(w, w + s, d);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_ = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 c = a;
	float r = 0.75;
	float m = 0.0;
	vec3 e = vec3(0.0);
	vec2 p = at.xz;
	float along = abs(out_.x) > 0.5 ? at.z : at.x;
	if (look == 1) {
		vec2 q = floor(p / 2.0);
		c = mix(a, b, mod(q.x + q.y, 2.0));
		c *= 0.9 + 0.2 * rnd(q);
		vec2 d = p - mid.xy;
		float far = length(d);
		float ring = max(1.0 - smoothstep(0.18, 0.26, abs(far - 11.0)), 1.0 - smoothstep(0.1, 0.18, abs(far - 10.2)));
		float star = cos(atan(d.y, d.x) * 8.0) * 2.2 + 6.4;
		ring = max(ring, 1.0 - smoothstep(0.1, 0.2, abs(far - star)));
		vec2 rim = mid.zw - abs(d);
		ring = max(ring, 1.0 - smoothstep(0.16, 0.24, abs(min(rim.x, rim.y) - 1.6)));
		c = mix(c, trim, ring * 0.9);
		r = mix(0.22, 0.35, ring);
		m = ring * 0.7;
		vec2 g = (d + vec2(d.y * 0.25, 0.0)) / vec2(5.0, 6.5);
		float pane = (1.0 - line(g.x, 0.035)) * (1.0 - line(g.y, 0.03));
		float inside_ = smoothstep(0.0, 3.0, min(rim.x - 3.0, rim.y - 2.0));
		e = vec3(0.10, 0.15, 0.26) * pane * inside_ * 0.42;
	} else if (look == 2) {
		float row = floor(p.y / 0.5);
		float x = p.x / 3.0 + rnd(vec2(row, 3.0)) * 7.0;
		c = mix(a, b, rnd(vec2(row, floor(x))));
		c *= 1.0 - 0.55 * max(line(p.y / 0.5, 0.03), line(x, 0.006));
		r = 0.55;
	} else if (look == 3) {
		vec2 q = floor(p / 2.0);
		c = mix(a, b, rnd(q) * 0.6 + 0.4 * mod(q.x + q.y, 2.0));
		c *= 1.0 - 0.5 * max(line(p.x / 2.0, 0.014), line(p.y / 2.0, 0.014));
		r = 0.6;
	} else if (look == 4) {
		if (out_.y > 0.5) {
			c = trim * 0.35;
			m = 0.6;
			r = 0.4;
		} else {
			float low = step(at.y, 1.15);
			c = mix(a, b, low);
			float panel = line(along / 2.0, 0.05);
			c = mix(c, c * 1.5, panel * (1.0 - low));
			c *= 1.0 - 0.35 * low * line(along, 0.04);
			float gold = max(1.0 - smoothstep(0.05, 0.07, abs(at.y - 1.18)), 1.0 - smoothstep(0.06, 0.08, abs(at.y - 3.2)));
			c = mix(c, trim, gold);
			m = gold * 0.7;
			r = 0.6 - 0.25 * gold;
			c *= 0.55 + 0.45 * smoothstep(0.0, 1.4, at.y);
		}
	} else if (look == 5) {
		c = b;
		if (abs(out_.y) < 0.5) {
			float shelf = line(at.y / 0.62, 0.06);
			vec2 q = vec2(floor(along / 0.16), floor(at.y / 0.62));
			vec3 book = mix(vec3(0.32, 0.08, 0.07), vec3(0.08, 0.16, 0.2), rnd(q));
			book = mix(book, trim * 0.7, step(0.82, rnd(q + 9.0)));
			c = mix(book * (0.7 + 0.5 * rnd(q + 4.0)), a, shelf);
			c *= 1.0 - 0.6 * line(along / 0.16, 0.08);
		}
	} else if (look == 6) {
		vec2 w = abs(out_.y) > 0.5 ? p : vec2(along, at.y);
		c = mix(a, b, rnd(floor(w)));
		c *= 1.0 - 0.5 * max(line(w.x, 0.02), line(w.y, 0.02));
		m = 0.5;
		r = 0.45;
	} else if (look == 7) {
		float v = sin(at.x * 3.0 + at.y * 2.0 + sin(at.z * 4.0 + at.y * 3.0) * 1.5);
		c = mix(a, b, smoothstep(0.7, 1.0, v) * 0.6);
		r = 0.25;
	}
	ALBEDO = c * lit;
	ROUGHNESS = r;
	METALLIC = m * lit;
	SPECULAR = shine * lit;
	EMISSION = (e + c * glow) * lit;
}
