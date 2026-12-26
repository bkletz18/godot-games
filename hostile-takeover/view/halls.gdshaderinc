#include "height.gdshaderinc"
// With HOLES defined it can give way to whoever stands behind it and has cut edges. That is dear: the card may not skip what is hidden behind something else, so what
// needs no holes is drawn by halls_solid.gdshader, which is the same without them.
// Floors, walls and things inside the ore depot (view/halls.gd): a black cathedral drawn in ink, lit through stained glass. Everything is worked out from the place in
// the world, so nothing needs a picture. The same windows() draws the glass in the wall, the light it throws on the floor and its reflection there.
// look: 0 plain, 1 the ballroom's marble, 2 planks, 3 flagstones, 4 a wall, 5 bookshelves, 6 metal plates, 7 a ribbed column, 8 the rock under a room, 9 a rose, 10 slates, 11 an oak door with iron on it, 12 a carpet, 13 a banner, 14 a cobweb, 15 something hot or alive in a basin.
// The building on the land uses it too, with outside set: then it stands on the ground at foot
uniform int look = 0;
uniform vec3 a : source_color = vec3(0.3);
uniform vec3 b : source_color = vec3(0.2);
uniform vec3 trim : source_color = vec3(0.8, 0.6, 0.25);
uniform vec3 tone : source_color = vec3(0.9, 0.2, 0.3);       // the colour of the room's glass
uniform vec3 tone2 : source_color = vec3(0.25, 0.35, 0.9);    // and the second one in it
uniform float glow = 0.0;
uniform vec4 room = vec4(0.0);         // its floor: x, z, width, depth
uniform float win[6];                  // where the windows of the wall behind have their middle
uniform int wins = 0;
uniform float side[6];                 // the same along the walls left and right
uniform int sides = 0;
uniform vec4 rug = vec4(0.0);          // a carpet: x, z, width, depth
uniform bool hang = false;             // hangs high up: gives way when it is in front of you on the screen
uniform float half_w = 2.0;            // half of a window's width in metres
uniform vec3 sigil = vec3(0.0);        // a circle drawn on the floor: x, z, how wide
uniform float brood = 0.0;             // how much of the floor the nest has grown over
uniform float petals = 0.0;            // how many lie about
uniform vec2 me = vec2(0.0);           // where you stand
uniform float sill = 1.3;              // metres from the floor to the glass
uniform bool outside = false;
uniform vec2 foot = vec2(0.0);
uniform bool drape = false;            // with outside: every point stands on the ground under it instead
uniform bool tall = false;             // gives way when you are behind it
uniform sampler2D grain : filter_linear, repeat_enable;
uniform float lit = 1.0;               // 0 = nobody has looked in yet
varying vec3 at;
varying vec3 out_;


float rnd(vec2 p) {
	p = fract(p * vec2(0.1031, 0.1030) + 0.13);
	p += dot(p, p.yx + 33.33);
	return fract((p.x + p.y) * p.x * 7.13);
}

float noise(vec2 p) {                 // one look into a table of random numbers (ViewHalls.grain), many times cheaper than working them out
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return textureLod(grain, (i + f + 0.5) / 256.0, 0.0).r;
}

float line(float x, float w) {         // 1 on the lines between whole numbers
	float d = abs(fract(x - 0.5) - 0.5);
	float s = fwidth(x) + 0.0001;
	return (1.0 - smoothstep(w, w + s, d)) * clamp(1.4 - s * 1.6, 0.0, 1.0);
}

vec3 hue(float h, float h2) {          // one piece of glass
	vec3 c = mix(tone, tone * 0.45, step(0.45, h));
	c = mix(c, tone2, step(0.74, h));
	c = mix(c, mix(tone, vec3(1.0), 0.65), step(0.91, h));
	return c * (0.75 + 0.5 * h2);
}

// A pointed window of four lights under a rose. u: from its foot, 1 = half its width. rgb the glass, a: 1 inside its frame
vec4 pane(vec2 u, float seed, float soft) {
	float s = soft + 0.012;
	float arch = u.y < 1.45 ? 1.0 - abs(u.x) : 2.0 - max(length(u - vec2(1.0, 1.45)), length(u - vec2(-1.0, 1.45)));
	arch = min(arch, u.y);
	float in_ = smoothstep(0.0, s, arch);
	if (in_ <= 0.0) return vec4(0.0);
	vec3 c = vec3(0.0);
	vec2 q = u - vec2(0.0, 2.02);
	float d = length(q);
	if (d < 0.74) {                    // the rose
		float ang = atan(q.y, q.x) / TAU * 10.0;
		float k = floor(ang + 0.5);
		float to = k / 10.0 * TAU;
		vec2 m = q - vec2(cos(to), sin(to)) * 0.53;
		float leaf = 0.15 - length(m);
		float spoke = min(0.09 * (d / 0.3) - abs(ang - k) * TAU / 10.0 * d + 0.03, min(d - 0.19, 0.37 - d));
		float heart = 0.15 - d;
		float g = max(max(smoothstep(0.0, s, leaf), smoothstep(0.0, s, spoke)), smoothstep(0.0, s, heart));
		vec2 id = vec2(k + (d > 0.39 ? 20.0 + 11.0 * floor(atan(m.y, m.x) * 0.95) : d < 0.17 ? 77.0 : 0.0), seed);
		c = hue(rnd(id), rnd(id + 3.0)) * g;
	} else if (u.y < 1.42 && u.y > 0.06) {
		float x = (u.x + 1.0) * 2.0;
		float n = floor(x);
		vec2 w = vec2(fract(x) - 0.5, u.y);
		float light_ = min(0.40 - abs(w.x), u.y < 1.12 ? 1.0 : 0.40 - length(vec2(w.x, (u.y - 1.12) * 1.45)));
		vec2 cell = vec2(w.x * 5.0, u.y * 9.0);
		vec2 id = floor(vec2(cell.x + cell.y, cell.y - cell.x) * 0.72);
		vec2 f = abs(fract(vec2(cell.x + cell.y, cell.y - cell.x) * 0.72) - 0.5);
		float disc = length(vec2(w.x * 0.5, fract(u.y * 2.6) / 2.6 - 0.19));
		vec2 key = disc < 0.13 ? vec2(floor(u.y * 2.6) + 50.0, n + floor(atan(w.x, fract(u.y * 2.6) - 0.5) * 0.8) * 7.0) : id + n * 13.0;
		float lead = smoothstep(0.5 - 0.09 - s, 0.5 - 0.09, max(f.x, f.y)) * step(0.13, disc);
		lead = max(lead, 1.0 - smoothstep(0.008, 0.008 + s, abs(disc - 0.13)));
		c = hue(rnd(key + seed), rnd(key + 5.0)) * smoothstep(0.0, s * 2.0, light_) * (1.0 - lead * 0.9);
	} else {                           // two small eyes beside the rose
		float e = 0.17 - length(vec2(abs(u.x) - 0.62, u.y - 1.42));
		c = tone2 * smoothstep(0.0, s, e);
	}
	return vec4(c * in_, in_);
}

vec4 windows(float x, float y, float soft) {
	for (int i = 0; i < wins; i++) {
		float d = (x - win[i]) / half_w;
		if (abs(d) < 1.0) return pane(vec2(d, (y - sill) / half_w), float(i) * 3.0 + floor(room.x), soft);
	}
	return vec4(0.0);
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (outside) VERTEX.y += land_h(drape ? at.xz : foot) / length(MODEL_MATRIX[1].xyz);
	out_ = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 c = a;
	float r = 0.75;
	float m = 0.0;
	vec3 e = vec3(0.0);
	vec2 p = at.xz;
	bool across = abs(out_.x) > 0.5;
	float along = across ? at.z : at.x;
	bool ground = !outside && at.y < 0.05 && (look >= 1 && look <= 3 || look == 6 || look == 12) && out_.y > 0.5;
#ifdef HOLES
	if (outside) {
		float near = 1.0 - smoothstep(4.0, 7.0, abs(at.x - me.x));
		float behind = at.z - me.y;
		if (behind > 0.0 && behind < 24.0 && at.y > 0.5 && rnd(floor(FRAGCOORD.xy)) < near * 0.85) discard;
	} else if (hang) {
		vec2 off = vec2(at.x - me.x, at.z - at.y + 1.0 - me.y);
		if (rnd(floor(FRAGCOORD.xy)) < 0.9 - 0.9 * smoothstep(2.5, 5.0, length(off))) discard;
	} else if (tall && at.y > 0.6) {          // nobody is hidden behind a wall or a column
		if (look == 4 && !across && me.y < at.z - 0.5 && abs(at.x - me.x) < 60.0) discard;
		float near = 1.0 - smoothstep(1.4, 2.6, abs(at.x - me.x));
		float behind = at.z - me.y;
		if (look != 4 && behind > 0.0 && behind < 6.0 && rnd(floor(FRAGCOORD.xy)) < near * 0.8) discard;
	}
#endif
	if (look == 1) {
		vec2 d = p - room.xy - room.zw * 0.5;
		float far = length(d);
		float turn = atan(d.y, d.x) / TAU;
		vec2 id;
		float joint;
		if (far < 13.0) {              // a rose window of stone in the middle, sixteen parts to a ring
			float n = far < 3.4 ? 8.0 : far < 10.2 ? 16.0 : 32.0;
			float ring_ = far < 3.4 ? 0.0 : far < 6.8 ? 1.0 : far < 10.2 ? 2.0 : 3.0;
			float w = turn * n + 0.5 * mod(ring_, 2.0);
			id = vec2(floor(w) + n * step(w, -0.0), ring_ + 40.0);
			joint = (1.0 - smoothstep(0.02, 0.05, abs(fract(w - 0.5) - 0.5) * TAU / n * far));
		} else {                       // and long slabs around it
			float row = floor(p.y / 2.0);
			float x = p.x / 5.0 + 0.37 * row + rnd(vec2(row, 5.0)) * 0.3;
			id = vec2(floor(x), row);
			joint = max(line(x, 0.005), line(p.y / 2.0, 0.011));
		}
		c = mix(b, a, 0.25 + 0.5 * rnd(id));
		float bend = noise(p * 0.35 + rnd(id) * 30.0) * 3.0;      // veins, each slab its own way
		float vein = 1.0 - smoothstep(0.0, 0.05, abs(noise(p * 0.8 + bend) - 0.5));
		vein += 0.5 * (1.0 - smoothstep(0.0, 0.03, abs(noise(p * 2.1 + bend) - 0.5)));
		c += mix(vec3(0.05, 0.045, 0.06), tone * 0.10, 0.4) * vein;
		c *= 1.0 - 0.7 * joint;
		float ang = turn * TAU;
		float gold = 0.0;
		vec4 rings = vec4(3.4, 6.8, 10.2, 12.8);
		for (int i = 0; i < 4; i++) gold = max(gold, 1.0 - smoothstep(0.05, 0.10, abs(far - rings[i])));
		gold = max(gold, 1.0 - smoothstep(0.10, 0.15, abs(far - 13.15)));
		float w8 = (fract(turn * 16.0) - 0.5) / 16.0 * TAU;       // a round pane in every part, petals inside them
		vec2 q = vec2(far - 8.5, w8 * far);
		gold = max(gold, 1.0 - smoothstep(0.04, 0.09, abs(length(q) - 1.25)));
		gold = max(gold, 1.0 - smoothstep(0.03, 0.07, abs(length(q) - 0.45 - 0.35 * abs(sin(atan(q.y, q.x) * 2.0)))));
		gold = max(gold, 1.0 - smoothstep(0.05, 0.10, abs(far - 3.4 - 3.2 * abs(sin(ang * 8.0)))) * step(3.4, far));
		float star = far - 0.5 - 2.6 * pow(abs(cos(ang * 2.0)), 7.0) - 1.5 * pow(abs(sin(ang * 2.0)), 9.0);
		gold = max(gold, 1.0 - smoothstep(0.04, 0.09, abs(star)));
		c = mix(c, tone * 0.16, (1.0 - smoothstep(-0.05, 0.0, star)) * 0.8);
		c = mix(c, tone * 0.10, (1.0 - smoothstep(1.2, 1.25, length(q))) * 0.6);
		vec2 rim = room.zw * 0.5 - abs(d);
		float edge = min(rim.x, rim.y);
		gold = max(gold, 1.0 - smoothstep(0.05, 0.10, abs(edge - 2.6)));
		gold = max(gold, 1.0 - smoothstep(0.05, 0.10, abs(edge - 3.3)));
		gold = max(gold, (1.0 - smoothstep(0.03, 0.07, abs(edge - 2.95 - 0.22 * sin((rim.x < rim.y ? p.y : p.x) * 3.0)))));
		c = mix(c, trim * 0.6, gold * 0.85);
		r = 0.2;
	} else if (look == 2) {
		float row = floor(p.y / 0.5);
		float x = p.x / 3.0 + rnd(vec2(row, 3.0)) * 7.0;
		c = mix(a, b, rnd(vec2(row, floor(x))));
		c *= 1.0 - 0.7 * max(line(p.y / 0.5, 0.03), line(x, 0.006));
		c *= 1.0 - 0.3 * line(p.y / 0.1 + noise(p * vec2(0.8, 5.0)) * 1.5, 0.1);
		r = 0.4;
	} else if (look == 3) {
		vec2 w = p + 0.10 * vec2(noise(p * 1.3), noise(p * 1.3 + 9.0));
		float row = floor(w.y / 1.5);
		float x = w.x / 2.0 + 0.5 * mod(row, 2.0);
		vec2 q = vec2(floor(x), row);
		c = mix(a, b, rnd(q));
		float crack = (1.0 - smoothstep(0.0, 0.03, abs(noise(p * 0.9) - 0.5))) * step(0.7, noise(p * 0.21 + 4.0));
		c *= 1.0 - 0.75 * max(max(line(x, 0.014), line(w.y / 1.5, 0.016)), crack);
		r = 0.35;
	} else if (look == 4) {
		if (out_.y > 0.5) {
			c = b * 0.6;
		} else {                       // coursed stone, ribs, and a row of blind arches along the foot
			float row = floor(at.y / 0.55);
			float x = along / 1.3 + 0.5 * mod(row, 2.0) + rnd(vec2(row, 1.0)) * 0.3;
			c = mix(a, b, rnd(vec2(floor(x), row)) * 0.8);
			c *= 1.0 - 0.6 * max(line(x, 0.012), line(at.y / 0.55, 0.03));
			if (at.y < sill - 0.1) {
				vec2 n = vec2(abs(fract(along) - 0.5), at.y);
				float arch = n.y < 0.6 ? 0.36 - n.x : 0.72 - length(vec2(n.x + 0.36, n.y - 0.6));
				c = mix(b * 1.3, b * 0.25, smoothstep(0.0, 0.04, arch));
			}
			float band = max(1.0 - smoothstep(0.05, 0.09, abs(at.y - sill + 0.06)), 1.0 - smoothstep(0.08, 0.13, abs(at.y - 7.6)));
			c = mix(c, a * 1.7, band);
			if (across) {              // darker glass left and right: no light falls through it
				for (int i = 0; i < sides; i++) {
					vec2 u = vec2(at.z - side[i], at.y - sill) / 1.7;
					if (abs(u.x) > 1.25) continue;
					vec4 g = pane(u, float(i) * 5.0 + 2.0, 0.0);
					c = mix(c, vec3(0.012), g.a);
					e += g.rgb * g.a * 0.6;
					float arch = u.y < 1.45 ? abs(u.x) - 1.0 : max(length(u - vec2(1.0, 1.45)), length(u - vec2(-1.0, 1.45))) - 2.0;
					if (arch > 0.0 && arch < 0.2 && u.y > -0.05) c = mix(a * 1.8, b * 0.3, step(0.5, fract(arch * 15.0)));
				}
			} else {
				vec4 g = windows(at.x, at.y, 0.0);
				c = mix(c, vec3(0.012), g.a);
				e += g.rgb * g.a * 1.5;
				for (int i = 0; i < wins; i++) {      // its stone frame
					vec2 u = vec2(at.x - win[i], at.y - sill) / half_w;
					float arch = u.y < 1.45 ? abs(u.x) - 1.0 : max(length(u - vec2(1.0, 1.45)), length(u - vec2(-1.0, 1.45))) - 2.0;
					if (arch > 0.0 && arch < 0.2 && u.y > -0.05) {
						c = mix(a * 1.8, b * 0.3, step(0.5, fract(arch * 15.0)));
						e += tone * 0.10 * (1.0 - arch * 5.0);
					}
				}
			}
			c *= 0.45 + 0.55 * smoothstep(0.0, 1.6, at.y);
		}
	} else if (look == 5) {
		c = b;
		if (abs(out_.y) < 0.5) {
			float shelf = line(at.y / 0.62, 0.06);
			vec2 q = vec2(floor(along / 0.16), floor(at.y / 0.62));
			vec3 book = mix(vec3(0.20, 0.05, 0.05), vec3(0.05, 0.11, 0.09), rnd(q));
			book = mix(book, trim * 0.5, step(0.86, rnd(q + 9.0)));
			c = mix(book * (0.7 + 0.5 * rnd(q + 4.0)), a, shelf);
			c *= 1.0 - 0.6 * line(along / 0.16, 0.08);
		}
	} else if (look == 6) {
		vec2 w = abs(out_.y) > 0.5 ? p : vec2(along, at.y);
		c = mix(a, b, rnd(floor(w)));
		c *= 1.0 - 0.6 * max(line(w.x, 0.02), line(w.y, 0.02));
		m = 0.4;
		r = 0.4;
	} else if (look == 7) {
		vec2 k = at.xz - floor(at.xz / 2.0) * 2.0 - 1.0;      // columns stand in the middle of a cell
		float ribs = abs(fract(atan(k.y, k.x) / TAU * 12.0) - 0.5) * 2.0;
		c = mix(b * 0.35, a * 1.25, smoothstep(0.25, 0.85, ribs));
		r = 0.5;
	} else if (look == 8) {
		float jag = -1.6 - 3.0 * noise(vec2(along * 0.45, 2.0)) - 1.4 * noise(vec2(along * 1.7, 7.0));
#ifdef HOLES
		if (at.y < jag) discard;
#endif
		c = mix(a, b, noise(vec2(along, at.y) * 1.4));
		c *= 1.0 - 0.6 * (1.0 - smoothstep(0.0, 0.07, abs(noise(vec2(along, at.y * 1.6) * 0.9) - 0.5)));
		c *= smoothstep(jag, 0.0, at.y);
	} else if (look == 9) {
		c = a * mix(0.22, 1.15, UV.y);
		r = 0.8;
	} else if (look == 11) {
		vec2 w = UV * 2.0 - 1.0;       // -1..1 over the whole door, y up
		vec2 u = vec2(w.x, w.y * -1.0);
		c = mix(a, b, rnd(vec2(floor(u.x * 6.0), 1.0)));
		c *= 1.0 - 0.75 * line(u.x * 6.0, 0.06);
		float iron = max(1.0 - smoothstep(0.05, 0.07, abs(abs(u.y) - 0.55)), 1.0 - smoothstep(0.012, 0.022, abs(u.x)));
		float curl = abs(length(vec2(abs(u.x) - 0.45, (abs(u.y) - 0.55) * 1.3)) - 0.24);
		iron = max(iron, 1.0 - smoothstep(0.02, 0.035, curl));
		iron = max(iron, step(0.93, max(abs(u.x), abs(u.y))));
		c = mix(c, vec3(0.16, 0.155, 0.19), iron);
		m = iron * 0.4;
		float ang = atan(u.y, u.x);
		float star = length(u * vec2(1.0, 0.9)) - 0.07 - 0.22 * pow(abs(cos(ang * 2.0)), 9.0);
		if (abs(out_.y) > 0.5) star = 1.0;
		e += tone * (1.0 - smoothstep(0.0, 0.015, star)) * 1.3;
		e += tone * 0.25 * (1.0 - smoothstep(0.0, 0.12, abs(star)));
	} else if (look == 12) {
		vec2 d = rug.zw * 0.5 - abs(p - rug.xy - rug.zw * 0.5);
		float rim = min(d.x, d.y);
		c = a * (0.8 + 0.2 * noise(p * 9.0));
		vec2 q = (p - rug.xy - rug.zw * 0.5) / 1.6;      // a flower in every square of the middle
		vec2 f = fract(q + 0.5) - 0.5;
		float bloom = length(f) - 0.2 - 0.1 * cos(atan(f.y, f.x) * 8.0);
		float net = abs(abs(f.x) + abs(f.y) - 0.5);
		if (rim > 0.75) c = mix(c, b, max(1.0 - smoothstep(0.0, 0.03, abs(bloom)), 1.0 - smoothstep(0.015, 0.035, net)));
		else {
			c = mix(c, b * 0.45, step(0.28, rim) * step(rim, 0.62));
			c = mix(c, trim * 0.7, max(1.0 - smoothstep(0.02, 0.05, abs(rim - 0.28)), 1.0 - smoothstep(0.02, 0.05, abs(rim - 0.64))));
			float wave = abs(rim - 0.45 - 0.09 * sin((d.x < d.y ? p.y : p.x) * 5.0));
			c = mix(c, trim * 0.7, 1.0 - smoothstep(0.012, 0.035, wave));
		}
#ifdef HOLES
		if (rim < 0.12 && fract((d.x < d.y ? p.y : p.x) * 7.0) > 0.6) discard;      // its fringe
#endif
		r = 0.95;
	} else if (look == 13) {
		vec2 u = vec2(UV.x * 2.0 - 1.0, UV.y);       // y down from the pole
#ifdef HOLES
		if (u.y > 0.86 + 0.14 * (1.0 - abs(abs(u.x) - 0.5) * 2.0)) discard;
#endif
		float fold = 0.72 + 0.28 * sin(u.x * 9.0 + u.y * 2.0);
		c = a * fold;
		c = mix(c, trim, step(0.86, abs(u.x)) * step(abs(u.x), 0.93) * fold);
		vec2 v = vec2(u.x, (u.y - 0.42) * 3.0);
		float far = length(v);
		float bloom = far - 0.28 - 0.2 * abs(cos(atan(v.y, v.x) * 3.0));
		c = mix(c, trim * 1.3, max(1.0 - smoothstep(0.02, 0.06, abs(far - 0.62)), 1.0 - smoothstep(0.02, 0.06, abs(bloom))));
		c = mix(c, trim * 1.3, 1.0 - smoothstep(0.08, 0.12, far));
		e += a * 0.12 * fold;
		r = 0.95;
	} else if (look == 15) {
		vec2 w = at.xz * 1.3 + vec2(0.0, at.y * 3.0 + TIME * 0.25);
		float swirl = noise(w + 1.6 * vec2(noise(w * 0.8 + TIME * 0.2), noise(w * 0.8 - TIME * 0.17)));
		c = mix(b, a, smoothstep(0.35, 0.6, swirl));
		float skin = 1.0 - smoothstep(0.0, 0.05, abs(swirl - 0.5));
		e += a * (0.35 * smoothstep(0.35, 0.65, swirl) + 0.9 * skin);
		r = 0.15;
	} else if (look == 14) {
		float far = length(UV);                      // from the corner it hangs in
		float ang = atan(UV.y, UV.x) / (TAU * 0.25);
		float spoke = abs(fract(ang * 5.0 + 0.5) - 0.5) * far * 0.3;
		float sag = 0.10 * abs(sin(ang * PI * 5.0));
		float ring = abs(fract((far + sag * far) * 8.0) - 0.5) / 8.0;
#ifdef HOLES
		if (far > 0.96 - sag || min(spoke, ring) > 0.006) discard;
#endif
		c = vec3(0.45, 0.43, 0.5);
		e += tone * 0.10;
	} else if (look == 10) {
		vec2 w = vec2(at.x, at.y * 1.4);
		if (abs(out_.x) > 0.5) w.x = at.z;
		float row = floor(w.y / 0.45);
		float x = w.x / 0.7 + 0.5 * mod(row, 2.0);
		c = mix(a, b, rnd(vec2(floor(x), row)));
		c *= 1.0 - 0.6 * max(line(x, 0.03), line(w.y / 0.45, 0.06));
	}
	if (ground && look != 12) {        // years of feet, water and worse
		float worn = noise(p * 0.28 + 31.0) * 0.6 + noise(p * 1.1) * 0.4;
		c *= mix(0.62, 1.12, smoothstep(0.3, 0.7, worn));
		float split = abs(noise(p * 0.33 + 0.7 * noise(p * 1.7)) - 0.5);      // long cracks, something glows deep in them
		float open_ = step(0.60, noise(p * 0.11 + 50.0));
		c *= 1.0 - 0.9 * (1.0 - smoothstep(0.006, 0.016, split)) * open_;
		e += tone * 0.55 * (1.0 - smoothstep(0.0, 0.007, split)) * open_;
		float stain = smoothstep(0.70, 0.74, noise(p * 0.55 + 80.0) * 0.8 + noise(p * 3.0) * 0.2);
		c = mix(c, vec3(0.05, 0.008, 0.014), stain * 0.75);
		r = mix(r, 0.18, stain);
		if (sigil.z > 0.0) {           // circles somebody has drawn, still warm
			vec2 q = (p - sigil.xy) / sigil.z;
			float far = length(q);
			if (far < 1.1) {
				float turn = atan(q.y, q.x) + TIME * 0.05;
				float l = min(abs(far - 1.0), abs(far - 0.86));
				l = min(l, abs(far - 0.34));
				for (int i = 0; i < 2; i++) {      // two triangles make the star
					float s = 1e6;
					for (int k = 0; k < 3; k++) {
						float g = TAU / 3.0 * float(k) + (i == 0 ? 0.0 : PI / 3.0) + TIME * 0.05;
						s = min(s, 0.43 - dot(q, vec2(cos(g), sin(g))));
					}
					l = min(l, abs(s));
				}
				float rune = step(0.88, far) * step(far, 0.98) * step(0.45, rnd(vec2(floor(turn * 14.0), floor(far * 60.0))));
				float mark = max(1.0 - smoothstep(0.008, 0.02, l), rune * 0.6);
				e += tone * mark * (0.55 + 0.2 * sin(TIME * 1.4));
				c *= 1.0 - 0.6 * mark;
			}
		}
	}
	if (ground) {
		float deep = at.z - room.y;    // from the wall with the windows
		if (deep > 0.0 && wins > 0) {
			// the light it lets in lies on the floor, drawn out and a little to the side
			float h = sill + (deep - 2.2) / 1.75;
			vec4 g = windows(at.x - (deep - 1.0) * 0.34, h, 0.03);
			float fade = smoothstep(18.0, 6.0, deep);
			vec3 throw_ = mix(g.rgb, tone * dot(g.rgb, vec3(0.5)), 0.55);
			e += throw_ * fade * (look == 12 ? 0.3 : 0.5);
			// and the wet stone mirrors the window itself
			vec3 way = reflect(normalize(at - CAMERA_POSITION_WORLD), vec3(0.0, 1.0, 0.0));
			if (way.z < -0.05 && look != 12) {
				float t = (room.y - at.z) / way.z;
				float wave = (noise(p * vec2(2.2, 0.8)) - 0.5) * 0.35;
				vec4 g2 = windows(at.x + way.x * t + wave, way.y * t, 0.05);
				e += g2.rgb * 0.36 * smoothstep(0.75, 0.3, noise(p * 0.35 + 3.0));
			}
		}
		if (brood > 0.0) {
			float skin = noise(p * 0.22 + 11.0) * 0.75 + noise(p * 0.9) * 0.25;
			float on = smoothstep(1.0 - brood, 1.04 - brood, skin);
			float vein = 1.0 - smoothstep(0.0, 0.05, abs(noise(p * 0.9 + noise(p * 0.5) * 2.0) - 0.5));
			vec3 flesh = mix(vec3(0.05, 0.02, 0.07), vec3(0.14, 0.05, 0.17), noise(p * 2.6));
			c = mix(c, flesh, on);
			e = mix(e, e * 0.6 + tone * 0.35 * vein * (0.7 + 0.3 * sin(TIME * 1.6 + p.x * 0.3)), on);
			float lip = 1.0 - smoothstep(0.0, 0.03, abs(skin - 1.02 + brood));
			c = mix(c, vec3(0.02, 0.01, 0.03), lip);
			r = mix(r, 0.25, on);
		}
		if (petals > 0.0) {
			vec2 q = p / 0.42;
			vec2 id = floor(q);
			vec2 f = fract(q) - 0.5 - (vec2(rnd(id), rnd(id + 5.0)) - 0.5) * 0.5;
			float turn = rnd(id + 2.0) * TAU;
			f = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * f;
			vec2 rim = min(p - room.xy, room.xy + room.zw - p);
			float many = petals * smoothstep(0.35, 0.75, noise(p * 0.3)) * (0.35 + 1.4 * smoothstep(5.0, 0.0, min(rim.x, rim.y)));
			if (rnd(id + 8.0) < many) {
				float leaf = 1.0 - smoothstep(0.75, 1.0, length(f / vec2(0.26, 0.17)));
				c = mix(c, tone * (0.45 + 0.5 * rnd(id + 1.0)), leaf);
				e += tone * 0.05 * leaf;
				r = mix(r, 0.8, leaf);
			}
		}
	}
	if (look == 0 || look == 7) {      // an edge of coloured light on what stands in the dark
		float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
		e += tone * rim * 0.45 * smoothstep(-0.2, 0.6, -out_.z + 0.3);
	}
	c *= 0.93 + 0.14 * rnd(floor(FRAGCOORD.xy));      // the grain of the paper
	ALBEDO = c * lit;
	ROUGHNESS = r;
	METALLIC = m * lit;
	SPECULAR = 0.35 * lit;
	EMISSION = (e + c * glow) * lit;
}

// Ink: where the light is weak it is drawn as strokes instead of a soft shade
void light() {
	float l = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	vec2 w = abs(out_.y) > 0.5 ? at.xz : vec2(at.x + at.z, at.y);
	float stroke = abs(fract((w.x * 0.6 + w.y) * 3.2) - 0.5) * 2.0;
	float ink = smoothstep(stroke * 0.5 - 0.12, stroke * 0.5 + 0.12, l * 1.6);
	DIFFUSE_LIGHT += LIGHT_COLOR * l * mix(0.55, 1.1, ink) / PI;
	vec3 h = normalize(LIGHT + VIEW);
	SPECULAR_LIGHT += LIGHT_COLOR * pow(clamp(dot(NORMAL, h), 0.0, 1.0), mix(90.0, 12.0, ROUGHNESS)) * ATTENUATION * SPECULAR_AMOUNT * (1.0 - ROUGHNESS) * 0.5;
}
