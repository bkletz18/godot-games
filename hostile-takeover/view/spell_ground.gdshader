shader_type spatial;
// What the spells leave on the ground, one draw for all. Lies under the warnings of the creatures. Local metres, x along the spell.
// custom: kind, p (0..1 of its life), seed, r (metres)
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
#include "height.gdshaderinc"
varying flat vec4 cu;
varying flat vec4 co;
varying flat float size;

void vertex() {
	cu = INSTANCE_CUSTOM;
	co = COLOR;
	size = length(MODEL_MATRIX[0].xyz) * 0.5;
	VERTEX.y += land_h(VERTEX.xz);
	VERTEX += normalize(CAMERA_POSITION_WORLD - VERTEX) * 0.26;
}

float hash2(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.13); }
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return vn(p) * 0.6 + vn(p * 2.3 + 7.3) * 0.4; }

// Cells of broken ground: x how near the crack between two of them, y a number for the cell
vec2 cells(vec2 p) {
	vec2 i = floor(p);
	float d1 = 9.0;
	float d2 = 9.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
		vec2 c = i + vec2(float(x), float(y));
		vec2 at = c + vec2(hash2(c + 3.1), hash2(c + 17.7)) * 0.9;
		float d = distance(p, at);
		if (d < d1) { d2 = d1; d1 = d; id = hash2(c + 40.0); }
		else if (d < d2) d2 = d;
	}
	return vec2(d2 - d1, id);
}

float line_at(float x, float w) { return smoothstep(w, w * 0.4, abs(x)); }

void fragment() {
	int kind = int(cu.x + 0.5);
	float p = cu.y;
	float s = cu.z;
	float r = cu.w;
	vec2 l = (UV - 0.5) * 2.0 * size;
	l = (floor(l * 36.0) + 0.5) / 36.0;
	float d = length(l);
	float ang = atan(l.y, l.x);
	vec3 rgb = vec3(0.0);
	float a = 0.0;
	if (kind == 0) {                        // burnt ground that cools: char, and embers in the cracks
		float n = fbm(l * 1.6 + s * 20.0);
		float on = smoothstep(r, r * 0.55, d + (n - 0.5) * r * 0.8);
		vec2 c = cells(l * 1.5 + s * 30.0);
		float crack = smoothstep(0.13, 0.02, c.x);
		float heat = clamp(1.25 - p * 2.1 - d / r * 0.5, 0.0, 1.0);
		float beat = 0.75 + 0.25 * sin(TIME * 5.0 + c.y * 20.0);
		rgb = mix(co.rgb * vec3(0.8, 0.3, 0.25), mix(co.rgb, vec3(1.0, 0.9, 0.6), heat * 0.6), heat) * crack * on * heat * beat * 1.9;
		rgb += co.rgb * on * heat * heat * 0.22;
		float ray = smoothstep(0.52, 0.78, vn(vec2(ang * 8.0 + s * 30.0, d * 0.35)));      // earth thrown outwards in rays, and a hollow in the middle
		float thrown = ray * smoothstep(r * 1.30, r * 0.6, d) * step(0.42, vn(l * 6.0 + s * 9.0));
		float rim = smoothstep(0.16, 0.0, abs(d - r * 0.42 - (n - 0.5) * r * 0.25) / r);
		rgb += vec3(0.20, 0.17, 0.16) * rim * smoothstep(0.35, 0.75, vn(l * 5.0 + s * 3.0)) * (0.5 - 0.5 * l.y / max(d, 0.01)) * on;
		a = max(on * 0.80, thrown * 0.72) * (1.0 - smoothstep(0.7, 1.0, p));
	} else if (kind == 1) {                 // ice that creeps outwards. p: 0..0.12 spreads, from 0.8 on it breaks up
		vec2 c = cells(l * 1.35 + s * 30.0);
		float reach = r * smoothstep(0.0, 0.14, p + 0.02);
		float on = step(d + c.y * r * 0.28, reach) * step(smoothstep(0.76, 1.0, p), c.y + 0.02);
		float seam = smoothstep(0.10, 0.03, c.x);
		float vein = smoothstep(0.05, 0.0, abs(fract(c.y * 7.0 + l.x * (c.y - 0.5) * 1.7 + l.y * (0.8 - c.y)) - 0.5)) * 0.5;
		float front = on * smoothstep(0.5, 0.0, reach - d - c.y * r * 0.28) * (1.0 - smoothstep(0.1, 0.3, p));
		float gl = smoothstep(0.94, 1.0, sin(c.y * 40.0 + TIME * 1.7));
		float fern = smoothstep(0.10, 0.0, abs(fract(d * 2.6 + abs(fract(ang * 9.0 / 6.28318) - 0.5) * 3.2) - 0.5)) * smoothstep(0.1, 0.5, c.x) * 0.45;      // feathers of frost
		float white = smoothstep(0.55, 0.85, fbm(l * 3.4 + s * 8.0)) * 0.30;
		rgb = on * (co.rgb * (0.10 + 0.17 * c.y + vein * 0.5 + gl * 0.35 + fern) + vec3(0.8, 0.9, 1.0) * white + mix(co.rgb, vec3(1.0), 0.4) * seam * 0.62 + vec3(1.0) * front * 0.8);
		a = on * (0.42 + 0.25 * seam);
	} else if (kind == 2) {                 // the medic's ground: a heartbeat runs round a ring of thorns
		float grow = smoothstep(0.0, 0.10, p);
		float end = 1.0 - smoothstep(0.92, 1.0, p);
		float turn = ang / 6.28318 + 0.5;
		float run = fract(TIME * 0.55);
		float x = fract(turn * 3.0) - 0.5;
		float ecg = 0.32 * exp(-pow(x * 26.0, 2.0)) - 0.16 * exp(-pow((x - 0.07) * 30.0, 2.0)) - 0.10 * exp(-pow((x + 0.07) * 30.0, 2.0)) + 0.07 * exp(-pow((x - 0.22) * 14.0, 2.0));
		float beatline = line_at(d - r * 0.68 * grow - ecg * r * 0.42, 0.07);
		float lead = smoothstep(0.45, 0.0, fract(run - turn));
		float thorn = 0.11 + 0.16 * pow(abs(sin(ang * 9.0 + d * 2.0)), 6.0);
		float vine = step(abs(d - r * grow * (0.97 + 0.02 * sin(ang * 6.0))), thorn * 0.5);
		float disc = step(d, r * grow);
		vec2 g = abs(l);
		float cross_ = step(min(g.x, g.y), r * 0.075) * step(max(g.x, g.y), r * 0.25);
		float cin = step(min(g.x, g.y), r * 0.045) * step(max(g.x, g.y), r * 0.22);
		float puls = 0.5 + 0.5 * pow(0.5 + 0.5 * sin(TIME * 6.9), 4.0);
		rgb = co.rgb * (disc * (0.05 + 0.10 * smoothstep(0.2 * r, r, d)) + vine * 0.95 + beatline * (0.22 + 1.5 * lead) + (cross_ - cin * 0.7) * puls);
		rgb += vec3(1.0) * beatline * lead * lead * 0.5;
		a = disc * 0.30 + vine * 0.6;
		rgb *= end;
		a *= end;
	} else if (kind == 3) {                 // iron filings along the lines of a magnet
		float on = smoothstep(r, r * 0.82, d) * smoothstep(0.0, 0.08, p) * (1.0 - smoothstep(0.93, 1.0, p));
		float t = TIME * 1.1;
		vec2 m = mat2(vec2(cos(t), sin(t)), vec2(-sin(t), cos(t))) * l;
		vec2 h = vec2(r * 0.24, 0.0);
		float f = atan(m.y, m.x - h.x) - atan(m.y, m.x + h.x);
		float n = 7.0;
		float k = abs(fract(f / 6.28318 * n * 2.0) - 0.5);
		float ln_w = smoothstep(0.17, 0.06, k);
		float grain = step(0.42, hash2(floor(l * 9.0) + floor(TIME * 9.0)));
		float run = 0.5 + 0.5 * sin(d * 5.0 + TIME * 11.0);
		float rim = line_at(d - r * 0.97, 0.07) * step(0.3, fract(ang * 5.0 / 6.28318 * 4.0 + TIME * 0.7));
		rgb = (mix(vec3(0.75, 0.76, 0.78), co.rgb, 0.45 + 0.4 * run) * ln_w * (0.35 + 0.65 * grain) * (0.4 + 0.8 * run)) * on + co.rgb * rim * on;
		float hole = smoothstep(r * 0.34, r * 0.1, d);
		rgb *= 1.0 - hole * 0.7;
		a = on * (0.42 + 0.35 * hole);
	} else if (kind == 4) {                 // the court's seal: rings, a saw edge, rays and lines of print. p: drawn round by round
		float grow = smoothstep(0.0, 0.35, p);
		float t = ang + (1.0 - grow) * 2.4 + TIME * 0.18;
		float turn = fract(ang / 6.28318 + 0.75);
		float drawn = step(turn, grow * 1.02);
		float saw = r * (0.95 + 0.05 * abs(fract(t * 24.0 / 6.28318) - 0.5) * 2.0);
		float out_ = line_at(d - saw, 0.075) + line_at(d - r * 0.86, 0.045) + line_at(d - r * 0.60, 0.055);
		float word = step(r * 0.66, d) * step(d, r * 0.81) * step(0.35, hash2(vec2(floor(t * 46.0 / 6.28318 * 2.0), s))) * step(0.22, fract(t * 46.0 / 6.28318 * 2.0)) * step(0.25, fract((d / r - 0.66) * 14.0));
		float star = 0.0;
		for (int i = 0; i < 8; i++) {              // a star with eight points
			float b = float(i) * 0.7854 - TIME * 0.18;
			float b2 = b + 0.7854 * 3.0;
			vec2 u = vec2(cos(b), sin(b)) * r * 0.60;
			vec2 v = vec2(cos(b2), sin(b2)) * r * 0.60;
			vec2 w = v - u;
			float hh = clamp(dot(l - u, w) / dot(w, w), 0.0, 1.0);
			star += line_at(distance(l, u + w * hh), 0.05);
		}
		float k = (out_ + word * 0.75 + min(star, 1.0) * 0.55 * smoothstep(0.2, 0.5, p)) * drawn;
		rgb = co.rgb * k + co.rgb * step(d, r) * 0.05 * grow;
		a = step(d, r) * 0.42 * grow + k * 0.4;
	} else if (kind == 5) {                 // a price chart that falls, or climbs when the seed is over a half
		float on = step(d, r) * smoothstep(0.0, 0.08, p) * (1.0 - smoothstep(0.9, 1.0, p));
		vec2 g = l / r;
		float x = g.x * 7.0;
		float i = floor(x);
		float f = fract(x) - 0.5;
		float n = hash2(vec2(i + floor(TIME * 3.0), 4.0 + s)) - 0.5;
		float yy = g.y - (i + 0.5) / 7.0 * (s < 0.5 ? 0.62 : -0.62) + n * 0.22;
		float body = step(abs(f), 0.30) * step(abs(yy), 0.12 + 0.08 * hash2(vec2(i, 9.0)));
		float wick = step(abs(f), 0.07) * step(abs(yy), 0.30);
		float grid = max(line_at(fract(g.x * 4.0) - 0.5, 0.03), line_at(fract(g.y * 4.0) - 0.5, 0.03));
		float rim = line_at(d - r * 0.97, 0.08) + line_at(d - r * 0.90, 0.03);
		rgb = co.rgb * on * (max(body, wick) * 0.85 + grid * 0.13 + rim * 0.9 + 0.03);
		a = on * (0.34 + 0.4 * body);
	} else if (kind == 6) {                 // the ground is torn outwards: a front with torn rays behind it. p: life
		float front = r * (1.0 - pow(1.0 - p, 3.0));
		float n = vn(vec2(ang * 7.0 + s * 9.0, d * 0.8));
		float ray = smoothstep(0.42, 0.75, vn(vec2(ang * 11.0 + s * 30.0, 2.0)));
		float band = smoothstep(0.75, 0.0, abs(d - front + n * 0.5)) * (1.0 - p);
		float tail = step(d, front) * ray * smoothstep(front - r * 0.7, front, d) * (1.0 - p);
		float hard = line_at(d - front, 0.14) * (1.0 - p * p);
		rgb = co.rgb * (band * 0.45 + tail * 0.7) + mix(co.rgb, vec3(1.0), 0.7) * hard * 1.1;
		a = (tail * 0.5 + step(d, front) * 0.25) * (1.0 - p);
	} else if (kind == 7) {                 // bad air on the ground, and the tape round it
		float grow = smoothstep(0.0, 0.10, p) * (1.0 - smoothstep(0.92, 1.0, p));
		float n = fbm(l * 0.9 + vec2(TIME * 0.25, fbm(l * 0.7 - TIME * 0.2) * 2.0));
		float on = step(d, r) * grow;
		float tape = step(abs(d - r * 0.94), 0.17) * grow;
		float bars = step(0.5, fract(ang * 14.0 / 6.28318 * 2.0 + d * 1.2 - TIME * 0.25));
		float b = 9.0;
		float open_ = 0.0;
		for (int i = 0; i < 3; i++) {           // three horns
			float q = float(i) * 2.0944 - 1.5708;
			vec2 c = l - vec2(cos(q), sin(q)) * r * 0.21;
			float e = length(c);
			b = min(b, abs(e - r * 0.17));
			open_ = max(open_, step(length(l - vec2(cos(q), sin(q)) * r * 0.42), r * 0.09));
		}
		float sign_ = smoothstep(r * 0.05, r * 0.035, b) * (1.0 - open_) + line_at(d - r * 0.19, r * 0.025);
		rgb = co.rgb * (on * (0.05 + 0.30 * smoothstep(0.45, 0.8, n)) + tape * bars * 0.95 + min(sign_, 1.0) * on * (0.35 + 0.2 * sin(TIME * 5.0)));
		a = on * 0.38 + tape * 0.5;
	} else if (kind == 8) {                 // snow blown round in arms
		float on = smoothstep(r, r * 0.75, d) * smoothstep(0.0, 0.1, p) * (1.0 - smoothstep(0.9, 1.0, p));
		float t = ang * 3.0 / 6.28318 * 2.0 + d * 0.55 + TIME * 1.5;
		float arm = smoothstep(0.45, 0.95, vn(vec2(t * 2.0, d * 2.4)) * 0.6 + 0.5 * (0.5 + 0.5 * sin(t * 6.28318 * 0.5)));
		vec2 c = cells(l * 1.2 + s * 9.0);
		float seam = smoothstep(0.09, 0.03, c.x);
		float rim = line_at(d - r * 0.98, 0.08);
		rgb = co.rgb * on * (0.08 + seam * 0.26 + arm * 0.26) + vec3(0.9, 0.95, 1.0) * arm * arm * on * 0.14 + co.rgb * rim * 0.8 * step(0.01, on + 0.5);
		a = on * (0.42 + arm * 0.25);
		rgb *= smoothstep(0.0, 0.1, p) * (1.0 - smoothstep(0.9, 1.0, p));
	} else if (kind == 9) {                 // where it will land: a thin ring, and one that closes in on it. p: 1 = now
		float close_ = r * mix(1.75, 1.0, p);
		float tick = step(abs(fract(ang / 6.28318 * 4.0 + 0.5) - 0.5) * d, 0.022) * step(r * 0.88, d) * step(d, r * 1.10);
		float fine_ = line_at(d - r * 0.90, 0.030) * step(0.45, fract(ang * 36.0 / 6.28318)) * 0.7 + line_at(d - r * 0.62, 0.030) * step(0.5, fract(ang * 6.0 / 6.28318 + TIME * 0.5)) * 0.6;
		vec2 cr = abs(l);
		fine_ += step(min(cr.x, cr.y), 0.020) * step(max(cr.x, cr.y), r * 0.16) * 0.8;
		float k = line_at(d - r, 0.075) + line_at(d - close_, 0.10) * p + tick + fine_ * (0.35 + 0.65 * p);
		rgb = co.rgb * k + co.rgb * step(d, r) * p * p * 0.10;
		a = step(d, r) * (0.18 + 0.42 * p) + k * 0.4;
	} else if (kind == 10) {                // a field of current: arcs that crawl out from the middle
		float on = step(d, r) * smoothstep(0.0, 0.06, p) * (1.0 - smoothstep(0.94, 1.0, p));
		float beat = floor(TIME * 12.0);
		float n = ang * 5.0 / 6.28318 * 2.0 + (vn(vec2(d * 2.2, beat)) - 0.5) * 1.1 + beat * 0.37;
		float arc = smoothstep(0.07 / max(d, 0.4), 0.0, abs(fract(n) - 0.5) - 0.0) * step(0.55, hash2(vec2(floor(n), beat))) * smoothstep(r, 0.0, d);
		float dash = step(0.35, fract(ang * 18.0 / 6.28318 - TIME * 0.6));
		float rim = line_at(d - r * 0.98, 0.06) * dash + line_at(d - r * 0.93, 0.03);
		float puls = line_at(d - r * fract(TIME), 0.25) * (1.0 - fract(TIME)) * 0.4;
		rgb = co.rgb * on * (rim * 0.75 + arc * 1.2 + puls + 0.02);
		a = on * (0.16 + rim * 0.3);
	} else if (kind == 11) {                // a splash of ink
		float n = vn(vec2(ang * 3.5 + s * 40.0, s * 9.0)) * 0.6 + vn(vec2(ang * 9.0 + s * 11.0, 3.0)) * 0.4;
		float edge = r * (0.35 + 0.75 * n * n) * smoothstep(0.0, 0.12, p + 0.03);
		float on = step(d, edge);
		rgb = co.rgb * on * smoothstep(0.16, 0.0, edge - d) * (1.0 - p) * 0.9;
		a = on * 0.88 * (1.0 - smoothstep(0.6, 1.0, p));
	}
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	rgb = pow(max(rgb, vec3(0.0)), vec3(1.55));      // Forward+ mixes light, not screen colours: the same numbers come out paler there
	a = 1.0 - pow(1.0 - clamp(a, 0.0, 1.0), 1.5);
#endif
	ALBEDO = rgb * co.a;
	ALPHA = clamp(a, 0.0, 1.0) * co.a;
}
