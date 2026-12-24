shader_type spatial;
// Ground warnings, slashes and rings, one card each. Local metres: x runs along the attack.
// A mark on the ground follows the land at every point; one that hangs in the air (y above 0.5) stays flat, as high above the ground as its middle.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
#include "height.gdshaderinc"
uniform int shape = 0;       // 0 circle 1 arc 2 line 3 ring | 4 zone 5 shockwave 6 slash 7 guard arc 9 rectangle
                             // 10 thrust 11 lock ring 12 range circle 13 void well 14 landing target 15 held in place 16 cracked ground
                             // 17 a ring that fills from the far side round to p
                             // 18 a band between two rings, from r out to width: where something may stand. p: 0 you are in it, 1 too near, 2 too far
uniform float size = 1.0;    // metres from the middle of the card to its edge
uniform float r = 1.0;
uniform float half_a = 1.0;
uniform float width = 1.0;
uniform float p = 0.0;       // 0..1, 1 = lands now
uniform float q = -1.0;      // 0..1 while it is landing
uniform float fade = 1.0;
uniform vec3 col : source_color = vec3(1.0, 0.45, 0.08);
uniform bool red = false;
uniform bool travel = false; // shape 2: the hit runs along the line. shape 6: the cut goes the other way
uniform int style = 0;       // slash: 0 plain 1 thin double 2 broad 3 saw teeth 4 burning edge

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	VERTEX.y += land_h(o.y > 0.5 ? o.xz : VERTEX.xz);
	VERTEX += normalize(CAMERA_POSITION_WORLD - VERTEX) * 0.3;      // pulled towards the camera, so no bump swallows a warning
}

void fragment() {
	vec2 l = (UV - 0.5) * 2.0 * size;
	if (shape < 6) l = (floor(l * 40.0) + 0.5) / 40.0;
	float d = length(l);
	float ang = atan(l.y, l.x);
	vec3 rgb = vec3(0.0);
	float a = 0.0;
	if (shape < 4) {
		float in_d = r - d;
		float along = d / r;
		if (shape == 1 && half_a < 3.1) {
			float side = half_a - abs(ang);
			in_d = min(in_d, side > 1.5 ? d : sin(side) * d);
		}
		if (shape == 2) {
			in_d = min(min(l.x, r - l.x), width * 0.5 - abs(l.y));
			along = l.x / r;
		}
		float on = step(0.0, in_d);
		float rim = on * step(in_d, 0.10);
		float glow = (1.0 - on) * exp(max(in_d, -4.0) * 5.0) * 0.3;
		float full = on * step(along, p);
		float front = on * smoothstep(0.14, 0.0, abs(along - p) * r) * step(p, 0.99);
		float hatch = red ? step(0.5, fract((l.x + l.y) * 0.9 - TIME * 1.5)) : 0.0;
		float flash = smoothstep(0.86, 1.0, p);
		vec3 c = mix(col, vec3(1.0, 0.95, 0.85), flash * 0.35);
		float body = shape == 3 ? 0.45 : 1.0;
		a = on * 0.10 + (full * (0.30 + hatch * 0.22)) * body + rim * 0.8 + front * 0.6;
		if (q >= 0.0) {
			c = vec3(1.0, 0.93, 0.8);
			if (shape == 3) {
				float w = abs(d - r * q);
				a = smoothstep(0.9, 0.35, w) + on * 0.05 + rim * 0.4;
				c = mix(col * 1.2, c, smoothstep(0.35, 0.05, w));
				glow = 0.0;
			} else if (travel) {
				float band = on * smoothstep(1.4, 0.3, abs(l.x - r * q));
				a = band * 0.95 + on * 0.16 + rim * 0.5;
				c = mix(col, c, band);
			} else {
				a = on * 0.85 * (1.0 - q * 0.6);
			}
		}
		a = clamp(a, 0.0, 1.0);
		rgb = c * (a + glow) * 1.1;
		a *= 0.75;
	} else if (shape == 4) {
		float on = step(d, r);
		float rim = on * step(r - d, 0.12);
		float runes = on * step(abs(d - r * 0.8), 0.12) * step(0.5, fract((ang + TIME * 0.5) * 2.546));
		float inner = on * step(abs(d - r * 0.45), 0.05);
		float k = on * (0.10 + 0.14 * smoothstep(0.0, r, d)) * mix(0.12, 1.0, p) + rim * 0.8 + runes * 0.6 + inner * 0.4;      // p 0: the lair's circle, nearly lines only
		rgb = col * k * (0.85 + 0.15 * sin(TIME * 4.0));
		a = k * 0.25;
	} else if (shape == 5) {
		float w = mix(0.8, 0.12, p);
		rgb = col * smoothstep(w, 0.0, abs(d - r * p)) * (1.0 - p) * smoothstep(0.0, 0.3, p + 0.1);
	} else if (shape == 6) {
		if (travel) ang = -ang;
		float sweep = mix(-half_a - 0.1, half_a + 0.25, p);
		float reach = style == 2 ? 1.1 : 1.5;
		float tail = clamp((ang - (sweep - reach)) / reach, 0.0, 1.0) * step(ang, sweep) * step(-half_a, ang);
		float thick = mix(0.10, style == 1 ? 0.2 : (style == 2 ? 0.62 : 0.42), tail);
		float rr = r;
		if (style == 3) rr -= 0.22 * fract(ang * 7.0 + p * 5.0);
		float k = smoothstep(rr, rr - 0.08, d) * smoothstep(rr * (1.0 - thick), rr * (1.0 - thick * 0.3), d) * tail;
		if (style == 1) k += smoothstep(0.07, 0.0, abs(d - r * 0.72)) * tail * 0.8;
		if (style == 4) k *= 0.75 + 0.6 * step(0.45, fract(sin(dot(floor(vec2(ang * 14.0, d * 5.0)), vec2(12.99, 78.23))) * 43758.5));
		rgb = mix(col, vec3(1.0), smoothstep(0.6, 1.0, tail) * smoothstep(rr * 0.82, rr, d)) * k * 1.5;
		a = k * 0.35;
	} else if (shape == 7) {
		float k = step(abs(ang), half_a) * smoothstep(0.14, 0.02, abs(d - r)) * smoothstep(half_a, half_a * 0.6, abs(ang));
		rgb = mix(col, vec3(1.0), p) * k * (0.6 + 1.6 * p);
		a = k * 0.4;
	} else if (shape == 10) {
		float x = l.x / r;
		float tip = mix(0.25, 1.0, smoothstep(0.0, 0.45, p));
		float wide = width * 0.5 * smoothstep(0.0, 0.5, x) * smoothstep(tip, tip - 0.22, x);
		float k = step(0.0, x) * smoothstep(wide, wide * 0.2, abs(l.y)) * step(0.01, wide) * (1.0 - smoothstep(0.5, 1.0, p));
		float lines = step(0.0, x) * step(x, tip) * smoothstep(0.03, 0.0, abs(abs(l.y) - width * 0.6)) * (1.0 - p) * 0.7;
		rgb = mix(col, vec3(1.0), k * k) * (k + lines) * 1.6;
		a = k * 0.35;
	} else if (shape == 11) {
		float t = ang + TIME * 0.9;
		float seg = step(0.32, fract(t * 4.0 / 6.28318));
		float k = smoothstep(0.07, 0.03, abs(d - r)) * seg + smoothstep(0.04, 0.01, abs(d - r * 0.86)) * step(0.7, fract(-t * 8.0 / 6.28318)) * 0.7;
		rgb = col * k * 1.2;
		a = k * 0.6;
	} else if (shape == 12) {
		float k = smoothstep(0.09, 0.04, abs(d - r)) * step(0.4, fract(ang * r * 0.6)) + step(d, r) * 0.05 + smoothstep(1.6, 0.0, r - d) * step(d, r) * 0.10;
		rgb = col * k;
		a = k * 0.35;
	} else if (shape == 13) {
		float on = smoothstep(r, r * 0.8, d);
		float arm = 0.5 + 0.5 * sin(ang * 3.0 + d * 3.4 + TIME * 9.0);
		float hole = smoothstep(r * 0.34, r * 0.2, d);
		float rim = smoothstep(0.12, 0.0, abs(d - r * 0.3));
		rgb = col * (on * arm * arm * 0.7 + rim * 1.6) * (1.0 - hole);
		a = max(hole * 0.92, on * 0.45);
	} else if (shape == 14) {
		float k = smoothstep(0.10, 0.03, abs(d - r)) + smoothstep(0.16, 0.04, abs(d - r * (1.9 - 0.9 * p))) * p;
		k += step(abs(abs(ang) - 1.5708) * d, 0.06) * step(r * 0.55, d) * step(d, r * 1.12) + step(min(abs(ang), 3.14159 - abs(ang)) * d, 0.06) * step(r * 0.55, d) * step(d, r * 1.12);
		k += step(d, r) * (0.08 + 0.45 * smoothstep(1.0 - p, 1.0 - p * 0.2, 1.0 - d / r) * p);
		rgb = mix(col, vec3(1.0, 0.95, 0.8), p * 0.5) * k;
		a = k * 0.4;
	} else if (shape == 15) {
		float tri = 0.0;
		for (int i = 0; i < 2; i++) {
			float t = ang * (i == 0 ? 1.0 : -1.0) + TIME * 1.3;
			float c3 = cos(mod(t, 2.0944) - 1.0472);
			tri += smoothstep(0.08, 0.02, abs(d * c3 - r * 0.5));
		}
		float k = (tri * step(d, r) + smoothstep(0.09, 0.03, abs(d - r)) + smoothstep(0.06, 0.02, abs(d - r * 0.5)) * 0.6) * (0.75 + 0.25 * sin(TIME * 12.0));
		rgb = col * k * 1.1 + col * smoothstep(r, 0.0, d) * 0.12;
		a = k * 0.3;
	} else if (shape == 16) {
		float rays = r < 2.0 ? 2.2 : 4.0;
		float n = fract(sin(floor(ang * rays) * 12.99) * 43758.5);
		float wob = abs(fract(ang * rays + 0.13 * (floor(fract(sin(floor(d * 3.0) + n * 40.0) * 437.5) * 3.0) - 1.0)) - 0.5);
		float k = smoothstep(0.14, 0.02, wob * min(d, 1.2)) * step(d, r * (0.55 + 0.45 * n)) * step(0.1, d);
		rgb = col * k * (1.0 - p) * 1.4;
		a = (k * 0.7 + smoothstep(r, 0.0, d) * 0.4) * (1.0 - p);
	} else if (shape == 17) {
		float turn = fract(atan(l.x, -l.y) / 6.28318 + 1.0);
		float band = smoothstep(width * 0.5 + 0.05, width * 0.5, abs(d - r));
		float on = step(turn, p);
		float tip = on * smoothstep(0.03, 0.0, p - turn) * step(p, 0.995);
		rgb = mix(col * 0.28, mix(col, vec3(1.0), 0.25 + 0.6 * tip), on) * band * 1.25;
		a = band * (0.5 + 0.3 * on);
	} else if (shape == 18) {
		// the band stays in its own colour; what is wrong turns red: p = 1 too near (the inner ring and the ground inside it), 2 too far (the outer ring)
		vec3 no = vec3(1.0, 0.2, 0.18);
		float beat = 0.7 + 0.3 * sin(TIME * 6.0);
		float on = step(r, d) * step(d, width);
		float outer = smoothstep(0.34, 0.16, abs(d - width));
		float inner = r > 0.5 ? smoothstep(0.34, 0.16, abs(d - r)) : 0.0;
		float near = min(width - d, r > 0.5 ? d - r : 99.0);          // metres to the nearer edge, from inside
		float hem = on * smoothstep(3.0, 0.0, near) * 0.14;           // the band glows towards its edges, so you see which side is in
		float k = hem + on * 0.025;
		rgb = col * k;
		rgb += (p > 1.5 ? no * beat * 1.3 : col) * outer;
		rgb += (p > 0.5 && p < 1.5 ? no * beat * 1.3 : col) * inner;
		k += outer + inner;
		if (p > 0.5 && p < 1.5) {                                     // too near: the ground inside is struck through
			float bars = step(d, r) * step(0.62, fract((l.x + l.y) * 0.22)) * 0.10;
			rgb += no * bars;
			k += bars;
		} else if (p > 1.5) {                                         // too far: a red hem outside
			float out_hem = step(width, d) * smoothstep(5.0, 0.0, d - width) * 0.16;
			rgb += no * out_hem;
			k += out_hem;
		}
		a = k * 0.4;
	} else {
		vec2 e = vec2(r, width) * 0.5 - abs(l);
		float in_d = min(e.x, e.y);
		float on = step(0.0, in_d);
		float hatch = red ? step(0.5, fract((l.x + l.y) * 0.6)) : 0.4;
		float k = on * (0.04 + 0.08 * hatch) + on * step(in_d, 0.14) * 0.9;
		rgb = col * k;
		a = k * 0.5;
	}
	ALBEDO = rgb * fade;
	ALPHA = a * fade;
}
