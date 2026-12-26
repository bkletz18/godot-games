shader_type spatial;
// The spells' fire, smoke, lightning and light, one draw for all of them. Cards like those of air.gdshader: kinds under 20 stand upright, the rest run from a to b.
// custom: kind, p (0..1 its life, or its strength), seed, extra
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform, fog_disabled;
#include "height.gdshaderinc"
uniform float stretch = 1.555;
varying flat vec4 cu;
varying flat vec4 co;
varying flat float ln;

void vertex() {
	cu = INSTANCE_CUSTOM;
	co = COLOR;
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 x = MODEL_MATRIX[0].xyz;
	vec3 y = MODEL_MATRIX[1].xyz;
	vec2 q = UV - 0.5;
	vec3 vp;
	ln = length(x);
	if (cu.x < 19.5) {
		vec3 at = o;
		at.y = at.y * stretch + land_h(o.xz);
		vp = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
		vp.xy += vec2(q.x * ln, -q.y * length(y) * 1.12);
	} else if (cu.x > 29.5) {               // a wall: stands on the line from a to b
		vec3 at = o + x * q.x;
		at.y = (at.y - y.y * (q.y - 0.5)) * stretch + land_h(at.xz);
		if (cu.x < 30.5) at.x -= (1.0 - UV.y) * y.y * 0.55 * abs(x.z) / max(ln, 0.01);      // one that runs away from the camera leans, or it would be a line
		vp = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	} else {
		vec3 a = o - x * 0.5;
		vec3 b = o + x * 0.5;
		a.y = a.y * stretch + land_h(a.xz);
		b.y = b.y * stretch + land_h(b.xz);
		vec3 va = (VIEW_MATRIX * vec4(a, 1.0)).xyz;
		vec3 vb = (VIEW_MATRIX * vec4(b, 1.0)).xyz;
		vec2 dir = vb.xy - va.xy;
		dir = length(dir) > 0.001 ? normalize(dir) : vec2(1.0, 0.0);
		vp = mix(va, vb, UV.x);
		vp.xy += vec2(-dir.y, dir.x) * q.y * length(y);
	}
	VERTEX = vp;
	NORMAL = vec3(0.0, 0.0, 1.0);
}

float hash2(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.13); }
float vn(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1, 0)), f.x), mix(hash2(i + vec2(0, 1)), hash2(i + vec2(1, 1)), f.x), f.y);
}
float fbm(vec2 p) { return vn(p) * 0.55 + vn(p * 2.1 + 7.3) * 0.29 + vn(p * 4.3 + 1.7) * 0.16; }

// The way of a lightning across its card, at x metres along it
float jag(float x, float s) {
	float k = 0.0;
	float i = floor(x);
	k += mix(hash2(vec2(i, s)), hash2(vec2(i + 1.0, s)), fract(x)) - 0.5;
	x = x * 2.7 + 3.1;
	i = floor(x);
	k += (mix(hash2(vec2(i, s + 9.0)), hash2(vec2(i + 1.0, s + 9.0)), fract(x)) - 0.5) * 0.45;
	return k;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	int kind = int(cu.x + 0.5);
	float p = cu.y;
	float s = cu.z;
	vec3 rgb = vec3(0.0);
	float a = 0.0;
	if (kind == 8) {                        // a ball of fire that rolls over itself, goes dark from outside and leaves smoke with embers in it. extra: how wide it lies (0 round)
		vec2 g = floor(q * 56.0) / 56.0;
		g.y *= 1.0 + cu.w;
		vec2 o = vec2(s * 17.0, s * 9.0 + p * 1.6);
		vec2 w = vec2(vn(g * 2.3 + o), vn(g * 2.3 - o + 5.0)) - 0.5;
		vec2 at = g * (2.7 - p * 0.7) + o + w * 1.7;
		float roll = 1.0 - abs(vn(at) * 2.0 - 1.0);                  // thick curls with dark folds between them
		float fine = 1.0 - abs(vn(at * 2.4 + 3.0) * 2.0 - 1.0);
		float n = roll * 0.62 + fine * 0.38;
		float body = 1.0 - length(g + w * 0.35) * 1.12 + (n - 0.62) * 0.62;
		float lost = smoothstep(0.55, 1.0, p);
		float on = step(0.02 + lost * 0.75, body);
		float heat = body * 0.95 + (n - 0.62) * 1.5 + 0.42 - p * 1.65;
		vec3 dark = vec3(0.19, 0.165, 0.16) * (0.35 + 1.5 * smoothstep(0.35, 0.95, n - g.y * 0.35));
		vec3 hot = mix(dark, co.rgb * vec3(0.42, 0.13, 0.12), smoothstep(-0.05, 0.12, heat));
		hot = mix(hot, co.rgb, smoothstep(0.14, 0.40, heat));
		hot = mix(hot, vec3(1.0, 0.86, 0.50), smoothstep(0.52, 0.86, heat) * 0.8);
		hot = mix(hot, vec3(1.0, 0.98, 0.90), smoothstep(0.98, 1.25, heat));
		hot += co.rgb * smoothstep(0.86, 0.96, fine) * smoothstep(0.45, 0.6, p) * (1.0 - lost) * 0.9;      // embers in the folds
		rgb = hot * on * (0.88 + 0.12 * smoothstep(0.2, 0.6, heat));
		a = on * 0.92;
	} else if (kind == 9) {                 // earth and fire thrown straight up, in fingers. p: life
		float up = 1.0 - UV.y;
		vec2 g = vec2(floor(q.x * 100.0) / 100.0, floor(up * 110.0) / 110.0);
		float fan = g.x / (0.16 + 0.84 * pow(max(g.y, 0.001), 0.75));
		float f = vn(vec2(fan * 5.5 + s * 31.0, s * 7.0));
		float f2 = vn(vec2(fan * 14.0 + s * 11.0, g.y * 2.6 - p * 3.0));
		float reach = (0.42 + 0.62 * f) * (1.0 - pow(1.0 - min(1.0, p * 1.5), 3.0)) * (1.0 - 0.55 * fan * fan);
		float tip = (reach - g.y) / max(reach, 0.05);
		float grain = vn(vec2(fan * 22.0, g.y * 24.0 - p * 9.0) + s * 40.0);
		float on = step(0.0, tip) * step(abs(fan), 0.95) * step(0.40 - 0.45 * tip + 0.9 * smoothstep(0.45, 1.0, p), f2 * 0.60 + grain * 0.40);
		float heat = (1.0 - g.y / max(reach, 0.05)) * 1.15 + (f2 - 0.5) * 0.9 - p * 1.35 + 0.25;
		vec3 dirt = vec3(0.24, 0.205, 0.19) * (0.45 + 1.3 * grain);
		vec3 hot = mix(dirt, co.rgb * vec3(0.55, 0.2, 0.18), smoothstep(0.05, 0.2, heat));
		hot = mix(hot, co.rgb, smoothstep(0.2, 0.42, heat));
		hot = mix(hot, vec3(1.0, 0.94, 0.72), smoothstep(0.55, 0.85, heat));
		rgb = hot * on;
		a = on * 0.92;
	} else if (kind == 10) {                // a mushroom: a cap that rolls out of itself on a burning stem. p: life
		float up = 1.0 - UV.y;
		vec2 g = floor(vec2(q.x, up) * 120.0) / 120.0;
		float rise = 1.0 - pow(1.0 - min(1.0, p * 1.7), 3.0);
		float mid = mix(0.22, 0.62, rise);
		float wide = mix(0.26, 0.80, rise);
		vec2 c = vec2(g.x / wide, (g.y - mid) / (0.29 * (0.6 + 0.4 * rise)));
		float under = smoothstep(0.0, -1.0, c.y);
		vec2 o = vec2(s * 13.0, s * 5.0);
		vec2 turn = vec2(c.x * (1.25 - 0.35 * c.y) + 0.15 * sin(c.y * 3.0 + s * 20.0), c.y * 1.15 + p * 2.2);      // it rolls up and over
		vec2 w = vec2(vn(turn + o), vn(turn - o + 4.0)) - 0.5;
		float roll = 1.0 - abs(vn(turn * 1.7 + o + w * 1.5) * 2.0 - 1.0);
		float fine = 1.0 - abs(vn(turn * 4.1 + o + w * 2.0) * 2.0 - 1.0);
		float n = roll * 0.6 + fine * 0.4;
		float cap = 1.0 - length(vec2(c.x, c.y > 0.0 ? c.y : c.y * 1.5)) + (n - 0.6) * 0.42;
		float thick = 0.13 + 0.16 * pow(1.0 - min(1.0, g.y / max(mid, 0.01)), 2.5) + 0.05 * (n - 0.5);
		float stem = g.y < mid ? 1.0 - abs(g.x) / thick + (n - 0.6) * 0.4 : -9.0;
		float foot = 1.0 - length(vec2(g.x / (0.20 + 0.48 * rise), (g.y - 0.13) / 0.09)) + (n - 0.6) * 0.6;
		float lost = smoothstep(0.62, 1.0, p);
		foot -= smoothstep(0.22, 0.55, p) * 1.4;
		float body = max(max(cap, stem * 0.8), foot * 0.8);
		float on = step(0.02 + lost * 0.8, body);
		float heat = body * 0.8 + (n - 0.60) * 1.5 + 0.62 - p * 1.95 + under * 0.20 * step(0.0, cap) - 0.18;
		vec3 dark = vec3(0.21, 0.185, 0.18) * (0.30 + 1.7 * smoothstep(0.35, 0.95, n + c.y * 0.22));
		vec3 hot = mix(dark, co.rgb * vec3(0.45, 0.14, 0.12), smoothstep(-0.02, 0.14, heat));
		hot = mix(hot, co.rgb, smoothstep(0.16, 0.44, heat));
		hot = mix(hot, vec3(1.0, 0.90, 0.58), smoothstep(0.50, 0.85, heat));
		rgb = hot * on * 0.95;
		a = on * 0.94;
	} else if (kind == 11) {                // sparks that fly out in thin lines and fall. p: life
		vec2 g = q;
		g.y -= p * p * 0.32;
		float d = length(g);
		float turn = atan(g.y, g.x) / 6.28318;
		for (int i = 0; i < 2; i++) {
			float cnt = i == 0 ? 26.0 : 41.0;
			float cell = floor(turn * cnt + 0.5);
			cell = mod(cell, cnt);
			float h = hash2(vec2(cell + float(i) * 60.0, s * 90.0));
			float off = (fract(turn * cnt + 0.5) - 0.5 - (h - 0.5) * 0.5) / cnt * 6.28318 * d;
			float head = (0.35 + 0.62 * h) * (1.0 - pow(1.0 - p, 2.6));
			float long_ = 0.05 + 0.30 * h * (1.0 - p);
			float k = smoothstep(0.011, 0.003, abs(off)) * step(d, head) * smoothstep(head - long_, head, d);
			k += smoothstep(0.013, 0.004, length(vec2(off, d - head)));
			k *= step(0.15, h) * (1.0 - smoothstep(0.5 + 0.4 * h, 0.6 + 0.4 * h, p));
			rgb += mix(co.rgb, vec3(1.0, 0.97, 0.85), smoothstep(head - long_ * 0.5, head, d) * (1.0 - p)) * k * 1.6;
		}
	} else if (kind == 12) {                // the flash before a barrel: petals, a hot middle, a ring of gas. p: life
		float d = length(q);
		float turn = atan(q.y, q.x) / 6.28318 + s;
		float petal = 0.45 + 0.55 * pow(abs(sin(turn * 6.28318 * 2.5)), 3.0) * (0.6 + 0.4 * vn(vec2(turn * 20.0, s * 9.0)));
		float reach = petal * (0.55 + 0.45 * p) ;
		float k = step(d, reach) * (1.0 - p);
		float hot = smoothstep(reach, 0.0, d);
		float ring = smoothstep(0.05, 0.01, abs(d - 0.30 - 0.6 * p)) * (1.0 - p) * 0.5;
		rgb = mix(co.rgb, vec3(1.0, 0.98, 0.88), hot) * k * (0.6 + hot) + co.rgb * ring;
		a = k * 0.5;
	} else if (kind == 13) {                // two wings of light, three rows of feathers each. p: how far they are spread, extra: how bright
		vec2 g = vec2(abs(q.x), -q.y);
		float k = 0.0;
		float line_ = 0.0;
		for (int row = 0; row < 3; row++) {
			float len = 0.80 - float(row) * 0.21;
			for (int i = 0; i < 7; i++) {
				float f = float(i) / 6.0;
				float ang = mix(1.05, -0.75, f) * p + (1.0 - p) * -1.2 + 0.04 * sin(TIME * 3.0 + f * 4.0);
				vec2 root = vec2(0.10 + 0.05 * float(row), 0.02) + vec2(cos(0.7 * p), sin(0.7 * p)) * 0.26 * (1.0 - f);
				vec2 way = vec2(cos(ang), sin(ang));
				vec2 l = g - root;
				float x = dot(l, way) / (len * (0.62 + 0.38 * sin(f * 2.4 + 0.5)));
				float y = (l.y * way.x - l.x * way.y) + 0.10 * x * x;
				float w = 0.060 * sqrt(max(0.0, x * (1.0 - x))) * 2.0;
				float in_ = step(0.0, x) * step(x, 1.0) * step(abs(y), w);
				float barb = 0.65 + 0.35 * step(0.35, fract(x * 16.0 + abs(y) * 26.0));
				k = max(k, in_ * (0.20 + 0.55 * x) * barb);
				line_ = max(line_, in_ * smoothstep(w * 0.45, w, abs(y)) * 0.9 + in_ * smoothstep(0.010, 0.002, abs(y)) * 0.7);
			}
		}
		rgb = (co.rgb * k + mix(co.rgb, vec3(1.0), 0.45) * line_ * 0.75) * cu.w;
		a = max(k, line_) * 0.45 * cu.w;
	} else if (kind == 14) {                // a cut that hangs in the air: a thin moon of ink with a bright edge, drops flying off it. p: life
		float x = q.x;
		float bow = q.y + 0.55 * (1.0 - x * x) - 0.25;
		float run = smoothstep(-1.0, 1.0, x);
		float w = 0.34 * pow(max(0.0, 1.0 - x * x), 1.3) * (1.0 - p * 0.75);
		float n = vn(vec2(x * 5.0 + s * 20.0, bow * 26.0));
		float open_ = step(run, p * 5.0) * step(p * 1.35 - 0.35, run + (n - 0.5) * 0.4);
		float in_ = step(0.0, bow) * step(bow, w * (0.6 + 0.7 * n));
		float edge = smoothstep(0.050, 0.0, abs(bow)) * step(abs(x), 0.98);
		float hair = step(0.62, vn(vec2(x * 2.5 + s * 9.0, bow * 60.0))) * in_;
		vec2 c = floor(vec2(x * 9.0, q.y * 9.0 - p * 2.0));
		vec2 cf = fract(vec2(x * 9.0, q.y * 9.0 - p * 2.0)) - 0.5;
		float drop = step(0.80, hash2(c + s * 50.0)) * smoothstep(0.30, 0.20, length(cf)) * step(0.0, bow - w * 0.8) * step(bow, w + 0.35) * step(abs(x), 0.85);
		rgb = (co.rgb * (hair * 0.75 + drop * 0.6) + mix(co.rgb, vec3(1.0), 0.75) * edge * 1.5 * (1.0 - p)) * open_;
		a = max(in_ * 0.9, max(edge, drop * 0.9)) * open_;
	} else if (kind == 0) {                        // a cloud of ink, lit from above. p: how far it has frayed. extra: how much of its colour glows in it
		vec2 g = floor(q * 48.0) / 48.0;
		float n = fbm(g * 1.7 + vec2(s * 13.0, s * 7.0 - TIME * 0.25));
		float curl = 1.0 - abs(vn(g * 4.6 + n * 2.2 + vec2(s * 21.0, -TIME * 0.35)) * 2.0 - 1.0);
		float d = length(g) + (n - 0.5) * 0.95 + (0.5 - curl) * 0.07;
		float on = smoothstep(0.80, 0.62, d + p * 0.75);
		float up = fbm(g * 1.7 + vec2(s * 13.0, s * 7.0 - TIME * 0.25) + vec2(0.16, 0.22));
		float light = clamp((n - up) * 3.4 + 0.32 - g.y * 0.38, 0.0, 1.0);
		float edge = smoothstep(0.42, 0.68, d + p * 0.75);
		rgb = co.rgb * (0.10 + 0.75 * light * light + 0.22 * edge) * (0.78 + 0.34 * curl) + co.rgb * cu.w * smoothstep(0.7, 0.1, d);
		a = on * 0.9;
		rgb *= on;
	} else if (kind == 1) {                 // fire that eats itself up: a ball at p 0, rags at p 1
		vec2 g = floor(q * 48.0) / 48.0;
		float n = fbm(g * 2.1 + vec2(s * 17.0, s * 5.0 + p * 2.4));
		float heat = 1.0 - length(g) * mix(1.25, 0.95, p) + (n - 0.5) * 1.1 - p * p * 0.95;
		float on = step(0.05, heat);
		vec3 hot = mix(co.rgb * vec3(0.55, 0.20, 0.2), co.rgb, smoothstep(0.12, 0.34, heat));
		hot = mix(hot, vec3(1.0, 0.93, 0.74), smoothstep(0.40, 0.66, heat - p * 0.4));
		rgb = hot * on * 1.55 + vec3(0.0);
		float ink = step(-0.10, heat) * (1.0 - on);
		a = max(on * 0.75, ink * 0.8 * (1.0 - p * 0.5));
	} else if (kind == 2) {                 // tongues of flame that rise. p: strength
		vec2 g = floor(vec2(q.x, UV.y) * vec2(36.0, 44.0)) / vec2(36.0, 44.0);
		float up = 1.0 - g.y;
		float n = fbm(vec2(g.x * 2.2 + s * 11.0, g.y * 2.2 + TIME * 2.6 + s));
		float heat = (1.0 - abs(g.x) * (0.95 + up * 1.0)) - up * 0.95 + (n - 0.42) * 1.25 * (0.4 + up);
		heat -= 0.9 * smoothstep(0.16, 0.0, up) * smoothstep(0.1, 0.8, abs(g.x) + (n - 0.5) * 0.6);      // round at its foot
		heat += (0.5 - abs(vn(vec2(g.x * 4.5 + s * 5.0, g.y * 3.4 + TIME * 4.2)) * 2.0 - 1.0)) * 0.42;     // tongues
		heat *= p;
		float on = step(0.10, heat);
		vec3 hot = mix(co.rgb * vec3(0.6, 0.22, 0.2), co.rgb, smoothstep(0.12, 0.36, heat));
		hot = mix(hot, vec3(1.0, 0.88, 0.58), smoothstep(0.55, 1.0, heat) * 0.85);
		rgb = hot * on * 1.05;
		a = on * 0.5;
	} else if (kind == 3) {                 // a star with long thin arms. p: life
		float k = sin(clamp(p, 0.0, 1.0) * PI);
		vec2 g = abs(q);
		float arm = max(0.0, 0.035 / (g.x + 0.02) - 0.05) * max(0.0, 1.0 - g.y / max(k, 0.01)) + max(0.0, 0.035 / (g.y + 0.02) - 0.05) * max(0.0, 1.0 - g.x / max(k, 0.01));
		vec2 h = abs(vec2(q.x + q.y, q.x - q.y)) * 0.7071;      // four short arms between the long ones, and a thin ring
		arm += (max(0.0, 0.020 / (h.x + 0.02) - 0.10) * max(0.0, 0.5 - h.y / max(k, 0.01)) + max(0.0, 0.020 / (h.y + 0.02) - 0.10) * max(0.0, 0.5 - h.x / max(k, 0.01))) * 1.4;
		arm += smoothstep(0.020, 0.0, abs(length(q) - 0.20 - 0.34 * p)) * (1.0 - p) * 0.55 * step(0.25, fract(atan(q.y, q.x) * 1.9 + s * 9.0));
		float core = pow(max(0.0, 1.0 - length(q) * 2.2), 2.0) * k;
		rgb = mix(co.rgb, vec3(1.0), clamp(arm * 0.4 + core, 0.0, 1.0)) * (min(arm, 1.6) + core * 1.5);
	} else if (kind == 4) {                 // a shell of cut glass. p: how whole it is (1), cracks as it goes. extra: just struck
		float d = length(q);
		float z = sqrt(max(0.0, 1.0 - d * d));
		vec2 h = q / (0.45 + z) * 2.6 + vec2(TIME * 0.12, 0.0);
		vec2 r1 = vec2(1.0, 1.732);
		vec2 h1 = mod(h, r1) - r1 * 0.5;
		vec2 h2 = mod(h - r1 * 0.5, r1) - r1 * 0.5;
		vec2 hx = dot(h1, h1) < dot(h2, h2) ? h1 : h2;
		vec2 id = h - hx;
		vec2 e = abs(hx);
		float seam = smoothstep(0.40, 0.48, max(dot(e, normalize(vec2(1.0, 1.732))), e.x));
		float on = step(d, 1.0);
		float rid = hash2(floor(id * 3.0) + 5.0);
		float glint = smoothstep(0.93, 1.0, sin(id.x * 1.3 + id.y * 0.9 - TIME * 2.2));
		float lost = step(p, rid * 0.8);
		float edge = smoothstep(0.80, 0.97, d);
		float k = on * (seam * (0.12 + 0.55 * d * d) + edge * 0.95 + glint * 0.28 + (1.0 - lost) * 0.05 + cu.w * (0.5 + 0.5 * rid)) * mix(1.0, 0.25, lost * (1.0 - edge));
		rgb = mix(co.rgb, vec3(1.0), clamp(edge * 0.35 + glint * 0.5 + cu.w * 0.5, 0.0, 1.0)) * k;
		a = on * 0.10 * (1.0 - lost) + edge * on * 0.4;
	} else if (kind == 5) {                 // soft light
		float k = max(0.0, 1.0 - length(q));
		rgb = co.rgb * k * k;
	} else if (kind == 6) {                 // a candle of a price chart: wick and body. extra: 1 rising (hollow), 0 falling
		vec2 g = abs(q);
		float body = step(g.x, 0.62) * step(g.y, 0.62);
		float inside = step(g.x, 0.34) * step(g.y, 0.54);
		float wick = step(g.x, 0.12);
		float k = max(body * (1.0 - inside * cu.w * 0.85), wick * (1.0 - body));
		rgb = co.rgb * k * (0.55 + 0.6 * (1.0 - UV.y));
		a = k * 0.8;
	} else if (kind == 7) {                 // a cross of the medic's
		vec2 g = abs(q);
		float k = step(min(g.x, g.y), 0.26) * step(max(g.x, g.y), 0.86);
		float in_k = step(min(g.x, g.y), 0.13) * step(max(g.x, g.y), 0.72);
		rgb = mix(co.rgb, vec3(1.0), in_k * 0.8) * k + co.rgb * pow(max(0.0, 1.0 - length(q)), 2.0) * 0.4;
		a = k * 0.6;
	} else if (kind == 20) {                // lightning. p: life. extra: 1 throws branches. It finds a new way 24 times a second
		float w = ln * 0.9;
		float beat = floor(TIME * 24.0) + s * 91.0;
		float ends = smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.88, UV.x);
		float y = q.y - jag(UV.x * w + s * 50.0, beat) * 0.95 * ends;
		float thin = 1.0 - p;
		float core = smoothstep(0.11, 0.04, abs(y) / max(thin, 0.05));
		float halo = pow(max(0.0, 1.0 - abs(y) * 1.35), 3.0) * 0.55;
		float br = 0.0;
		if (cu.w > 0.5) {
			float cell = floor(UV.x * w * 0.8);
			float f = fract(UV.x * w * 0.8);
			float up = hash2(vec2(cell, beat)) > 0.5 ? 1.0 : -1.0;
			float y2 = q.y - up * f * 0.95 - jag(UV.x * w * 2.0, beat + 3.0) * 0.35;
			br = smoothstep(0.06, 0.02, abs(y2)) * step(hash2(vec2(cell, beat + 1.0)), 0.6) * (1.0 - f);
		}
		float flick = 0.7 + 0.3 * hash2(vec2(beat, 3.0));
		rgb = (mix(co.rgb, vec3(1.0), core) * core * 1.7 + co.rgb * halo + co.rgb * br * 1.3) * thin * flick;
		a = smoothstep(0.24, 0.10, abs(y)) * thin * 0.55;
	} else if (kind == 21) {                // two strands wound round each other that run from a to b. p: 0 comes .. 1 gone
		float m = UV.x * ln;
		float tip = smoothstep(0.0, 0.16, p);
		float on = step(UV.x, tip) * (1.0 - smoothstep(0.7, 1.0, p));
		float amp = 0.52 * sin(clamp(UV.x * 1.02, 0.0, 1.0) * PI) + 0.08;
		float ph = m * 2.1 + TIME * 15.0;
		float y1 = q.y - sin(ph) * amp;
		float y2 = q.y + sin(ph) * amp;
		float f1 = cos(ph);
		float t1 = smoothstep(0.20, 0.13, abs(y1));
		float t2 = smoothstep(0.20, 0.13, abs(y2));
		float step_ = abs(fract(ph / 3.14159 * 1.5) - 0.5);          // the rungs between them
		float rung = smoothstep(0.17, 0.07, step_ / max(m, 0.01) * m) * step(abs(q.y), abs(sin(ph) * amp)) * 0.8;
		float bead = 0.6 + 0.6 * step(0.72, fract(m * 0.8 + TIME * 5.0));
		vec3 c1 = mix(co.rgb * 0.55, co.rgb * 1.3, f1 * 0.5 + 0.5) + vec3(1.0) * smoothstep(0.05, 0.0, abs(y1 + 0.05)) * 0.5;
		vec3 c2 = mix(co.rgb * 1.3, co.rgb * 0.55, f1 * 0.5 + 0.5) + vec3(1.0) * smoothstep(0.05, 0.0, abs(y2 + 0.05)) * 0.5;
		vec3 c = f1 > 0.0 ? mix(c2 * t2, c1, t1) : mix(c1 * t1, c2, t2);
		float core = smoothstep(0.10, 0.0, abs(q.y)) * 0.8;
		rgb = (c * bead + mix(co.rgb, vec3(1.0), 0.35) * rung * 0.7 + mix(co.rgb, vec3(1.0), 0.5) * core * bead + co.rgb * pow(max(0.0, 1.0 - abs(q.y)), 2.0) * 0.25) * on;
		a = max(max(t1, t2), rung * 0.7) * on * 0.8;
	} else if (kind == 22) {                // a torn brush stroke, head at b: ink with a bright edge. p: life
		float n = fbm(vec2(UV.x * ln * 0.7 + s * 9.0, q.y * 5.0 + s));
		float w = pow(UV.x, 0.7) * smoothstep(1.0, 0.90, UV.x) * (1.0 - p * 0.6);
		float d = abs(q.y) + (n - 0.5) * 0.7 * (1.3 - UV.x);
		float eaten = step(p * 1.25 - 0.15, UV.x + (n - 0.5) * 0.5);
		float on = step(d, w * 0.8) * eaten;
		float edge = on * step(w * 0.42, d);
		float hair = step(0.50, vn(vec2(UV.x * ln * 0.45 + s * 5.0, q.y * 24.0 + s * 30.0)));      // the bristles
		vec2 dc = vec2(UV.x * ln * 3.2, q.y * 5.0);
		float drop = step(0.78, hash2(floor(dc) + s * 70.0)) * smoothstep(0.32, 0.22, length(fract(dc) - 0.5)) * step(w * 0.75, abs(q.y)) * step(abs(q.y), w + 0.30) * eaten * step(0.1, UV.x);
		on = max(on, drop);
		rgb = co.rgb * edge * (0.45 + 0.95 * hair) + co.rgb * on * (1.0 - edge) * hair * 0.16 + co.rgb * drop * 0.7 + vec3(1.0) * on * smoothstep(0.10, 0.0, abs(q.y)) * smoothstep(0.5, 1.0, UV.x) * 0.9;
		a = on * 0.92;
	} else if (kind == 23) {                // a tail of fire behind something that flies, head at b
		vec2 g = vec2(floor(UV.x * ln * 16.0) / (ln * 16.0), floor(q.y * 26.0) / 26.0);
		float n = fbm(vec2(g.x * ln * 1.1 - TIME * 5.0, g.y * 2.6 + s * 7.0));
		float wide = mix(0.22, 0.74, smoothstep(0.0, 0.75, g.x)) * sqrt(max(0.0, 1.0 - pow(clamp((g.x - 0.76) / 0.22, 0.0, 1.0), 2.0)));      // round in front, thin behind
		float heat = (1.0 - abs(g.y) / max(wide, 0.02)) * (0.35 + 0.95 * g.x) + (n - 0.5) * 1.1 * (1.25 - g.x) * step(0.05, wide);
		heat += (0.55 - abs(vn(vec2(g.x * ln * 2.6 - TIME * 9.0, g.y * 5.0 + s)) * 2.0 - 1.0)) * 0.30;      // folds in it
		float on = step(0.14, heat);
		vec3 hot = mix(co.rgb * vec3(0.6, 0.22, 0.2), co.rgb, smoothstep(0.15, 0.5, heat));
		hot = mix(hot, vec3(1.0, 0.94, 0.78), smoothstep(0.62, 1.0, heat));
		rgb = hot * on * 1.6 * (1.0 - p);
		a = on * 0.6 * (1.0 - p);
	} else if (kind == 24) {                // a thin bright streak, head at b
		float k = smoothstep(mix(0.1, 1.0, UV.x), 0.0, abs(q.y)) * UV.x * UV.x * smoothstep(1.0, 0.96, UV.x);
		rgb = mix(co.rgb, vec3(1.0), smoothstep(0.75, 1.0, UV.x) * 0.7) * k * 1.6 * (1.0 - p);
	} else if (kind == 30) {                // a wall of light: plates with a line of print running through them. p: life, extra: just hit
		float h = 1.0 - UV.y;
		vec2 m = vec2(UV.x * ln, h * 2.4);
		float grow = smoothstep(0.0, 0.06, p);
		float on = step(h, grow);
		vec2 r1 = vec2(0.62, 1.074);
		vec2 h1 = mod(m, r1) - r1 * 0.5;
		vec2 h2 = mod(m - r1 * 0.5, r1) - r1 * 0.5;
		vec2 hx = dot(h1, h1) < dot(h2, h2) ? h1 : h2;
		vec2 id = m - hx;
		vec2 e = abs(hx);
		float in_d = 0.31 - max(dot(e, vec2(0.5, 0.866)), e.x);
		float seam = smoothstep(0.045, 0.02, in_d);
		float rid = hash2(floor(id * 7.0));
		float wave = smoothstep(0.75, 1.0, sin(id.x * 1.4 - id.y * 2.0 - TIME * 3.0));
		float print = step(0.5, hash2(floor(vec2(m.x * 9.0 - floor(TIME * 9.0) * step(0.5, fract(m.y * 1.3)) , m.y * 11.0)))) * step(0.5, fract(m.y * 5.5));
		float side = smoothstep(0.0, 0.03, UV.x) * smoothstep(1.0, 0.97, UV.x);
		float foot = smoothstep(0.10, 0.0, h) + smoothstep(grow - 0.03, grow, h) * 0.9 + (1.0 - side) * 0.9;
		float dying = p > 0.88 ? step(0.5, fract(TIME * 11.0)) * 0.5 + 0.3 : 1.0;
		float k = on * (seam * 0.55 + wave * 0.30 + rid * 0.06 + print * 0.10 + foot + cu.w * (0.4 + rid)) * dying;
		rgb = mix(co.rgb, vec3(1.0), clamp(foot * 0.35 + seam * wave * 0.6 + cu.w * 0.5, 0.0, 1.0)) * k;
		a = on * (0.30 + 0.25 * seam) * dying;
	} else if (kind == 31) {                // a curtain of light that rises from the ground and thins out upwards
		float h = 1.0 - UV.y;
		float n = vn(vec2(UV.x * ln * 3.0 + s * 9.0, h * 1.5 - TIME * 1.4));
		float k = pow(max(0.0, 1.0 - h), 2.2) * (0.25 + 0.9 * smoothstep(0.45, 0.8, n));
		rgb = co.rgb * k * p;
	}
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	rgb = pow(max(rgb, vec3(0.0)), vec3(1.55));      // Forward+ mixes light, not screen colours: the same numbers come out paler there
	a = 1.0 - pow(1.0 - clamp(a, 0.0, 1.0), 1.5);
#endif
	ALBEDO = rgb * co.a;
	ALPHA = clamp(a, 0.0, 1.0) * co.a;
}
